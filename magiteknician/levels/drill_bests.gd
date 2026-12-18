class_name DrillBests
extends RefCounted
## The best drill of each spell in the practice range, kept from one run of
## the game to the next, so that a player can tell whether they are
## getting better at a spell.
##
## Only a drill that ran all its casts sets a best: one that was stopped,
## or ended by choosing another spell, does not. Of two drills the better
## has the higher score, then the longer best streak, then more of its
## strokes on the beat.
##
## Two drills are set against each other only when their scores mean the
## same thing, so a best is kept:
## - for each difficulty, since Easy judges the same strokes more gently
##   than Hard does (see CastTuning.Difficulty);
## - with the spell's fingerprint (see Spell.fingerprint()), since a spell
##   whose rhythm, cost or effects have changed is another spell to drill;
## - with how many casts the drill was.
## A best kept of the spell before it changed, or of a drill of another
## length, is not set against a drill. It is told of, and the next drill
## that runs all its casts takes its place.
##
## The file is JSON, as the options and the save are, and spells and
## difficulties are written by name. It is written whole or not at all,
## and one that cannot be read is put aside rather than written over. See
## KeptFile.

const VERSION := 1
## What the summary of a drill that was not run to its last cast says.
const STOPPED_TEXT := "Stopped before its last cast, so it sets no best."
## What the range says under a spell that has no best drill yet.
const NONE_YET_TEXT := "Drill it to its last cast to set one"
## The most a score or a streak is read as, from a file mended by hand.
const LARGEST := 1_000_000_000.0

## The best drills, by spell id and then by the name of the difficulty
## (CastTuning.DIFFICULTY_NAMES). Each is a dictionary with "score",
## "best_streak", "rounds", "fingerprint" and, if any stroke of the drill
## was judged, "on_the_beat": the share of them that were on the beat.
var bests: Dictionary = {}


## What `difficulty` is written down as.
static func difficulty_key(difficulty: CastTuning.Difficulty) -> String:
	return CastTuning.DIFFICULTY_NAMES.get(difficulty, CastTuning.DIFFICULTY_NAMES[CastTuning.Difficulty.NORMAL])


## The best drill of `spell` at `difficulty` as it is kept, whether or not
## it can be set against a drill of the spell as it is now, or an empty
## dictionary if there is none.
func kept_best(spell: Spell, difficulty: CastTuning.Difficulty) -> Dictionary:
	if spell == null:
		return {}
	var by_difficulty: Dictionary = bests.get(String(spell.id), {})
	return by_difficulty.get(difficulty_key(difficulty), {})


## The best that a drill of `rounds` casts of `spell` at `difficulty` is set
## against, or an empty dictionary if there is none that can be.
func best_of(spell: Spell, difficulty: CastTuning.Difficulty, rounds: int = PracticeDrill.ROUNDS) -> Dictionary:
	var kept := kept_best(spell, difficulty)
	if kept.is_empty() or not is_comparable(kept, spell, rounds):
		return {}
	return kept


## Whether `best` was a drill of `rounds` casts of `spell` as it is now.
static func is_comparable(best: Dictionary, spell: Spell, rounds: int) -> bool:
	return spell != null \
		and str(best.get("fingerprint", "")) == spell.fingerprint() \
		and int(best.get("rounds", 0)) == rounds


## What `drill` came to, as a best is kept.
static func entry_of(drill: PracticeDrill) -> Dictionary:
	var entry := {
		"score": drill.score,
		"best_streak": drill.best_streak,
		"rounds": drill.rounds,
		"fingerprint": drill.spell.fingerprint(),
	}
	if not is_nan(drill.accuracy()):
		entry["on_the_beat"] = drill.accuracy()
	return entry


## Whether the drill kept as `entry` is better than the one kept as `than`:
## on score, then on its best streak, then on how much was on the beat.
## Any drill is better than none.
static func is_better(entry: Dictionary, than: Dictionary) -> bool:
	if than.is_empty():
		return true
	for key: String in ["score", "best_streak", "on_the_beat"]:
		var mine := float(entry.get(key, -1.0))
		var theirs := float(than.get(key, -1.0))
		if is_equal_approx(mine, theirs):
			continue
		return mine > theirs
	return false


## Takes `drill`, which has ended, and keeps it as the best of its spell at
## its difficulty if it ran all its casts and is better than the best
## there is. Returns what came of it, which verdict() puts into words:
## "counted", whether it could set a best; "is_new", whether it did;
## "previous", the best it was set against, or an empty dictionary; and
## "outgrown", a best that was kept but could not be set against it, or an
## empty dictionary.
func record(drill: PracticeDrill) -> Dictionary:
	var outcome := {"counted": false, "is_new": false, "previous": {}, "outgrown": {}}
	if drill == null or drill.spell == null:
		return outcome
	var previous := best_of(drill.spell, drill.difficulty, drill.rounds)
	outcome["previous"] = previous
	if previous.is_empty():
		outcome["outgrown"] = kept_best(drill.spell, drill.difficulty)
	var key := String(drill.spell.id)
	if not drill.is_over() or key.is_empty():
		return outcome
	outcome["counted"] = true
	var entry := entry_of(drill)
	if is_better(entry, previous):
		var by_difficulty: Dictionary = bests.get(key, {})
		by_difficulty[difficulty_key(drill.difficulty)] = entry
		bests[key] = by_difficulty
		outcome["is_new"] = true
	return outcome


## The figures of `best`: "Score 870 · Streak 7 · On the beat 82%".
static func figures(best: Dictionary) -> String:
	return "Score %d · Streak %d · On the beat %s" % [
		_score(best),
		int(best.get("best_streak", 0)),
		PracticeDrill.percent_text(float(best.get("on_the_beat", NAN))),
	]


## Why `best`, kept of a drill of `spell`, is not set against a drill of it
## now: the spell has changed since, or the drill was of another length.
static func old_best_text(best: Dictionary, spell: Spell) -> String:
	if spell != null and str(best.get("fingerprint", "")) != spell.fingerprint():
		return "Its best of %d was from before it changed" % [_score(best)]
	return "Its best of %d was a drill of %d casts" % [_score(best), int(best.get("rounds", 0))]


## What the range says of the best drill of `spell` at `difficulty`, on two
## lines, while no drill is under way. Nothing, when there is no spell.
func line_for(spell: Spell, difficulty: CastTuning.Difficulty, rounds: int = PracticeDrill.ROUNDS) -> String:
	if spell == null:
		return ""
	var best := best_of(spell, difficulty, rounds)
	if not best.is_empty():
		return "Best drill of %s\n%s" % [spell.display_name, figures(best)]
	var kept := kept_best(spell, difficulty)
	if not kept.is_empty():
		return "No best drill of %s as it is now\n%s" % [spell.display_name, old_best_text(kept, spell)]
	return "No best drill of %s yet\n%s" % [spell.display_name, NONE_YET_TEXT]


## What the summary of `drill` says of its best, from `outcome`, which is
## what record() made of it.
static func verdict(drill: PracticeDrill, outcome: Dictionary) -> String:
	var previous: Dictionary = outcome.get("previous", {})
	var outgrown: Dictionary = outcome.get("outgrown", {})
	var spell_name := drill.spell.display_name if drill.spell != null else "this spell"
	if not outcome.get("counted", false):
		if not previous.is_empty():
			return "%s The best is %d." % [STOPPED_TEXT, _score(previous)]
		if not outgrown.is_empty():
			return "%s There is none of %s as it is now." % [STOPPED_TEXT, spell_name]
		return "%s There is none yet." % [STOPPED_TEXT]
	if outcome.get("is_new", false):
		if not previous.is_empty():
			return "A new best! The last was %d, with a best streak of %d." % [_score(previous), int(previous.get("best_streak", 0))]
		if not outgrown.is_empty():
			return "A first best of %s as it is now. %s." % [spell_name, old_best_text(outgrown, drill.spell)]
		return "A first best of %s%s." % [spell_name, _at(drill.difficulty)]
	var short := _score(previous) - drill.score
	if short > 0:
		return "No new best: the best is %d, %d more than this." % [_score(previous), short]
	return "No new best: this matched the best's score of %d, and did no better on streak or on the beat." % [_score(previous)]


static func _score(best: Dictionary) -> int:
	return int(best.get("score", 0))


# " at Hard", or nothing at Normal, which is the game as it was tuned.
static func _at(difficulty: CastTuning.Difficulty) -> String:
	if difficulty == CastTuning.Difficulty.NORMAL:
		return ""
	return " at %s" % [CastTuning.difficulty_name(difficulty)]


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"spells": bests.duplicate(true),
	}


## The bests written as `data`. What cannot be understood is left out.
static func from_dict(data: Dictionary) -> DrillBests:
	var found := DrillBests.new()
	var spells: Variant = data.get("spells")
	if spells is not Dictionary:
		return found
	for id: Variant in spells:
		var by_difficulty: Variant = spells[id]
		if by_difficulty is not Dictionary or str(id).is_empty():
			continue
		var tidied := {}
		for difficulty: String in CastTuning.DIFFICULTY_NAMES.values():
			var entry := _entry_from(by_difficulty.get(difficulty))
			if not entry.is_empty():
				tidied[difficulty] = entry
		if not tidied.is_empty():
			found.bests[str(id)] = tidied
	return found


# `written` as a best, or an empty dictionary if it is not one. A best with
# no fingerprint, or with something other than a number where one belongs,
# as a file mended by hand can have, could not be set against any drill.
static func _entry_from(written: Variant) -> Dictionary:
	if written is not Dictionary:
		return {}
	var score: Variant = _number(written.get("score"))
	var streak: Variant = _number(written.get("best_streak"))
	var rounds: Variant = _number(written.get("rounds"))
	var fingerprint: Variant = written.get("fingerprint")
	if score == null or streak == null or rounds == null or fingerprint is not String or (fingerprint as String).is_empty():
		return {}
	var entry := {
		"score": int(clampf(score, 0.0, LARGEST)),
		"best_streak": int(clampf(streak, 0.0, LARGEST)),
		"rounds": int(clampf(rounds, 1.0, LARGEST)),
		"fingerprint": fingerprint,
	}
	var on_the_beat: Variant = _number(written.get("on_the_beat"))
	if on_the_beat != null:
		entry["on_the_beat"] = clampf(on_the_beat, 0.0, 1.0)
	return entry


# `value` as a number, or null if it is not one that can be read: not a
# number at all, or one too large to be one, as 1e999 is read.
static func _number(value: Variant) -> Variant:
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return null


## Writes the bests to `path`, whole or not at all: if they cannot all be
## written, what was there is left as it was. See KeptFile.
func write(path: String) -> Error:
	return KeptFile.write(path, JSON.stringify(to_dict(), "\t"))


## Reads the bests at `path`. Where there is no file there are none. One
## that cannot be read gives none too, and is put aside, so that the next
## best does not write over it.
static func read(path: String) -> DrillBests:
	KeptFile.recover(path)
	if not FileAccess.file_exists(path):
		return DrillBests.new()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or json.data is not Dictionary:
		var aside := KeptFile.set_aside(path)
		if aside.is_empty():
			push_warning("The best drills at %s could not be read and will be ignored." % [path])
		else:
			push_warning("The best drills at %s could not be read and will be ignored. They have been put aside as %s." % [path, aside])
		return DrillBests.new()
	return from_dict(json.data)
