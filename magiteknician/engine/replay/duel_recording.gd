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
## The file is JSON, as the save is.

enum Kind {
	## A spell was laid out on the circle.
	PREPARE,
	## A stroke was made, on target or not.
	STRIKE,
	## The cast in progress was given up.
	ABANDON,
}

## Bumped when a recording changes shape.
const VERSION := 1
const PLAYER := 0
const OPPONENT := 1
## No more than this many recordings are kept. The oldest go first.
const KEEP := 30
## A recording begins its strokes' clocks here, in microseconds. Where
## they began in the duel is nobody's business.
const CLOCK_STARTS := 1_000_000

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
## "chi_per_second" and "spells", which is the ids of what they brought.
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


## Writes `duelist` down as the one on `side`.
func describe_side(side: int, duelist: Duelist, title: String = "") -> void:
	sides[side] = {
		"name": duelist.display_name,
		"title": title,
		"max_health": duelist.max_health,
		"max_chi": duelist.max_chi,
		"chi_per_second": duelist.chi_per_second,
		"spells": duelist.spellbook.ids().map(func (id): return String(id)),
	}


## The duelist on `side`, as they began.
func duelist(side: int) -> Duelist:
	var written: Dictionary = sides[side]
	var made := Duelist.new(str(written.get("name", "")), float(written.get("max_health", 100.0)), float(written.get("max_chi", 100.0)))
	made.chi_per_second = float(written.get("chi_per_second", made.chi_per_second))
	made.spellbook = Spellbook.of(_known(written.get("spells", [])))
	return made


func name_of(side: int) -> String:
	return str(sides[side].get("name", ""))


func title_of(side: int) -> String:
	return str(sides[side].get("title", ""))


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
	if fought_in_another_version():
		parts.append("fought in %s, played by the rules of %s" % [game_version, SelfCheck.version()])
	return " · ".join(parts)


## Whether the duel was fought in a version of the game other than this
## one. It is played back by this version's rules, and if a spell has
## changed since, it may not go as it went. A recording that does not say
## which version it was fought in is taken to be of this one.
func fought_in_another_version() -> bool:
	var now := SelfCheck.version()
	return not game_version.is_empty() and not now.is_empty() and game_version != now


## Everything wrong with the recording. Empty when it can be played.
func problems() -> PackedStringArray:
	var found: PackedStringArray = []
	for side in [PLAYER, OPPONENT]:
		if name_of(side).is_empty():
			found.append("The recording does not say who the %s was." % ["player" if side == PLAYER else "opponent"])
	if events.is_empty():
		found.append("Nothing happened in the duel.")
	var before := 0.0
	for event in events:
		if float(event["t"]) < before:
			found.append("The recording is out of order.")
			break
		before = float(event["t"])
		if int(event["kind"]) == Kind.PREPARE and not SpellLibrary.has_spell(StringName(str(event.get("spell", "")))):
			found.append("There is no spell with the id '%s'." % [event.get("spell", "")])
			break
	return found


func to_dict() -> Dictionary:
	return {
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


## The recording that to_dict() made, or null if `data` is not one that
## this version of the game can read.
static func from_dict(data: Dictionary) -> DuelRecording:
	if int(data.get("version", 0)) != VERSION:
		return null
	var written_sides: Variant = data.get("sides")
	var written_events: Variant = data.get("events")
	if written_sides is not Array or written_sides.size() != 2 or written_events is not Array:
		return null
	var recording := DuelRecording.new()
	recording.game_version = str(data.get("game_version", ""))
	recording.recorded_at = str(data.get("recorded_at", ""))
	recording.occasion = str(data.get("occasion", "duel"))
	var written_as_guest: Variant = data.get("as_guest", false)
	recording.as_guest = written_as_guest is bool and written_as_guest
	recording.seconds = float(data.get("seconds", 0.0))
	recording.winner = clampi(int(data.get("winner", -1)), -1, OPPONENT)
	recording.mean_quality = float(data.get("mean_quality", 0.0))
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


## `written` as one of the events of a recording, or {} if it is not one.
## It is how a recording read from a file and a note from the host of a
## versus duel are both read.
static func event_from(written: Variant) -> Dictionary:
	if written is not Dictionary:
		return {}
	var kind := int(written.get("kind", -1))
	var side := int(written.get("side", -1))
	if kind not in Kind.values() or side not in [PLAYER, OPPONENT]:
		return {}
	# JSON has one kind of number. What has to be whole is made whole.
	var event := {"t": float(written.get("t", 0.0)), "side": side, "kind": kind}
	match kind:
		Kind.PREPARE:
			event["spell"] = str(written.get("spell", ""))
		Kind.STRIKE:
			var rune := int(written.get("rune", -1))
			if rune not in Rune.Type.values():
				return {}
			event["rune"] = rune
			event["x"] = float(written.get("x", 0.0))
			event["y"] = float(written.get("y", 0.0))
			event["usec"] = int(written.get("usec", 0))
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
	# event_from() makes these whole, and would quietly take a side of 0.5 as
	# side 0: something the host never wrote down.
	for field in ["side", "kind"]:
		if not _is_whole(written[field]):
			found.append("The event's '%s' is not a whole number." % [field])
	if not found.is_empty():
		return found
	if not is_finite(float(written["t"])) or float(written["t"]) < 0.0:
		found.append("The event is of something done before the duel began.")
	if event_from(written).is_empty():
		found.append("The event is not of anything that can be done in a duel.")
		return found
	match int(written["kind"]):
		Kind.PREPARE:
			if written.get("spell") is not String or not SpellLibrary.has_spell(StringName(written["spell"])):
				found.append("There is no spell with the id '%s'." % [written.get("spell", "")])
		Kind.STRIKE:
			for field in ["rune", "x", "y", "usec"]:
				if not _is_number(written.get(field)) or not is_finite(float(written[field])):
					found.append("The event's '%s' is not a number." % [field])
				elif field in ["rune", "usec"] and not _is_whole(written[field]):
					found.append("The event's '%s' is not a whole number." % [field])
			if _is_number(written.get("usec")) and float(written["usec"]) < 0.0:
				found.append("The stroke was made before its caster's clock began.")
	return found


func write(path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(to_dict()))
	file.close()
	return OK


## Reads the recording at `path`. Returns null if there is none, or if
## what is there cannot be read.
static func read(path: String) -> DuelRecording:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or json.data is not Dictionary:
		return null
	return from_dict(json.data)


## Writes the recording into `directory` under a name made of when it was
## fought and against whom, and throws away the oldest recordings there
## if there are now too many. Returns where it was written, or "".
func keep_in(directory: String) -> String:
	var against := name_of(OPPONENT).to_snake_case().validate_filename()
	var path := directory.path_join("%s_%s.json" % [recorded_at.replace(":", "-"), against])
	if write(path) != OK:
		push_warning("The duel could not be recorded at %s." % [path])
		return ""
	var kept := paths_in(directory)
	for old in kept.slice(KEEP):
		DirAccess.remove_absolute(old)
	return path


## Where the recordings in `directory` are, the newest first.
static func paths_in(directory: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(directory)
	if dir == null:
		return found
	for file in dir.get_files():
		if file.ends_with(".json"):
			found.append(directory.path_join(file))
	# They are named by when they were fought, so this is by age.
	found.sort()
	found.reverse()
	return found


## The recordings in `directory` that can be read, the newest first.
static func all_in(directory: String) -> Array[DuelRecording]:
	var found: Array[DuelRecording] = []
	for path in paths_in(directory):
		var recording := read(path)
		if recording != null:
			found.append(recording)
	return found


static func _is_number(value: Variant) -> bool:
	return value is int or value is float


# JSON has one kind of number, so a whole number may arrive as 2.0.
static func _is_whole(value: Variant) -> bool:
	return _is_number(value) and is_finite(float(value)) and float(value) == floorf(float(value))


static func _known(ids: Variant) -> Array[StringName]:
	var known: Array[StringName] = []
	if ids is Array:
		for id: Variant in ids:
			if SpellLibrary.has_spell(StringName(str(id))):
				known.append(StringName(str(id)))
	return known
