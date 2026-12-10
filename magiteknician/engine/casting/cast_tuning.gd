class_name CastTuning
extends Resource
## The numbers that decide how strictly a cast is judged.
##
## They live in a Resource, rather than as constants in the scorer, so that
## the whole set can be swapped: a chilled caster is judged by a stricter
## copy, and the player by the copy for the difficulty chosen in the
## options (at_difficulty()).

## How forgiving the timing of a cast is. The player chooses one in the
## options (Settings.difficulty). An NPC, and either side of a duel between
## two players, is judged at NORMAL.
enum Difficulty {
	## Every timing window is wider.
	EASY,
	## The windows the game was tuned with.
	NORMAL,
	## Every timing window is narrower.
	HARD,
}

## What each difficulty is written down as, in the options and in a
## recording. A difficulty goes by its name, so the files outlive a change
## to the order of the difficulties.
const DIFFICULTY_NAMES: Dictionary[Difficulty, String] = {
	Difficulty.EASY: "easy",
	Difficulty.NORMAL: "normal",
	Difficulty.HARD: "hard",
}
## How wide every timing window is at each difficulty, as a share of how
## wide it is at NORMAL. See at_difficulty().
const DIFFICULTY_TIMING: Dictionary[Difficulty, float] = {
	Difficulty.EASY: 1.5,
	Difficulty.NORMAL: 1.0,
	Difficulty.HARD: 0.7,
}

@export_group("Rhythm")
## How far off the beat, in ticks, a stroke can land before its score has
## fallen to about 60%. This is the σ of the gaussian a stroke is scored on:
## full marks on the beat, falling away smoothly either side.
@export_range(0.01, 1.0, 0.005) var rhythm_tolerance: float = 0.1
## Largest deviation, in ticks, that still earns each judgement. Anything
## beyond the last window is a miss. Must be in increasing order.
@export var perfect_window: float = 0.04
@export var great_window: float = 0.08
@export var good_window: float = 0.15
@export var poor_window: float = 0.25

@export_group("Aim")
## How much of a cast's quality sloppy aim can take away. At 0.25, a cast
## whose every stroke scored nothing for aim keeps 75% of what its rhythm
## earned.
@export_range(0.0, 1.0, 0.01) var aim_weight: float = 0.25
## Score for a stroke that only just catches the edge of its rune. A stroke
## dead centre scores 1.
@export_range(0.0, 1.0, 0.01) var aim_edge_score: float = 0.5

@export_group("Penalties")
## Quality lost for each stroke that landed on nothing, or on the wrong
## rune. Without this, mashing every rune key would cast any spell.
@export_range(0.0, 1.0, 0.01) var stray_penalty: float = 0.06

@export_group("Outcome")
## A cast whose quality is below this fizzles and has no effect.
@export_range(0.0, 1.0, 0.01) var fizzle_below: float = 0.3
## Potency of a cast that only just avoids fizzling.
@export_range(0.0, 2.0, 0.01) var potency_at_worst: float = 0.35
## Potency of a flawless cast.
@export_range(0.0, 2.0, 0.01) var potency_at_best: float = 1.0
## Lowest quality that earns each grade. Must be in decreasing order.
@export var grade_s: float = 0.95
@export var grade_a: float = 0.85
@export var grade_b: float = 0.7
@export var grade_c: float = 0.5

@export_group("Cadence")
## How far off the beat of the last cast, in ticks, the next can begin and
## still follow it. It is as wide as the window for a good stroke. Wider,
## and a cast that was begun with no thought for the beat follows by luck
## too often: the window is this share of a tick either side, so at 0.15
## three casts in ten fall in it.
@export_range(0.01, 0.5, 0.005) var cadence_entry_window: float = 0.15
## How much faster or slower than the last cast the next can be and still
## follow it, as a share of its tempo.
@export_range(0.0, 0.5, 0.01) var cadence_tempo_window: float = 0.1
## The most beats that can go by between the last stroke of one cast and
## the first of the next. It is the time there is to choose a spell.
@export_range(1, 32, 1) var cadence_max_rest: int = 8
## How much stronger a cast is for each cast in a row that has followed
## the one before it, as a share.
@export_range(0.0, 0.5, 0.01) var cadence_bonus_per_link: float = 0.05
## Casts in a row beyond this many earn nothing more.
@export_range(0, 16, 1) var cadence_max_links: int = 4


## A copy of this tuning that asks for `precision` times the accuracy in
## timing: at 0.7, every tolerance and window is 70% of what it was.
## So is the window for beginning a cast on the beat of the last.
## Aim, penalties and grades are left alone. Above 1 it asks for less:
## at 1.5 every window is half as wide again.
func stricter(precision: float) -> CastTuning:
	var copy: CastTuning = duplicate()
	copy.rhythm_tolerance = rhythm_tolerance * precision
	copy.perfect_window = perfect_window * precision
	copy.great_window = great_window * precision
	copy.good_window = good_window * precision
	copy.poor_window = poor_window * precision
	copy.cadence_entry_window = cadence_entry_window * precision
	return copy


## This tuning at `difficulty`: every timing window as wide as
## DIFFICULTY_TIMING says, as stricter() makes them. At NORMAL, and at a
## difficulty there is none of, it is this tuning itself and not a copy.
func at_difficulty(difficulty: Difficulty) -> CastTuning:
	var share: float = DIFFICULTY_TIMING.get(difficulty, 1.0)
	if is_equal_approx(share, 1.0):
		return self
	return stricter(share)


## What `difficulty` is called where the player reads it: "Easy",
## "Normal" or "Hard".
static func difficulty_name(difficulty: Difficulty) -> String:
	var written: String = DIFFICULTY_NAMES.get(difficulty, DIFFICULTY_NAMES[Difficulty.NORMAL])
	return written.capitalize()


## The difficulty written down as `written`, or NORMAL if that is not the
## name of one: a file from before there was a choice, or one mended badly.
static func difficulty_named(written: Variant) -> Difficulty:
	var found: Variant = DIFFICULTY_NAMES.find_key(written) if written is String else null
	return Difficulty.NORMAL if found == null else found


## Score between 0 and 1 for a stroke `deviation` ticks off the beat.
func rhythm_score(deviation: float) -> float:
	var scaled := deviation / rhythm_tolerance
	return exp(-0.5 * scaled * scaled)


## Score between 0 and 1 for a stroke that landed `aim_error` of the way
## from the rune's centre (0) to its edge (1).
func aim_score(aim_error: float) -> float:
	var clamped := clampf(aim_error, 0.0, 1.0)
	return lerpf(1.0, aim_edge_score, clamped * clamped)


func judge(deviation: float) -> CastResult.Judgement:
	var distance := absf(deviation)
	if distance <= perfect_window:
		return CastResult.Judgement.PERFECT
	if distance <= great_window:
		return CastResult.Judgement.GREAT
	if distance <= good_window:
		return CastResult.Judgement.GOOD
	if distance <= poor_window:
		return CastResult.Judgement.POOR
	return CastResult.Judgement.MISS


func grade(quality: float) -> CastResult.Grade:
	if quality < fizzle_below:
		return CastResult.Grade.FIZZLE
	if quality >= grade_s:
		return CastResult.Grade.S
	if quality >= grade_a:
		return CastResult.Grade.A
	if quality >= grade_b:
		return CastResult.Grade.B
	if quality >= grade_c:
		return CastResult.Grade.C
	return CastResult.Grade.D


## How strongly a cast of this quality takes effect. Zero when it fizzles.
func potency(quality: float) -> float:
	if quality < fizzle_below:
		return 0.0
	var span := 1.0 - fizzle_below
	var progress := 1.0 if span <= 0.0 else (quality - fizzle_below) / span
	return lerpf(potency_at_worst, potency_at_best, clampf(progress, 0.0, 1.0))
