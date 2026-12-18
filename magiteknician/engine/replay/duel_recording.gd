class_name DuelRecording
extends RefCounted
## A duel, written down so that it can be played again.
##
## A duel is decided by what was cast and when. So a recording is the two
## duelists as they began, and everything that was done on either spell
## circle with the time it was done: a spell laid out, a stroke made, a
## cast given up. Nothing that followed from those is written down. Played
## back through the same rules, the same things follow.
##
## It also keeps the spells that were brought, as they were: their runes,
## rhythm, cost and effects. It is played with those, so a spell tuned
## since does not change it. The rules of the game itself, how damage,
## wards and chill work, are this version's.
##
## The file is JSON, as the save is.

enum Kind {
	## A spell was laid out on the circle.
	PREPARE,
	## A stroke was made, on target or not.
	STRIKE,
	## The cast in progress was given up.
	ABANDON,
}

## Bumped when a recording changes shape. 2 keeps the spells that were
## brought.
const VERSION := 2
## The oldest shape that is still read. A recording of version 1 keeps no
## spells, and is played with them as they are now.
const OLDEST_VERSION := 1
const PLAYER := 0
const OPPONENT := 1
## No more than this many recordings that are not starred are kept. The
## oldest go first. Starred recordings are kept besides, however many.
const KEEP := 30
## A recording begins its strokes' clocks here, in microseconds. Where
## they began in the duel is nobody's business.
const CLOCK_STARTS := 1_000_000
## What is said of a recording from before the rules of its spells were
## noted.
const UNKNOWN_CHANGES := "Whether its spells have changed since is not known: it was recorded before the game noted them."
## What is said of a recording in which the rules of its spells were
## noted, but not written properly.
const FINGERPRINTS_NOT_WRITTEN := "Whether its spells have changed since is not known: what the recording noted of them is not written properly."
## What is said of a file among the recordings that is not one.
const DAMAGED := "It is damaged: what is in it is not a recording."
## What is said of one that is a recording of this version's shape, in
## part.
const DAMAGED_IN_PART := "It is damaged: parts of it are missing, or are not what a recording holds."
## What is said of a recording whose spells are not kept as spells at all.
const SPELLS_NOT_WRITTEN := "The spells kept in the recording are not written properly."
## What is said of a recording in which one spell is not kept properly.
const SPELL_NOT_WRITTEN := "The spell '%s' kept in the recording is not written properly."
## The longest name the player can give a recording.
const MAX_NAME_LENGTH := 60
## What is said after a duel that could not be recorded, with what stopped
## it.
const NOT_RECORDED := "This duel could not be recorded, so it cannot be watched again. %s"

## The version of the game the duel was fought in.
var game_version: String = ""
## When it was fought, as "2026-09-28T21:30:05".
var recorded_at: String = ""
## What kind of duel it was: "campaign", "versus" or "duel".
var occasion: String = "duel"
## True if the player was the guest of a versus duel. The recording is
## then the host's, turned round so that the guest is the player in it.
## A versus recording that does not say was made by its host.
var as_guest: bool = false
## The two duelists as they began: the player, and then the opponent.
## Each is a dictionary with "name", "title", "max_health", "max_chi",
## "chi_per_second", "spells", which is the ids of what they brought, and
## "difficulty", the name of the difficulty their casts were judged at.
## A recording from before there was a difficulty has none: it was Normal.
var sides: Array[Dictionary] = [{}, {}]
## Everything that was done, in order. Each is a dictionary:
##   "t": seconds into the duel
##   "side": PLAYER or OPPONENT
##   "kind": Kind
##   "spell": for a spell laid out, its id
##   "rune", "x", "y": for a stroke, which rune and where on the circle
##   "usec": for a stroke, when, by the clock the caster's strokes are
##     timed by. It is what the cast is judged on.
var events: Array[Dictionary] = []
## How long the duel lasted, in seconds.
var seconds: float = 0.0
## Who won: PLAYER, OPPONENT, or -1 if the duel was never finished.
var winner: int = -1
## Mean quality of the casts the player finished.
var mean_quality: float = 0.0
## The rules of each spell either side brought, as they were when the duel
## was fought: Spell.fingerprint(), by id. Held up against the spells as
## they are now, they say which have changed since.
var fingerprints: Dictionary = {}
## False for a recording from before the rules of its spells were noted.
## Whether they have changed since is then not known.
var knows_its_spells: bool = false
## The spells as they were when the duel was fought, by id, as
## definition_of() writes them. The recording is played with these, so a
## spell tuned since plays as it did. A spell that is not here, as in a
## recording from before spells were kept, is played as it is now. One that
## is here but not written properly is not played at all: problems() says
## so. They are kept as they were written, so that one written badly is
## written back as it was, and not mended by being left out.
var definitions: Dictionary = {}
## True if the player has starred it. A starred recording is listed before
## the others, and is kept however many recordings there are.
var starred: bool = false
## The name the player has given it, or "" for none. It is listed by it in
## place of its title. Like the star, it is written into its file, so it
## goes with the file when the file is copied.
var given_name: String = ""
## Where the recording was read from or kept. Empty for one in no file.
## It is not written down.
var kept_at: String = ""
## Why keep_in() could not keep it, or OK if it could, or has not tried.
var keep_error: Error = OK

# What the file had where its spells belong, when that was not spells by
# id at all, or null. It is written back as it was.
var _unreadable_definitions: Variant = null
# What the file had where the rules of its spells belong, when that was not
# fingerprints by id, or null. It is written back as it was.
var _unreadable_fingerprints: Variant = null
# The spells made from `definitions`, by id, each made once so that the
# duel is given the same spell every time. null for one not written
# properly.
var _made: Dictionary = {}


## Writes `duelist` down as the one on `side`, whose casts are judged at
## `difficulty`.
func describe_side(side: int, duelist: Duelist, title: String = "", difficulty: CastTuning.Difficulty = CastTuning.Difficulty.NORMAL) -> void:
	sides[side] = {
		"name": duelist.display_name,
		"title": title,
		"max_health": duelist.max_health,
		"max_chi": duelist.max_chi,
		"chi_per_second": duelist.chi_per_second,
		"spells": duelist.spellbook.ids().map(func (id): return String(id)),
		"difficulty": CastTuning.DIFFICULTY_NAMES[difficulty],
	}


## The difficulty the casts of `side` were judged at, which they are judged
## at again when the recording is played. A recording from before there was
## a choice says none, and was judged at Normal. One that names a difficulty
## this version of the game does not have is played at Normal.
func difficulty_of(side: int) -> CastTuning.Difficulty:
	return CastTuning.difficulty_named(sides[side].get("difficulty"))


## The duelist on `side`, as they began. A figure that is not written, or
## is not one a duelist can have, is taken as a duelist begins with it, so
## that they can still be shown. problems() says which was not. Their
## spells are the recording's, as spell_named() gives them.
func duelist(side: int) -> Duelist:
	var written: Dictionary = sides[side]
	var made := Duelist.new(name_of(side), _positive(written.get("max_health"), 100.0), _positive(written.get("max_chi"), 100.0))
	var regained := _number(written.get("chi_per_second"), -1.0)
	if regained >= 0.0:
		made.chi_per_second = regained
	var book := Spellbook.new()
	var ids: Variant = written.get("spells", [])
	if ids is Array:
		for id: Variant in ids:
			var spell := spell_named(str(id))
			if spell != null:
				book.learn(spell)
	made.spellbook = book
	return made


func name_of(side: int) -> String:
	return _text(sides[side].get("name"), "")


func title_of(side: int) -> String:
	return _text(sides[side].get("title"), "")


func player_won() -> bool:
	return winner == PLAYER


## The recording in a line, e.g. "Victory against Rizzle Dram". A duel
## against another player says which side of it the player was on:
## "Victory against Hana, as the guest".
func title() -> String:
	var against := name_of(OPPONENT)
	if occasion == "versus":
		against += ", as the guest" if as_guest else ", as the host"
	match winner:
		PLAYER:
			return "Victory against %s" % [against]
		OPPONENT:
			return "Defeat against %s" % [against]
	return "A duel against %s, not finished" % [against]


## What the recording is listed as: the name the player gave it, or else
## its title().
func display_title() -> String:
	return given_name if not given_name.is_empty() else title()


## What else there is to say of it, e.g. "28 September 2026 at 21:30 · 48 s".
func subtitle() -> String:
	var parts: PackedStringArray = []
	var when := Time.get_datetime_dict_from_datetime_string(recorded_at, false)
	if not when.is_empty() and int(when.get("year", 0)) > 0:
		const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
		parts.append("%d %s %d at %02d:%02d" % [when["day"], MONTHS[clampi(int(when["month"]) - 1, 0, 11)], when["year"], when["hour"], when["minute"]])
	parts.append("%d s" % [roundi(seconds)])
	if mean_quality > 0.0:
		parts.append("%d%% mean quality" % [roundi(mean_quality * 100.0)])
	var difficulty := difficulty_of(PLAYER)
	if difficulty != CastTuning.Difficulty.NORMAL:
		parts.append("judged at %s" % [CastTuning.difficulty_name(difficulty)])
	if fought_in_another_version():
		parts.append("fought in %s, played by the rules of %s" % [game_version, SelfCheck.version()])
	return " · ".join(parts)


## Whether the duel was fought in a version of the game other than this
## one. It is played back by this version's rules of combat, with the
## spells it kept, and if those rules have changed since, it may not go as
## it went. A recording that does not say which version it was fought in
## is taken to be of this one.
func fought_in_another_version() -> bool:
	var now := SelfCheck.version()
	return not game_version.is_empty() and not now.is_empty() and game_version != now


## Notes the rules of every spell either side brought, as they are now, and
## keeps each spell as it is now to be played with. Call it once both sides
## have been described.
func note_spells() -> void:
	fingerprints = {}
	definitions = {}
	_made = {}
	_unreadable_definitions = null
	_unreadable_fingerprints = null
	for id in brought():
		var spell := SpellLibrary.find(StringName(id))
		if spell != null:
			fingerprints[id] = spell.fingerprint()
			keep_definition(spell)
	knows_its_spells = true


## Keeps `spell` as it is now, to be played with when the recording is.
## What is kept is a copy: changing the spell later changes nothing here.
func keep_definition(spell: Spell) -> void:
	if spell == null or spell.id.is_empty():
		return
	definitions[String(spell.id)] = definition_of(spell)
	_made.erase(String(spell.id))


## The spell with the id `id`, as the recording plays it: as it was kept,
## or, if it was not, as the game has it now. null if there is no such
## spell, or if the one kept is not written properly. A spell kept badly
## is not played as it is now in its place: that would not be the duel
## that was fought.
func spell_named(id: String) -> Spell:
	if definitions.has(id):
		return _kept_spell(id)
	return SpellLibrary.find(StringName(id))


## The ids of the spells either side brought, the player's first, each
## once.
func brought() -> PackedStringArray:
	var ids: PackedStringArray = []
	for side in [PLAYER, OPPONENT]:
		var said: Variant = sides[side].get("spells", [])
		if said is not Array:
			continue
		for id: Variant in said:
			if not ids.has(str(id)):
				ids.append(str(id))
	return ids


## The spells that have changed since the duel was fought, as they are
## now, in the order they were brought. Empty if none has, or if it is not
## known. A spell the game no longer has has not changed: it is gone. It is
## played as it was kept, or, if it was not, the recording cannot be played.
func changed_spells() -> Array[Spell]:
	var changed: Array[Spell] = []
	if not knows_its_spells:
		return changed
	for id in _all_ids():
		if not fingerprints.has(id):
			continue
		var spell := SpellLibrary.find(StringName(id))
		if spell != null and spell.fingerprint() != str(fingerprints[id]):
			changed.append(spell)
	return changed


## What there is to say of the recording's spells, e.g. "Fire Bolt and
## Ward have changed since this duel was fought, and are played as they were
## then." A spell that has changed and was not kept is played as it is now,
## and that is said instead. So is a spell the game no longer has, which
## was kept. Empty when there is nothing to say.
func spell_changes() -> String:
	if not knows_its_spells:
		return FINGERPRINTS_NOT_WRITTEN if _unreadable_fingerprints != null else UNKNOWN_CHANGES
	var as_then: PackedStringArray = []
	var as_now: PackedStringArray = []
	for spell in changed_spells():
		if _kept_spell(String(spell.id)) != null:
			as_then.append(spell.display_name)
		else:
			as_now.append(spell.display_name)
	var gone: PackedStringArray = []
	for id in _all_ids():
		var kept := _kept_spell(id)
		if kept != null and not SpellLibrary.has_spell(StringName(id)):
			gone.append(kept.display_name)
	var said: PackedStringArray = []
	if not as_then.is_empty():
		said.append(_said_of(as_then,
			"has changed since this duel was fought, and is played as it was then.",
			"have changed since this duel was fought, and are played as they were then."))
	if not as_now.is_empty():
		said.append(_said_of(as_now,
			"has changed since this duel was fought, and is played as it is now.",
			"have changed since this duel was fought, and are played as they are now."))
	if not gone.is_empty():
		said.append(_said_of(gone,
			"is no longer in the game, and is played as it was then.",
			"are no longer in the game, and are played as they were then."))
	return " ".join(said)


# `names` and what is said of them: of one, `one`, and of more, `more`.
static func _said_of(names: PackedStringArray, one: String, more: String) -> String:
	if names.size() == 1:
		return "%s %s" % [names[0], one]
	var listed := "%s and %s" % [", ".join(names.slice(0, names.size() - 1)), names[names.size() - 1]]
	return "%s %s" % [listed, more]


# The ids of every spell the recording speaks of: those brought, in the
# order they were, and then any other it noted or kept.
func _all_ids() -> PackedStringArray:
	var ids := brought()
	for source: Dictionary in [fingerprints, definitions]:
		for id: Variant in source:
			if not ids.has(str(id)):
				ids.append(str(id))
	return ids


# The spell kept under `id`, or null if none is, or if it is not written
# properly.
func _kept_spell(id: String) -> Spell:
	if not definitions.has(id):
		return null
	if not _made.has(id):
		_made[id] = spell_from(id, definitions[id])
	return _made[id]


## Everything wrong with the recording. Empty when it can be played.
func problems() -> PackedStringArray:
	var found: PackedStringArray = []
	for side in [PLAYER, OPPONENT]:
		var who := "player" if side == PLAYER else "opponent"
		if name_of(side).is_empty():
			found.append("The recording does not say who the %s was." % [who])
		# A figure that is not written is taken as a duelist begins with it.
		# One that is written as something no duelist can have would be a duel
		# that was never fought: with no health, it is lost before it begins.
		var written: Dictionary = sides[side]
		if written.has("max_health") and _positive(written["max_health"], 0.0) <= 0.0:
			found.append("The recording does not say how much health the %s began with." % [who])
		if written.has("max_chi") and _positive(written["max_chi"], 0.0) <= 0.0:
			found.append("The recording does not say how much chi the %s began with." % [who])
		if written.has("chi_per_second") and _number(written["chi_per_second"], -1.0) < 0.0:
			found.append("The recording does not say how fast the %s's chi came back." % [who])
	# A spell kept badly is not played as it is now in its place, so the
	# recording cannot be played at all.
	if _unreadable_definitions != null:
		found.append(SPELLS_NOT_WRITTEN)
	for id: Variant in definitions:
		if _kept_spell(str(id)) == null:
			found.append(SPELL_NOT_WRITTEN % [id])
	if events.is_empty():
		found.append("Nothing happened in the duel.")
	var before := 0.0
	for event in events:
		if float(event["t"]) < before:
			found.append("The recording is out of order.")
			break
		before = float(event["t"])
		if int(event["kind"]) == Kind.PREPARE and spell_named(str(event.get("spell", ""))) == null \
				and not definitions.has(str(event.get("spell", ""))):
			found.append("There is no spell with the id '%s'." % [event.get("spell", "")])
			break
	return found


func to_dict() -> Dictionary:
	var written := {
		"version": VERSION,
		"game_version": game_version,
		"recorded_at": recorded_at,
		"occasion": occasion,
		"as_guest": as_guest,
		"sides": sides.duplicate(true),
		"events": events.duplicate(true),
		"seconds": seconds,
		"winner": winner,
		"mean_quality": mean_quality,
	}
	# A recording from before them does not pretend to know them.
	if knows_its_spells:
		written["fingerprints"] = fingerprints.duplicate()
	# Nor is what it noted badly mended by being left out.
	elif _unreadable_fingerprints != null:
		written["fingerprints"] = _unreadable_fingerprints
	# What could not be read as spells is written back as it was.
	if _unreadable_definitions != null:
		written["definitions"] = _unreadable_definitions
	else:
		written["definitions"] = definitions.duplicate(true)
	# One that is not starred is written as it was before stars.
	if starred:
		written["starred"] = true
	# Nor is one with no name of its own.
	if not given_name.is_empty():
		written["given_name"] = given_name
	return written


## The recording that to_dict() made, or null if `data` is not one that
## this version of the game can read. A recording of an older shape, from
## OLDEST_VERSION on, is read as well. One of version 1 keeps no spells, and
## is played with them as they are now.
static func from_dict(data: Dictionary) -> DuelRecording:
	var written_version: Variant = data.get("version")
	# int() would take 1.5 as 1: a version is a whole number, or none.
	if not _is_whole(written_version) or int(written_version) < OLDEST_VERSION or int(written_version) > VERSION:
		return null
	var written_sides: Variant = data.get("sides")
	var written_events: Variant = data.get("events")
	if written_sides is not Array or written_sides.size() != 2 or written_events is not Array:
		return null
	var recording := DuelRecording.new()
	# What is not text, or not a number, where one belongs is read as if it
	# were not there. See _number().
	recording.game_version = _text(data.get("game_version"), "")
	recording.recorded_at = _text(data.get("recorded_at"), "")
	recording.occasion = _text(data.get("occasion"), "duel")
	var written_as_guest: Variant = data.get("as_guest", false)
	recording.as_guest = written_as_guest is bool and written_as_guest
	var written_star: Variant = data.get("starred", false)
	recording.starred = written_star is bool and written_star
	recording.given_name = tidy_name(_text(data.get("given_name"), ""))
	recording.seconds = maxf(_number(data.get("seconds"), 0.0), 0.0)
	# A winner that is neither side, as 5, 0.5 or a word, says nobody won. It
	# is not taken for the nearest side: that would call the duel a defeat.
	var said_winner := _number(data.get("winner"), -1.0)
	recording.winner = int(said_winner) if said_winner == PLAYER or said_winner == OPPONENT else -1
	recording.mean_quality = clampf(_number(data.get("mean_quality"), 0.0), 0.0, 1.0)
	# A recording from before the rules of its spells were noted, or one that
	# does not say them properly, is still a recording. Whether its spells
	# have changed is not known. What it says badly is kept, to be written
	# back as it was.
	var said_prints: Variant = data.get("fingerprints")
	var written_prints: Variant = fingerprints_from(said_prints)
	if written_prints is Dictionary:
		recording.fingerprints = written_prints
		recording.knows_its_spells = true
	elif said_prints != null:
		recording._unreadable_fingerprints = said_prints.duplicate(true) if said_prints is Dictionary or said_prints is Array else said_prints
	recording._take_definitions(data.get("definitions"))
	for side in 2:
		if written_sides[side] is not Dictionary:
			return null
		recording.sides[side] = written_sides[side].duplicate(true)
	for written: Variant in written_events:
		var event := event_from(written)
		if event.is_empty():
			return null
		recording.events.append(event)
	return recording


# Takes the spells kept in a file, as they were written. None, as from a
# recording from before spells were kept, is none. Spells by id are taken
# whole, each written properly or not: problems() names one that is not.
# Anything else is kept aside to be written back, and problems() says so.
func _take_definitions(written: Variant) -> void:
	definitions = {}
	_made = {}
	_unreadable_definitions = null
	if written == null:
		return
	if written is not Dictionary:
		_unreadable_definitions = written
		return
	for id: Variant in written:
		if id is not String or String(id).is_empty():
			definitions = {}
			_unreadable_definitions = (written as Dictionary).duplicate(true)
			return
		var value: Variant = written[id]
		definitions[id] = value.duplicate(true) if value is Dictionary or value is Array else value


## `spell` as the recording keeps it: what decides a cast and what comes of
## it, as Spell.fingerprint() takes them, and its name. Empty slots, which
## the inspector can leave, are passed over, as they are when it is cast.
static func definition_of(spell: Spell) -> Dictionary:
	var strokes: Array = []
	for stroke in spell.strokes:
		if stroke != null:
			strokes.append({"rune": int(stroke.rune), "tick": stroke.tick, "x": stroke.position.x, "y": stroke.position.y})
	var effects: Array = []
	for effect in spell.effects:
		if effect != null:
			effects.append({"kind": int(effect.kind), "amount": effect.amount, "duration": effect.duration})
	return {"name": spell.display_name, "chi_cost": spell.chi_cost, "strokes": strokes, "effects": effects}


## The spell with the id `id` that definition_of() wrote as `written`, or
## null if `written` is not one that can be cast. Every figure has to be
## there and be a number, and a rune or a kind of effect one this version
## of the game has: a spell is not guessed at. A name that is not text is
## the id.
static func spell_from(id: String, written: Variant) -> Spell:
	if id.is_empty() or written is not Dictionary:
		return null
	var strokes: Variant = written.get("strokes")
	var effects: Variant = written.get("effects")
	var cost := _number(written.get("chi_cost"), NAN)
	if strokes is not Array or strokes.is_empty() or effects is not Array or is_nan(cost) or cost < 0.0:
		return null
	var spell := Spell.new()
	spell.id = StringName(id)
	var said_name: Variant = written.get("name")
	spell.display_name = said_name if said_name is String and not String(said_name).is_empty() else id
	spell.chi_cost = cost
	for stroke: Variant in strokes:
		if stroke is not Dictionary:
			return null
		var rune := _whole_or_none(stroke.get("rune"))
		var tick := _whole_or_none(stroke.get("tick"))
		var x := _number(stroke.get("x"), NAN)
		var y := _number(stroke.get("y"), NAN)
		if rune not in Rune.Type.values() or tick < 0 or is_nan(x) or is_nan(y):
			return null
		spell.strokes.append(RuneStroke.make(rune as Rune.Type, tick, Vector2(x, y)))
	for effect: Variant in effects:
		if effect is not Dictionary:
			return null
		var kind := _whole_or_none(effect.get("kind"))
		var amount := _number(effect.get("amount"), NAN)
		var duration := _number(effect.get("duration"), NAN)
		if kind not in SpellEffect.Kind.values() or is_nan(amount) or amount < 0.0 or is_nan(duration) or duration < 0.0:
			return null
		spell.effects.append(SpellEffect.make(kind as SpellEffect.Kind, amount, duration))
	# Its strokes in order, from tick 0. Where it sits on the circle was where
	# it was cast, and is not judged again.
	if not spell.problems(false).is_empty():
		return null
	return spell


## `written` as the fingerprints of a recording's spells, by id, or null if
## it is not that. It is how a recording read from a file and the rules
## sent by the host of a versus duel are both read.
static func fingerprints_from(written: Variant) -> Variant:
	if written is not Dictionary:
		return null
	var taken := {}
	for id: Variant in written:
		var value: Variant = written[id]
		if id is not String or String(id).is_empty() or value is not String or String(value).is_empty():
			return null
		taken[id] = value
	return taken


## `written` as one of the events of a recording, or {} if it is not one.
## It is how a recording read from a file and a note from the host of a
## versus duel are both read.
static func event_from(written: Variant) -> Dictionary:
	if written is not Dictionary:
		return {}
	# What was done, and on whose circle, has to be said with a whole number.
	# A word there is not taken as 0, which int() would make of it: that would
	# be a spell laid out, on the player's circle. Nor is 0.5, which int()
	# would make 0 as well.
	var kind := _whole_or_none(written.get("kind"))
	var side := _whole_or_none(written.get("side"))
	if kind not in Kind.values() or side not in [PLAYER, OPPONENT]:
		return {}
	# When it was done, and for a stroke where and by what clock, decide how
	# the duel goes when it is played again. One that is not a number is not
	# taken as 0: that would be something done at another time, or a stroke
	# made somewhere else, than it was. NAN is what _number() gives for none.
	var t := _number(written.get("t"), NAN)
	if is_nan(t):
		return {}
	# JSON has one kind of number. What has to be whole is made whole.
	var event := {"t": t, "side": side, "kind": kind}
	match kind:
		Kind.PREPARE:
			# str() of null is "<null>", an id nobody wrote. event_problems()
			# refuses a note whose spell is not text, so a note is read as before.
			event["spell"] = _text(written.get("spell"), "")
		Kind.STRIKE:
			var rune := _whole_or_none(written.get("rune"))
			if rune not in Rune.Type.values():
				return {}
			var x := _number(written.get("x"), NAN)
			var y := _number(written.get("y"), NAN)
			var usec := _number(written.get("usec"), NAN)
			if is_nan(x) or is_nan(y) or is_nan(usec):
				return {}
			event["rune"] = rune
			event["x"] = x
			event["y"] = y
			event["usec"] = int(usec)
	return event


## Everything wrong with `written` as one of the events of a recording.
## Empty when event_from() takes it whole and it is something that can be
## done in a duel in this version of the game. The guest of a versus duel
## checks each note from the host with this as it arrives.
static func event_problems(written: Variant) -> PackedStringArray:
	var found: PackedStringArray = []
	if written is not Dictionary:
		found.append("The event does not say what was done.")
		return found
	for field in ["t", "side", "kind"]:
		if not _is_number(written.get(field)):
			found.append("The event's '%s' is not a number." % [field])
	if not found.is_empty():
		return found
	# event_from() refuses these too, and would only say the event is not of
	# anything. This says which.
	for field in ["side", "kind"]:
		if not _is_whole(written[field]):
			found.append("The event's '%s' is not a whole number." % [field])
	if not found.is_empty():
		return found
	if not is_finite(float(written["t"])) or float(written["t"]) < 0.0:
		found.append("The event is of something done before the duel began.")
	# A stroke's own figures are named here. event_from() refuses a stroke
	# whose place or clock is not a number, and would only say it is not of
	# anything.
	if int(written["kind"]) == Kind.STRIKE:
		for field in ["rune", "x", "y", "usec"]:
			if not _is_number(written.get(field)) or not is_finite(float(written[field])):
				found.append("The event's '%s' is not a number." % [field])
			elif field in ["rune", "usec"] and not _is_whole(written[field]):
				found.append("The event's '%s' is not a whole number." % [field])
		if _is_number(written.get("usec")) and float(written["usec"]) < 0.0:
			found.append("The stroke was made before its caster's clock began.")
	if found.is_empty() and event_from(written).is_empty():
		found.append("The event is not of anything that can be done in a duel.")
		return found
	if int(written["kind"]) == Kind.PREPARE:
		if written.get("spell") is not String or not SpellLibrary.has_spell(StringName(written["spell"])):
			found.append("There is no spell with the id '%s'." % [written.get("spell", "")])
	return found


## Writes the recording to `path`, whole or not at all: a recording that
## could not all be written is not left half written. See KeptFile.
func write(path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return KeptFile.write(path, JSON.stringify(to_dict()))


## Reads the recording at `path`. Returns null if there is none, or if
## what is there cannot be read.
static func read(path: String) -> DuelRecording:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or json.data is not Dictionary:
		return null
	var recording := from_dict(json.data)
	if recording != null:
		recording.kept_at = path
	return recording


## Why the file at `path` cannot be read as a recording, in a sentence.
## Empty when read() can read it.
static func why_unreadable(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "The file is no longer there."
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or json.data is not Dictionary:
		return DAMAGED
	var data: Dictionary = json.data
	if from_dict(data) != null:
		return ""
	var written_version: Variant = data.get("version")
	if not _is_whole(written_version) or int(written_version) <= 0:
		return DAMAGED
	if int(written_version) > VERSION:
		var fought_in: Variant = data.get("game_version", "")
		var which := " (%s)" % [fought_in] if fought_in is String and not String(fought_in).is_empty() else ""
		return "It was recorded by a later version of the game%s, which writes recordings in a way this one cannot read." % [which]
	if int(written_version) < OLDEST_VERSION:
		return "It was recorded by an earlier version of the game, which wrote recordings in a way this one no longer reads."
	# Of a shape this version reads, and still not read.
	return DAMAGED_IN_PART


## Whether the file at `path` says it is starred. Only the star is read,
## so a star is kept on a recording this version cannot read.
static func is_starred_at(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or json.data is not Dictionary:
		return false
	var said: Variant = json.data.get("starred", false)
	return said is bool and said


## Stars the recording, or takes its star away, and writes it back to the
## file it is kept in. If it cannot be written there, nothing changes and
## the error is returned.
func set_starred(on: bool) -> Error:
	var was := starred
	starred = on
	var error := _write_again()
	if error != OK:
		starred = was
		push_warning("The star could not be kept at %s: %s" % [kept_at, error_string(error)])
	return error


## Gives the recording a name, tidied as tidy_name() tidies it, or takes
## its name away with "", and writes it back to the file it is kept in. If
## it cannot be written there, nothing changes and the error is returned.
func set_given_name(text: String) -> Error:
	var tidy := tidy_name(text)
	if tidy == given_name:
		return OK
	var was := given_name
	given_name = tidy
	var error := _write_again()
	if error != OK:
		given_name = was
		push_warning("The name could not be kept at %s: %s" % [kept_at, error_string(error)])
	return error


## Writes the recording again in place of the file it is kept in, whole or
## not at all. A recording in no file, one whose file is no longer there
## and one whose file is read-only are not written, and the error says
## which: a file that was taken away is not made again, and one that was
## made read-only is not written round.
func _write_again() -> Error:
	if kept_at.is_empty():
		return ERR_FILE_BAD_PATH
	if not FileAccess.file_exists(kept_at):
		return ERR_FILE_NOT_FOUND
	if is_read_only(kept_at):
		return ERR_FILE_NO_PERMISSION
	return write(kept_at)


## Writes the recording into `directory` under a name made of when it was
## fought and against whom, and throws away the oldest recordings there
## if there are now too many. Starred ones are never thrown away, and are
## not counted. Returns where it was written, or "".
## It never writes over another recording: one with the same name has a
## number added to it, so the later of the two is listed first.
func keep_in(directory: String) -> String:
	var against := name_of(OPPONENT).to_snake_case().validate_filename()
	var stem := directory.path_join("%s_%s" % [recorded_at.replace(":", "-"), against])
	var path := stem + ".json"
	# Two duels begun in the same second against the same foe, as the two
	# sides of a versus duel played on one machine can be, are two recordings.
	var copy := 2
	# Nor over one left under its writing name: that is a recording written
	# whole, taken up under this name the next time the recordings are
	# listed. See KeptFile.
	while FileAccess.file_exists(path) or FileAccess.file_exists(path + KeptFile.WRITING):
		path = "%s_%d.json" % [stem, copy]
		copy += 1
	var error := write(path)
	# A recording written whole that could not then be moved to its own name,
	# as when another program holds the new file for a moment, is left under
	# its writing name. Nothing was there before, so it is this one. It is
	# taken up as the recordings are listed below, or the next time they are,
	# so it was recorded, and the player is not told otherwise.
	if error != OK and FileAccess.file_exists(path + KeptFile.WRITING):
		error = OK
	if error != OK:
		# The folder is made before the file is opened. One that is not there
		# then could not be made.
		keep_error = ERR_CANT_CREATE if error == ERR_FILE_NOT_FOUND else error
		push_warning("The duel could not be recorded at %s: %s" % [path, error_string(error)])
		return ""
	keep_error = OK
	kept_at = path
	var unstarred: Array[String] = []
	for kept in paths_in(directory):
		if not is_starred_at(kept):
			unstarred.append(kept)
	for old in unstarred.slice(KEEP):
		DirAccess.remove_absolute(old)
	return path


## Where the recordings in `directory` are, the newest first.
static func paths_in(directory: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(directory)
	if dir == null:
		return found
	# A recording written again, as a star is, whose old file was removed
	# before the new one could take its place, is only under its writing
	# name. It is taken up, so that it is not lost from the list. See KeptFile.
	for file in dir.get_files():
		if file.ends_with(".json" + KeptFile.WRITING):
			KeptFile.recover(directory.path_join(file.trim_suffix(KeptFile.WRITING)))
	for file in dir.get_files():
		if file.ends_with(".json"):
			found.append(directory.path_join(file))
	# They are named by when they were fought, so this is by age. Two begun
	# in the same second against the same foe are told apart by a number,
	# the later the higher, and it is compared as a number: as text, _10
	# would come before _2.
	found.sort_custom(func (a: String, b: String): return kept_later(a, b))
	return found


## Whether the recording at `a` was kept after the one at `b`, by their
## names as keep_in() gives them. It is the order paths_in() lists them in,
## and the replays menu too.
static func kept_later(a: String, b: String) -> bool:
	var first := _stem_and_copy(a)
	var second := _stem_and_copy(b)
	if first[0] != second[0]:
		return first[0] > second[0]
	return first[1] > second[1]


# The name keep_in() began from for the file at `path`, and which copy of
# it the file is: 1 for the first, 2 for "_2" and so on. A foe whose name
# ends in a number is read as a copy of a name without it. Its own copies
# begin with its whole name, which sorts above that, so they are still
# listed before it.
static func _stem_and_copy(path: String) -> Array:
	var stem := path.get_file().trim_suffix(".json")
	var number := stem.get_slice("_", stem.get_slice_count("_") - 1)
	if stem.get_slice_count("_") > 1 and number.is_valid_int() and str(int(number)) == number and int(number) >= 2:
		return [stem.trim_suffix("_" + number), int(number)]
	return [stem, 1]


## The recordings in `directory` that can be read, the newest first.
static func all_in(directory: String) -> Array[DuelRecording]:
	var found: Array[DuelRecording] = []
	for path in paths_in(directory):
		var recording := read(path)
		if recording != null:
			found.append(recording)
	return found


## Keeps the recording in `directory`, as keep_in() does. Returns "" if it
## was kept, and otherwise what to tell the player: that it was not, and
## what stopped it.
func keep_or_say_why(directory: String) -> String:
	if not keep_in(directory).is_empty():
		return ""
	return NOT_RECORDED % [what_stopped(keep_error)]


## `text` as the name of a recording: on one line, without space around
## it, and no longer than MAX_NAME_LENGTH.
static func tidy_name(text: String) -> String:
	var one_line := text.replace("\r", " ").replace("\n", " ").replace("\t", " ")
	return one_line.strip_edges().left(MAX_NAME_LENGTH).strip_edges()


## Whether the file at `path` is there and may not be written: it is
## read-only, or the game is not let change it. It is opened to be written
## and not written, which changes nothing in it.
static func is_read_only(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	if FileAccess.get_read_only_attribute(path):
		return true
	return FileAccess.open(path, FileAccess.READ_WRITE) == null


## Deletes the recording, or the file that could not be read as one, at
## `path`, and what was left of writing it again, if anything: that would
## otherwise be taken up in its place the next time the recordings are
## listed. A read-only file is not deleted. Returns ERR_FILE_NOT_FOUND if
## it was no longer there.
static func delete_at(path: String) -> Error:
	var leftover := path + KeptFile.WRITING
	if not FileAccess.file_exists(path):
		if FileAccess.file_exists(leftover):
			DirAccess.remove_absolute(leftover)
		return ERR_FILE_NOT_FOUND
	if is_read_only(path):
		return ERR_FILE_NO_PERMISSION
	var error := DirAccess.remove_absolute(path)
	if error == OK and FileAccess.file_exists(leftover):
		DirAccess.remove_absolute(leftover)
	return error


## Copies the file at `from` to `to` as it is, whole or not at all, as a
## recording is exported. A file that could not be read as a recording is
## copied all the same, to be mended elsewhere. It is not copied over
## itself. A recording that is there but cannot be read is
## ERR_FILE_CANT_READ, so that it is not taken for the folder the copy
## goes to.
static func copy_file(from: String, to: String) -> Error:
	if not FileAccess.file_exists(from):
		return ERR_FILE_NOT_FOUND
	if _same_place(from, to):
		return ERR_ALREADY_IN_USE
	var bytes := FileAccess.get_file_as_bytes(from)
	var read_error := FileAccess.get_open_error()
	if bytes.is_empty() and read_error != OK:
		# It is the recording that could not be read, not the folder the copy
		# goes to that could not be written.
		return read_error if read_error == ERR_FILE_NOT_FOUND else ERR_FILE_CANT_READ
	var error := KeptFile.write_bytes(to, bytes)
	# A copy that could not be moved into place is kept under its writing
	# name, for recover(). Nothing recovers what is in the folder a copy goes
	# to, and the recording is still where it was, so it is not left there.
	if error != OK and not FileAccess.file_exists(to) and FileAccess.file_exists(to + KeptFile.WRITING):
		DirAccess.remove_absolute(to + KeptFile.WRITING)
	# The copy is new, so what was not found is the folder it goes in.
	return ERR_CANT_CREATE if error == ERR_FILE_NOT_FOUND else error


## What stopped a recording's file being written or copied, in a
## sentence, from the error that was returned. For a delete, see
## what_stopped_deleting().
static func what_stopped(error: Error) -> String:
	match error:
		ERR_FILE_NOT_FOUND:
			return "Its file is no longer there."
		ERR_FILE_BAD_PATH:
			return "It is kept in no file."
		ERR_FILE_NO_PERMISSION, ERR_UNAUTHORIZED:
			return "The file, or the folder it is in, is read-only."
		ERR_FILE_CANT_OPEN, ERR_CANT_CREATE:
			return "The folder could not be written to: it may be read-only, or have been removed."
		ERR_FILE_CANT_WRITE, ERR_OUT_OF_MEMORY:
			return "Not all of it could be written: the disk may be full."
		ERR_ALREADY_IN_USE:
			return "That is where it is kept already."
		ERR_FILE_CANT_READ:
			return "Its file could not be read: another program may be using it, or the game may not be let read it."
	return "Something stopped it (%s): the file may be in use, or the disk full." % [error_string(error)]


## What stopped a recording's file being deleted, in a sentence, from the
## error delete_at() returned. Nothing is written by a delete, so it is
## never a full disk. A file the system would not remove is FAILED: it is
## in use, or its folder may not be changed.
static func what_stopped_deleting(error: Error) -> String:
	match error:
		ERR_FILE_NOT_FOUND, ERR_FILE_BAD_PATH, ERR_FILE_NO_PERMISSION, ERR_UNAUTHORIZED:
			return what_stopped(error)
	return "Something stopped it (%s): the file may be in use, or the folder it is in read-only." % [error_string(error)]


# Whether `a` and `b` are the same file, however each is written.
static func _same_place(a: String, b: String) -> bool:
	var first := ProjectSettings.globalize_path(a).simplify_path()
	var second := ProjectSettings.globalize_path(b).simplify_path()
	if OS.get_name() == "Windows":
		return first.replace("\\", "/").to_lower() == second.replace("\\", "/").to_lower()
	return first == second


static func _is_number(value: Variant) -> bool:
	return value is int or value is float


# `value` as a number: one that is a number, or text that is one. Anything
# else, as a recording mended by hand can have where a number belongs, is
# `otherwise`, as if it were not written. int() and float() of null, a list
# or a dictionary give no number: they stop the read part-way, and the
# replays menu and the replay arena with it. A number too large to be one,
# as 1e999 is read, is `otherwise` too. It is the rule SaveGame reads by.
static func _number(value: Variant, otherwise: float) -> float:
	var number := otherwise
	if value is float or value is int:
		number = float(value)
	elif value is String and (value as String).is_valid_float():
		number = (value as String).to_float()
	return number if is_finite(number) else otherwise


# `value` as a whole number: one that is one, or text that is one. Anything
# else, 0.5 as much as a word, is -1. Nothing read with it is below 0.
static func _whole_or_none(value: Variant) -> int:
	var number := _number(value, NAN)
	if is_nan(number) or number != floorf(number):
		return -1
	return int(number)


# `value` as a number above 0, or `otherwise`.
static func _positive(value: Variant, otherwise: float) -> float:
	var number := _number(value, otherwise)
	return number if number > 0.0 else otherwise


# `value` if it is text, and otherwise `otherwise`. str() of anything else
# is text nobody wrote: of null, it is "<null>".
static func _text(value: Variant, otherwise: String) -> String:
	if value is String:
		return value
	return otherwise


# JSON has one kind of number, so a whole number may arrive as 2.0.
static func _is_whole(value: Variant) -> bool:
	return _is_number(value) and is_finite(float(value)) and float(value) == floorf(float(value))
