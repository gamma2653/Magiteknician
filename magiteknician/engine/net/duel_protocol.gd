class_name DuelProtocol
extends RefCounted
## The messages two machines exchange to fight a duel, and the checks made
## on them when they arrive.
##
## Messages are dictionaries holding nothing but numbers, strings and
## booleans, so that any transport can carry them and they survive JSON.
## Spells are named by id.
##
## What goes over the wire is strokes, not verdicts. Each side sends where
## and when its strokes landed, by its own clock, and the other side puts
## them through a spell circle of its own. Two things follow. The
## opponent's spell can be watched as it takes shape. And because a cast
## is judged on its rhythm at whatever tempo and from whatever starting
## time, the delay of the network cannot spoil it: a stroke that arrives
## late was still struck when its sender says it was.

## Bumped when a message changes shape. Peers with different versions
## should not duel.
const VERSION := 1

const TYPE := "type"

## Before the duel: who I am, and which version of the game I have.
const HELLO := "hello"
## From the host, before the duel: both players' names as the duel will
## have them. Both sides go to the arena.
const START := "start"
## From the host: the duel is under way.
const GO := "go"
## A cast has begun. Carries the spell's id.
const BEGIN := "begin"
## A stroke was made, on target or not.
const STROKE := "stroke"
## The cast in progress was given up.
const ABANDON := "abandon"
## From the host: the state of both duelists.
const SNAPSHOT := "snapshot"
## From the host: a cast took effect. Carries a line for the combat log,
## and what the cast did, for it to be shown. A host from before spells
## were shown sends the line alone, and that is still a message.
const RESOLVED := "resolved"
## From the host: the receiver's cast was broken or refused.
const BROKEN := "broken"
## From the host: the duel is over.
const FINISHED := "finished"
## After the duel, from either: I would fight it again. When both have
## said so, both go back to the beginning.
const REMATCH := "rematch"
## From the host, once the duel has begun: something it has written down
## in its recording of the duel, as it wrote it. The guest keeps a copy.
## A guest from before there were copies passes it over, as it does any
## message it does not know, and a host from before sends none.
##
## Only the shape of a note is checked here. Whether what it says was done
## could have been done is for the recording to say, and the mirror asks
## it. The duel itself uses this protocol, so this protocol must not depend
## on the recording, which depends on the autoloads the duel is reached from.
const NOTED := "noted"
## From the host, once the duel has begun: the fingerprint of each spell
## the two players brought, by id, as the host's game has them. The guest
## keeps them with its copy of the recording, which can then say whether
## any of them has changed since. A guest from before passes it over, and
## a host from before sends none.
const RULES := "rules"

## A message of rules names no more spells than this.
const MAX_RULES := 64
## Nor is a fingerprint in it longer than this.
const MAX_FINGERPRINT_LENGTH := 64
## From the host, once the duel has begun, after its rules: one of the
## spells brought, as the host's recording keeps it (see definition_of()
## in engine/replay/duel_recording.gd). The guest keeps it with its copy of the
## recording, which is then played with the spell as the host had it. Each
## spell goes in a message of its own. A guest from before passes it over,
## and a host from before sends none.
##
## Only its shape and its size are checked here. Whether it is a spell that
## can be cast is for the recording to say, and the mirror asks it.
const DEFINITION := "definition"

## A spell sent has a name no longer than this. The host cuts it to this.
const MAX_SPELL_NAME_LENGTH := 32
## Nor more strokes than this.
const MAX_SPELL_STROKES := 32
## Nor more effects than this.
const MAX_SPELL_EFFECTS := 8

## Names are cut to this many characters.
const MAX_NAME_LENGTH := 16
## A line for the combat log is cut to this many characters.
const MAX_LINE_LENGTH := 300

## Strokes closer together than this, in microseconds, were not made by a
## hand.
const MIN_STROKE_GAP_USEC := 15_000
## A cast cannot have taken longer by its own account than it took to
## arrive, give or take this much, in microseconds.
const ARRIVAL_SLACK_USEC := 750_000
## No time in a message is longer than this, in microseconds. It is over a
## century, and still a whole number that can be added to a clock.
const MAX_USEC := 1 << 52
## No stroke is made further than this from the middle of its circle, across
## or down. It is far off any screen. A number much larger is finite as it
## arrives and not in a Vector2, and a recording with such a stroke in it
## could not be read again.
const MAX_DISTANCE := 1_000_000.0

# What a snapshot says of a duelist in numbers.
const _FIGURES: Array[String] = [
	"health", "max_health", "chi", "max_chi", "ward", "ward_seconds_left",
	"ward_reflect", "chill", "chill_seconds_left", "cadence_links",
]


## What type `message` says it is, or "" if it is not a message or does not
## say so in text. Ask this and not the message: what arrived may have a
## number there, and a number cannot be compared with text.
static func type_of(message: Variant) -> String:
	if message is not Dictionary:
		return ""
	var type: Variant = message.get(TYPE)
	if type is not String:
		return ""
	return type


## `spells` are the ids of the spells the player brings. A player from
## before there were loadouts says nothing of them, and brings them all.
##
## The greeting also says which spells the sender's game has, so that
## neither player brings a spell the other's game has never heard of. Two
## versions of the game with different spells can still duel, with the
## spells they share.
static func hello(player_name: String, spells: Array = []) -> Dictionary:
	var message := {TYPE: HELLO, "version": VERSION, "name": tidy_name(player_name)}
	if not spells.is_empty():
		message["spells"] = spells.map(func (id): return String(id))
	message["library"] = Loadout.every_spell().map(func (id): return String(id))
	return message


## The spells that the sender of `greeting` and this game both have.
static func spells_in_common(greeting: Dictionary) -> Array[StringName]:
	var theirs: Variant = greeting.get("library")
	if theirs is not Array:
		theirs = Loadout.LEGACY
	return Loadout.in_common(Loadout.every_spell(), theirs)


## `host_spells` and `guest_spells` are what each brings, as the duel will
## have it.
static func start(host_name: String, guest_name: String, host_spells: Array = [], guest_spells: Array = []) -> Dictionary:
	var message := {TYPE: START, "host": host_name, "guest": guest_name}
	if not host_spells.is_empty():
		message["host_spells"] = host_spells.map(func (id): return String(id))
	if not guest_spells.is_empty():
		message["guest_spells"] = guest_spells.map(func (id): return String(id))
	return message


## The spells a message says are brought, under `field`, made fit to
## bring. Empty if it says nothing of them.
static func spells_in(message: Dictionary, field: String = "spells") -> Array[StringName]:
	var said: Variant = message.get(field)
	if said is not Array or said.is_empty():
		return []
	# Of the spells this game has. One it has not is left out, and not
	# refused: it is a spell from a version this one has not caught up with.
	return Loadout.in_common(Loadout.tidy(said, said), Loadout.every_spell())


static func go() -> Dictionary:
	return {TYPE: GO}


## `name` made fit to show: trimmed, cut to length, and never empty.
static func tidy_name(player_name: String, fallback: String = "Caster") -> String:
	var tidy := one_line(player_name).strip_edges().left(MAX_NAME_LENGTH).strip_edges()
	return fallback if tidy.is_empty() else tidy


## `line`, for the combat log, made fit to show: on one line and cut to
## length.
static func tidy_line(line: String) -> String:
	return one_line(line).left(MAX_LINE_LENGTH)


## `text` with a space for each line break and control character in it, and
## without the marks that turn the direction text is written in, which would
## turn round what is written after it too, or the characters that have no
## width, of which a name could be made that nobody can see. The one that
## joins emoji is left.
static func one_line(text: String) -> String:
	var plain := ""
	for i in text.length():
		var code := text.unicode_at(i)
		if code < 0x20 or (code >= 0x7F and code <= 0x9F) or code == 0x2028 or code == 0x2029:
			plain += " "
		elif code == 0x061C or code == 0x200E or code == 0x200F or (code >= 0x202A and code <= 0x202E) or (code >= 0x2066 and code <= 0x2069):
			continue
		elif code == 0x200B or code == 0x2060 or code == 0xFEFF:
			continue
		else:
			plain += text[i]
	return plain


## The names two players will have in a duel. They have to differ, since
## the combat log tells the players apart by name.
static func names_for_duel(host_name: String, guest_name: String) -> Array[String]:
	var host := tidy_name(host_name, "Host")
	var guest := tidy_name(guest_name, "Guest")
	if host == guest:
		guest = "%s II" % [guest.left(MAX_NAME_LENGTH - 3).strip_edges()]
		if guest == host:
			# A name as long as a name can be, that ends so already.
			guest = "%s III" % [guest.left(MAX_NAME_LENGTH - 4).strip_edges()]
	return [host, guest]


static func begin(spell: Spell) -> Dictionary:
	return {TYPE: BEGIN, "spell": String(spell.id)}


## A stroke of `rune` at `location` on the circle, `offset_usec` after the
## first stroke of the cast.
##
## The first stroke of a cast can say how long it was after the first
## stroke of the sender's last cast, in `since_usec`. That is what lets a
## cast be judged to follow the one before it: the casts reach the other
## machine as far apart as the network made them, and were made as far
## apart as the sender says.
static func stroke(rune: Rune.Type, location: Vector2, offset_usec: int, since_usec: int = -1) -> Dictionary:
	var message := {TYPE: STROKE, "rune": int(rune), "x": location.x, "y": location.y, "t": offset_usec}
	if since_usec >= 0:
		message["since"] = since_usec
	return message


static func abandon() -> Dictionary:
	return {TYPE: ABANDON}


## The state of a duel, from the host's side. `elapsed` is in seconds.
static func snapshot(host: Duelist, guest: Duelist, elapsed: float) -> Dictionary:
	return {TYPE: SNAPSHOT, "host": host.to_dict(), "guest": guest.to_dict(), "elapsed": elapsed}


static func resolved(outcome: SpellOutcome, by_host: bool) -> Dictionary:
	var message := outcome.to_dict()
	message[TYPE] = RESOLVED
	message["by_host"] = by_host
	message["line"] = outcome.describe()
	return message


## The receiver's cast of `spell` came to nothing. `refused` is true if it
## could not be afforded, false if it was broken by the other side.
static func broken(spell: Spell, refused: bool) -> Dictionary:
	return {TYPE: BROKEN, "spell": String(spell.id) if spell != null else "", "refused": refused}


## `guest_quality` is the mean quality of the casts the guest finished, as
## they were judged here, for the guest's recording of the duel.
static func finished(host_won: bool, guest_quality: float = -1.0) -> Dictionary:
	var message := {TYPE: FINISHED, "host_won": host_won}
	if guest_quality >= 0.0:
		message["guest_quality"] = guest_quality
	return message


static func rematch() -> Dictionary:
	return {TYPE: REMATCH}


## `event` is one of the events of the host's recording of the duel, in
## which the host is the player.
static func noted(event: Dictionary) -> Dictionary:
	return {TYPE: NOTED, "event": event.duplicate()}


## `fingerprints` are the ids of the spells brought and the fingerprint of
## each, as the recording of the duel has them.
static func rules(fingerprints: Dictionary) -> Dictionary:
	return {TYPE: RULES, "spells": fingerprints.duplicate()}


## `written` is the spell with the id `id` as the recording of the duel
## keeps it. Its name is cut to MAX_SPELL_NAME_LENGTH, so that the guest
## does not refuse it.
static func definition(id: String, written: Dictionary) -> Dictionary:
	var spell := written.duplicate(true)
	if spell.get("name") is String:
		spell["name"] = String(spell["name"]).left(MAX_SPELL_NAME_LENGTH)
	return {TYPE: DEFINITION, "id": id, "spell": spell}


## Everything wrong with `message` as it arrived. Empty when it is fit to
## act on. This checks the shape of the message and nothing about whether
## it makes sense at this point in the duel.
static func problems(message: Variant) -> PackedStringArray:
	var found: PackedStringArray = []
	if message is not Dictionary:
		found.append("The message is not a dictionary.")
		return found
	var type: Variant = message.get(TYPE)
	if type is not String:
		found.append("The message does not say what type it is.")
		return found
	match type:
		HELLO:
			if not _is_number(message.get("version")):
				found.append("The greeting does not say which version it is from.")
			if message.get("name") is not String:
				found.append("The greeting has no name in it.")
			if message.has("spells") and not _are_spells(message["spells"]):
				found.append("The greeting does not say properly which spells are brought.")
		START:
			for side in ["host", "guest"]:
				if message.get(side) is not String or String(message.get(side, "")).is_empty():
					found.append("The start does not name the %s." % [side])
				if message.has(side + "_spells") and not _are_spells(message[side + "_spells"]):
					found.append("The start does not say properly which spells the %s brings." % [side])
		GO:
			pass
		BEGIN:
			if message.get("spell") is not String:
				found.append("A cast began without naming its spell.")
			elif not SpellLibrary.has_spell(StringName(message["spell"])):
				found.append("There is no spell with the id '%s'." % [message["spell"]])
		STROKE:
			for field in ["rune", "x", "y", "t"]:
				if not _is_number(message.get(field)):
					found.append("The stroke's '%s' is not a number." % [field])
			if found.is_empty():
				if int(message["rune"]) not in Rune.Type.values():
					found.append("There is no rune numbered %d." % [int(message["rune"])])
				if absf(float(message["x"])) > MAX_DISTANCE or absf(float(message["y"])) > MAX_DISTANCE:
					found.append("The stroke was made nowhere near its circle.")
				if not _is_time(message["t"]):
					found.append("The stroke was made before its cast began, or at no time there is.")
				if message.has("since") and not _is_time(message["since"]):
					found.append("The stroke does not say properly how long it was after the last cast.")
		ABANDON:
			pass
		SNAPSHOT:
			for side in ["host", "guest"]:
				if message.get(side) is not Dictionary:
					found.append("The snapshot has no %s." % [side])
				elif not _is_a_duelist(message[side]):
					found.append("The snapshot does not say properly how the %s stands." % [side])
			if not _is_number(message.get("elapsed")) or float(message["elapsed"]) < 0.0:
				found.append("The snapshot does not say how long the duel has run.")
		RESOLVED:
			if message.get("by_host") is not bool:
				found.append("The outcome does not say whose cast it was.")
			if message.get("line") is not String:
				found.append("The outcome has no description.")
			if message.has("entries"):
				# It says what the cast did, and has to say it properly.
				if message.get("spell") is not String:
					found.append("The outcome does not name its spell.")
				elif not SpellLibrary.has_spell(StringName(message["spell"])):
					found.append("There is no spell with the id '%s'." % [message["spell"]])
				for field in ["grade", "quality", "potency"]:
					if not _is_number(message.get(field)):
						found.append("The outcome's '%s' is not a number." % [field])
				if message["entries"] is not Array:
					found.append("What the cast did is not a list.")
				else:
					for entry: Variant in message["entries"]:
						if entry is not Dictionary or not _is_number(entry.get("kind")) \
								or int(entry["kind"]) not in SpellEffect.Kind.values():
							found.append("The outcome has an effect of no known kind.")
							break
		BROKEN:
			if message.get("refused") is not bool:
				found.append("The message does not say whether the cast was refused or broken.")
			if message.has("spell") and message["spell"] is not String:
				found.append("The message does not say properly which cast came to nothing.")
		FINISHED:
			if message.get("host_won") is not bool:
				found.append("The message does not say who won.")
			if message.has("guest_quality") and not _is_number(message["guest_quality"]):
				found.append("The message does not say properly how well the guest cast.")
		REMATCH:
			pass
		NOTED:
			if message.get("event") is not Dictionary:
				found.append("The note does not say what was done.")
		RULES:
			var said: Variant = message.get("spells")
			if said is not Dictionary or said.size() > MAX_RULES:
				found.append("The rules do not say properly which spells they are of.")
			else:
				for id: Variant in said:
					var value: Variant = said[id]
					if id is not String or String(id).is_empty() or value is not String \
							or String(value).is_empty() or String(value).length() > MAX_FINGERPRINT_LENGTH:
						found.append("The rules of a spell are not written properly.")
						break
		DEFINITION:
			if message.get("id") is not String:
				found.append("The spell sent does not say its id.")
			elif not SpellLibrary.has_spell(StringName(message["id"])):
				found.append("There is no spell with the id '%s'." % [message["id"]])
			var spell: Variant = message.get("spell")
			if spell is not Dictionary:
				found.append("The spell sent is not written as a spell.")
			else:
				var said_name: Variant = spell.get("name")
				if said_name is not String or String(said_name).length() > MAX_SPELL_NAME_LENGTH:
					found.append("The spell sent does not have a name that can be shown.")
				var strokes: Variant = spell.get("strokes")
				if strokes is not Array or strokes.is_empty() or strokes.size() > MAX_SPELL_STROKES:
					found.append("The spell sent does not have strokes that can be cast.")
				var effects: Variant = spell.get("effects")
				if effects is not Array or effects.size() > MAX_SPELL_EFFECTS:
					found.append("The spell sent does not say properly what it does.")
		_:
			found.append("There is no message of type '%s'." % [type])
	return found


## `line`, which the host wrote with the casters' names in it, as it
## should read to the player called `name`: "Gil cast Spark" becomes
## "You cast Spark", and "Gil's Spark fizzled" becomes "Your Spark fizzled".
static func in_second_person(line: String, name: String) -> String:
	if name.is_empty():
		return line
	if line.begins_with("%s's " % [name]):
		return "Your " + line.trim_prefix("%s's " % [name])
	if line.begins_with("%s cast " % [name]):
		return "You cast " + line.trim_prefix("%s cast " % [name])
	return line


## Passes `message` through JSON and back, as a transport would.
static func through_json(message: Dictionary) -> Variant:
	return JSON.parse_string(JSON.stringify(message))


# True if `value` is a list of the ids of spells, and no more of them
# than can be brought. They need not be spells this game has.
static func _are_spells(value: Variant) -> bool:
	if value is not Array or value.size() > Loadout.SIZE:
		return false
	for id: Variant in value:
		if id is not String or String(id).is_empty():
			return false
	return true


# True if what a snapshot says of a duelist can be taken as it is. A part
# that is missing is left as it was, so only what is there is looked at.
static func _is_a_duelist(said: Dictionary) -> bool:
	for field in _FIGURES:
		if said.has(field) and not _is_number(said[field]):
			return false
	for field: String in ["max_health", "max_chi"]:
		if said.has(field) and float(said[field]) <= 0.0:
			return false
	return not said.has("casting") or said["casting"] is String


# True if `value` is a length of time, in microseconds, that can be reckoned
# with.
static func _is_time(value: Variant) -> bool:
	return _is_number(value) and float(value) >= 0.0 and float(value) <= MAX_USEC


# True if `value` is a number, and not one too large to be one: JSON's 1e999
# is read as INF, of which int() makes no telling what.
static func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))
