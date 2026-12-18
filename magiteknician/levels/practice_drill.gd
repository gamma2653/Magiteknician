class_name PracticeDrill
extends RefCounted
## A run of casts of one spell in the practice range, kept score of, so
## that a spell's rhythm can be learned before it is wanted in a duel.
##
## Each cast is worth its potency in points: a flawless cast 100, a cast
## in cadence more, and a fizzle or a cast given up nothing. A streak is
## casts in a row graded STREAK_GRADE or better. On the beat is the share
## of the strokes judged that were Perfect or Great; a cast too short to
## have its rhythm judged counts none.
##
## It is a plain object, as the rules are. It is told how each cast went
## and keeps count; the range shows it.

## How many casts a drill is, unless it is asked for another number.
const ROUNDS := 10
## The worst grade that keeps a streak going.
const STREAK_GRADE := CastResult.Grade.B
## The judgements of a stroke that count as on the beat.
const ON_THE_BEAT := [CastResult.Judgement.PERFECT, CastResult.Judgement.GREAT]
## What the summary of a drill in which nothing was cast says.
const NOTHING_CAST := "Nothing was cast, so there is nothing to score."
## What is said of the best to beat when the best kept of the spell is from
## before it changed, or of a drill of another length.
const OUTGROWN_TEXT := "No best as it is now"

## The spell being drilled.
var spell: Spell
## How many casts the drill is.
var rounds: int
## How forgiving the timing of its casts is judged. A best is kept for each
## difficulty: see DrillBests.
var difficulty: CastTuning.Difficulty = CastTuning.Difficulty.NORMAL
## The best drill of the spell this one is set against, as DrillBests keeps
## it, or an empty dictionary if there is none.
var best: Dictionary = {}
## The best kept of the spell that this drill is not set against, because
## it is from before the spell changed or of a drill of another length, or
## an empty dictionary.
var outgrown: Dictionary = {}
var score: int = 0
## Casts in a row, up to the last, graded STREAK_GRADE or better.
var streak: int = 0
var best_streak: int = 0
## Casts that were finished, fizzles among them.
var finished: int = 0
## Casts that were given up part-way through.
var given_up: int = 0
## Strokes whose timing was judged, and how many of them were on the beat.
var strokes_judged: int = 0
var strokes_on_the_beat: int = 0
## How many finished casts earned each grade.
var grade_counts: Dictionary[CastResult.Grade, int] = {}

var _quality_total: float = 0.0


func _init(drilled: Spell, how_many: int = ROUNDS) -> void:
	spell = drilled
	rounds = maxi(how_many, 1)


## What a cast that went as `result` is worth.
static func points_of(result: CastResult) -> int:
	if result == null or result.fizzled:
		return 0
	return roundi(result.potency * 100.0)


## Whether a cast that went as `result` keeps a streak going.
static func keeps_streak(result: CastResult) -> bool:
	return result != null and not result.fizzled and result.grade <= STREAK_GRADE


## Casts so far, finished or given up.
func casts_done() -> int:
	return finished + given_up


func is_over() -> bool:
	return casts_done() >= rounds


## Counts a cast that was finished and judged `result`. Returns the points
## it earned. Once the drill is over, a cast counts for nothing.
func take(result: CastResult) -> int:
	if result == null or is_over():
		return 0
	finished += 1
	var points := points_of(result)
	score += points
	_quality_total += result.quality
	grade_counts[result.grade] = int(grade_counts.get(result.grade, 0)) + 1
	if keeps_streak(result):
		streak += 1
		best_streak = maxi(best_streak, streak)
	else:
		streak = 0
	if result.rhythm_was_measured:
		for judgement in result.judgements:
			strokes_judged += 1
			if judgement in ON_THE_BEAT:
				strokes_on_the_beat += 1
	return points


## Counts a cast that was given up. It earns nothing and ends the streak.
func give_up() -> void:
	if is_over():
		return
	given_up += 1
	streak = 0


## The share of the strokes judged that were on the beat, or NAN while
## none has been judged.
func accuracy() -> float:
	if strokes_judged == 0:
		return NAN
	return float(strokes_on_the_beat) / strokes_judged


## The mean quality of the casts that were finished, or NAN while none was.
func mean_quality() -> float:
	if finished == 0:
		return NAN
	return _quality_total / finished


## A share as a percentage, or a dash where there is none.
static func percent_text(share: float) -> String:
	if is_nan(share):
		return "–"
	return "%d%%" % [roundi(share * 100.0)]


## What is said of the best drill to beat: its score, or that there is
## none, yet or of the spell as it is now.
func best_text() -> String:
	if not best.is_empty():
		return "Best %d" % [int(best.get("score", 0))]
	if not outgrown.is_empty():
		return OUTGROWN_TEXT
	return "No best yet"


## What the range says while the drill goes on, on two lines.
func status_text() -> String:
	return "Drill: %s, cast %d of %d · %s\nScore %d · Streak %d, best %d · On the beat %s" % [
		_spell_name(),
		mini(casts_done() + 1, rounds),
		rounds,
		best_text(),
		score,
		streak,
		best_streak,
		percent_text(accuracy()),
	]


## The heading of the summary: whether the drill was done or stopped.
func summary_title() -> String:
	if is_over():
		return "Drill of %s: done" % [_spell_name()]
	return "Drill of %s: stopped after %d of %d" % [_spell_name(), casts_done(), rounds]


## How many casts earned each grade, best first, and how many were given up.
func grades_text() -> String:
	var parts: PackedStringArray = []
	for grade in CastResult.Grade.values():
		var count := int(grade_counts.get(grade, 0))
		if count > 0:
			parts.append("%s %d" % [CastResult.GRADE_NAMES[grade], count])
	if given_up > 0:
		parts.append("Given up %d" % [given_up])
	return " · ".join(parts)


## What the drill came to, a line for each thing.
func summary_text() -> String:
	if casts_done() == 0:
		return NOTHING_CAST
	var lines: PackedStringArray = []
	lines.append("Score %d, %d a cast." % [score, roundi(float(score) / casts_done())])
	lines.append(grades_text())
	lines.append("Best streak %d, at %s or better." % [best_streak, CastResult.GRADE_NAMES[STREAK_GRADE]])
	if finished == 0:
		lines.append("Every cast was given up.")
		return "\n".join(lines)
	if strokes_judged > 0:
		lines.append("On the beat: %s of %d strokes were Perfect or Great." % [percent_text(accuracy()), strokes_judged])
	else:
		lines.append("Too few strokes to judge the rhythm.")
	lines.append("Mean quality %s." % [percent_text(mean_quality())])
	return "\n".join(lines)


func _spell_name() -> String:
	return spell.display_name if spell != null else "a spell"
