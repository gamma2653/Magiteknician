extends TestCase
## The practice range's drill: one spell cast over and over, kept score of.

const RANGE := preload("res://magiteknician/levels/practice_range.tscn")
const RangeScript := preload("res://magiteknician/levels/practice_range.gd")
const BEAT := 250_000
const START := 2_000_000
## Far enough apart that no cast follows the one before it in cadence.
const APART := 10_000_000

const S := CastResult.Grade.S
const A := CastResult.Grade.A
const B := CastResult.Grade.B
const C := CastResult.Grade.C
const FIZZLE := CastResult.Grade.FIZZLE
const PERFECT := CastResult.Judgement.PERFECT
const GREAT := CastResult.Judgement.GREAT
const GOOD := CastResult.Judgement.GOOD
const POOR := CastResult.Judgement.POOR
const MISS := CastResult.Judgement.MISS
## A quality that earns each grade.
const QUALITY_OF := {
	CastResult.Grade.S: 1.0,
	CastResult.Grade.A: 0.9,
	CastResult.Grade.B: 0.75,
	CastResult.Grade.C: 0.6,
	CastResult.Grade.D: 0.4,
	CastResult.Grade.FIZZLE: 0.1,
}

var practice: Node


func before_each() -> void:
	forget_settings()


func after_each() -> void:
	forget_settings()


func _open(spellbook: Spellbook = null) -> Node:
	var opened := RANGE.instantiate()
	if spellbook != null:
		opened.spellbook = spellbook
	practice = add_managed(opened)
	return practice


func _fire_bolt() -> Spell:
	return SpellLibrary.find(&"fire_bolt")


## A verdict of `grade`, with `judgements` for its strokes.
func _result(grade: CastResult.Grade, judgements: Array = [], measured: bool = true) -> CastResult:
	var tuning := CastScorer.default_tuning()
	var result := CastResult.new()
	result.quality = QUALITY_OF[grade]
	result.grade = grade
	result.potency = tuning.potency(result.quality)
	result.judgements.assign(judgements)
	result.rhythm_was_measured = measured
	return result


## Casts the spell on the circle as the keyboard would, every stroke on the
## beat, with `strays` strokes astray after the first.
func _cast(from_usec: int, strays: int = 0) -> CastResult:
	var circle: SpellCircle = practice.circle
	var spell := circle.spell
	for i in spell.strokes.size():
		var stroke := spell.strokes[i]
		circle.strike(stroke.rune, stroke.position, from_usec + stroke.tick * BEAT)
		if i == 0:
			for stray in strays:
				circle.strike(stroke.rune, Vector2(9999, 9999), from_usec)
	return circle.last_result


## Strikes the first `count` runes of the spell on the circle, and no more.
func _begin(from_usec: int, count: int) -> void:
	var circle: SpellCircle = practice.circle
	for i in count:
		var stroke := circle.spell.strokes[i]
		circle.strike(stroke.rune, stroke.position, from_usec + stroke.tick * BEAT)


# The score

func test_a_flawless_cast_is_worth_a_hundred_and_a_fizzle_nothing() -> void:
	assert_eq(PracticeDrill.points_of(_result(S)), 100)
	assert_eq(PracticeDrill.points_of(_result(FIZZLE)), 0)
	assert_eq(PracticeDrill.points_of(null), 0)
	var a := _result(A)
	assert_eq(PracticeDrill.points_of(a), roundi(a.potency * 100.0))
	assert_lt(PracticeDrill.points_of(a), 100)


func test_a_cast_in_cadence_is_worth_more() -> void:
	var in_cadence := _result(S)
	in_cadence.cadence_links = 1
	in_cadence.cadence_bonus = 0.05
	in_cadence.potency *= 1.05
	assert_eq(PracticeDrill.points_of(in_cadence), 105)


func test_the_score_adds_up_the_casts() -> void:
	var drill := PracticeDrill.new(_fire_bolt())
	var expected := 0
	for grade in [S, A, FIZZLE, C]:
		var result := _result(grade)
		expected += PracticeDrill.points_of(result)
		assert_eq(drill.take(result), PracticeDrill.points_of(result))
	assert_eq(drill.score, expected)
	assert_eq(drill.finished, 4)
	assert_eq(drill.casts_done(), 4)
	assert_eq(drill.grade_counts.get(FIZZLE, 0), 1)
	assert_eq(drill.grade_counts.get(S, 0), 1)


func test_a_streak_runs_while_casts_are_b_or_better() -> void:
	var drill := PracticeDrill.new(_fire_bolt())
	for grade in [S, A, B]:
		drill.take(_result(grade))
	assert_eq(drill.streak, 3)
	assert_eq(drill.best_streak, 3)
	drill.take(_result(C))
	assert_eq(drill.streak, 0, "a C ends it")
	assert_eq(drill.best_streak, 3, "and the best is kept")
	drill.take(_result(S))
	assert_eq(drill.streak, 1)
	assert_eq(drill.best_streak, 3)


func test_a_fizzle_and_a_cast_given_up_end_the_streak() -> void:
	var drill := PracticeDrill.new(_fire_bolt())
	drill.take(_result(S))
	drill.take(_result(FIZZLE))
	assert_eq(drill.streak, 0)
	drill.take(_result(S))
	drill.give_up()
	assert_eq(drill.streak, 0)
	assert_eq(drill.best_streak, 1)
	assert_eq(drill.given_up, 1)
	assert_eq(drill.casts_done(), 4, "a cast given up is one of the drill's")
	assert_eq(drill.score, 200, "and is worth nothing")


func test_on_the_beat_counts_perfect_and_great_strokes() -> void:
	var drill := PracticeDrill.new(_fire_bolt())
	assert_true(is_nan(drill.accuracy()), "nothing judged yet")
	drill.take(_result(S, [PERFECT, PERFECT, GREAT, GOOD]))
	drill.take(_result(B, [PERFECT, MISS, POOR, GREAT]))
	assert_eq(drill.strokes_judged, 8)
	assert_eq(drill.strokes_on_the_beat, 5)
	assert_almost_eq(drill.accuracy(), 0.625)


func test_a_rhythm_that_was_not_judged_is_not_counted() -> void:
	var drill := PracticeDrill.new(_fire_bolt())
	drill.take(_result(S, [PERFECT, PERFECT], false))
	assert_eq(drill.strokes_judged, 0)
	assert_true(is_nan(drill.accuracy()))
	assert_true("Too few strokes to judge the rhythm." in drill.summary_text())
	assert_true(drill.status_text().ends_with("On the beat –"))


func test_a_drill_is_over_after_its_casts_and_takes_no_more() -> void:
	var drill := PracticeDrill.new(_fire_bolt(), 2)
	drill.take(_result(S))
	assert_false(drill.is_over())
	drill.give_up()
	assert_true(drill.is_over())
	assert_eq(drill.take(_result(S)), 0)
	drill.give_up()
	assert_eq(drill.score, 100)
	assert_eq(drill.finished, 1)
	assert_eq(drill.given_up, 1)


func test_a_drill_is_at_least_one_cast() -> void:
	assert_eq(PracticeDrill.new(_fire_bolt(), 0).rounds, 1)
	assert_eq(PracticeDrill.new(_fire_bolt(), -3).rounds, 1)
	assert_eq(PracticeDrill.new(_fire_bolt()).rounds, PracticeDrill.ROUNDS)


func test_a_drill_with_nothing_cast_says_so() -> void:
	var drill := PracticeDrill.new(_fire_bolt())
	assert_eq(drill.summary_text(), PracticeDrill.NOTHING_CAST)
	assert_true(is_nan(drill.mean_quality()))
	assert_eq(drill.status_text(), "Drill: Fire Bolt, cast 1 of 10\nScore 0 · Streak 0, best 0 · On the beat –")
	assert_eq(drill.summary_title(), "Drill of Fire Bolt: stopped after 0 of 10")


func test_the_summary_says_what_the_drill_came_to() -> void:
	var drill := PracticeDrill.new(_fire_bolt(), 4)
	drill.take(_result(S, [PERFECT, PERFECT, PERFECT, PERFECT, PERFECT]))
	drill.take(_result(S, [PERFECT, PERFECT, PERFECT, PERFECT, GREAT]))
	drill.take(_result(FIZZLE, [MISS, MISS, MISS, MISS, MISS]))
	drill.give_up()
	var summary := drill.summary_text()
	assert_true("Score 200, 50 a cast." in summary, summary)
	assert_true("S 2 · Fizzle 1 · Given up 1" in summary, summary)
	assert_true("Best streak 2, at B or better." in summary, summary)
	# 5 + 5 + 0 of the 15 strokes were Perfect or Great: Great is on the beat too.
	assert_true("On the beat: 67% of 15 strokes were Perfect or Great." in summary, summary)
	assert_true("Mean quality 70%." in summary, summary)
	assert_eq(drill.summary_title(), "Drill of Fire Bolt: done")


func test_a_drill_of_casts_all_given_up_says_so() -> void:
	var drill := PracticeDrill.new(_fire_bolt(), 2)
	drill.give_up()
	drill.give_up()
	var summary := drill.summary_text()
	assert_true("Every cast was given up." in summary, summary)
	assert_false("Mean quality" in summary, summary)
	assert_true("Given up 2" in summary, summary)


# The drill in the range

func test_the_range_opens_with_no_drill() -> void:
	_open()
	assert_null(practice.drill)
	assert_eq(practice.drill_button.text, RangeScript.DRILL_TEXT)
	assert_false(practice.drill_button.disabled)
	assert_eq(practice.drill_status.text, "")
	assert_false(practice.drill_summary.visible)
	assert_true(practice.circle.accepts_input)


func test_drill_begins_a_drill_of_the_spell_on_the_circle() -> void:
	_open()
	var fire_bolt := _fire_bolt()
	practice.spell_bar.choose_spell(fire_bolt)
	practice.drill_button.pressed.emit()
	var drill: PracticeDrill = practice.drill
	assert_not_null(drill)
	if drill == null:
		return
	assert_eq(drill.spell, fire_bolt)
	assert_eq(drill.rounds, PracticeDrill.ROUNDS)
	assert_eq(practice.drill_button.text, RangeScript.STOP_TEXT)
	assert_eq(practice.drill_status.text, drill.status_text())
	assert_true(practice.drill_status.text.begins_with("Drill: Fire Bolt, cast 1 of 10"))
	assert_true(practice.circle.is_demonstrating(), "and its rhythm is played once")
	assert_false(practice.drill_summary.visible)


func test_each_cast_of_a_drill_is_counted_and_still_lands() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	practice.start_drill()
	var first := _cast(START)
	var second := _cast(START + APART)
	var drill: PracticeDrill = practice.drill
	assert_not_null(drill)
	if drill == null:
		return
	assert_eq(first.grade, S)
	assert_eq(drill.casts_done(), 2)
	assert_eq(drill.score, PracticeDrill.points_of(first) + PracticeDrill.points_of(second))
	assert_eq(drill.streak, 2)
	assert_eq(drill.strokes_judged, first.stroke_count + second.stroke_count)
	assert_true("cast 3 of 10" in practice.drill_status.text)
	assert_eq(practice.spell_show.count_of(SpellMark.Kind.STREAK), 2, "both landed on the sphere")
	assert_eq(practice.result_panel.grade.text, "S", "and the last is on the panel")


func test_a_drill_begins_with_no_beat_to_follow() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	_cast(START)
	assert_true(practice.circle.cadence.is_alive(), "a free cast leaves a beat to follow")
	practice.start_drill()
	assert_false(practice.circle.cadence.is_alive(), "and the drill's first cast does not follow it")


func test_a_fizzle_in_a_drill_scores_nothing_and_ends_the_streak() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	practice.start_drill()
	_cast(START)
	var fizzle := _cast(START + APART, 20)
	assert_true(fizzle.fizzled)
	var drill: PracticeDrill = practice.drill
	assert_eq(drill.score, 100)
	assert_eq(drill.streak, 0)
	assert_eq(drill.best_streak, 1)


func test_a_drill_ends_after_its_last_cast_with_a_summary() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	practice.start_drill(3)
	var expected := 0
	for i in 3:
		expected += PracticeDrill.points_of(_cast(START + i * APART))
	assert_null(practice.drill)
	var ended: PracticeDrill = practice.last_drill
	assert_not_null(ended)
	if ended == null:
		return
	assert_true(ended.is_over())
	assert_eq(ended.score, expected)
	assert_true(practice.drill_summary.visible)
	assert_eq(practice.drill_title.text, ended.summary_title())
	assert_true("done" in practice.drill_title.text)
	assert_eq(practice.drill_body.text, ended.summary_text())
	assert_false(practice.circle.accepts_input, "no casting under the summary")
	assert_eq(practice.drill_button.text, RangeScript.DRILL_TEXT)
	assert_eq(practice.drill_status.text, "")
	assert_eq(practice.drill_again.text, RangeScript.AGAIN_TEXT % ["Fire Bolt"])

	practice.drill_close.pressed.emit()
	assert_false(practice.drill_summary.visible)
	assert_true(practice.circle.accepts_input)
	_cast(START + 3 * APART)
	assert_null(practice.drill, "casting freely again")
	assert_eq(ended.casts_done(), 3)


func test_a_cast_given_up_in_a_drill_counts_as_given_up() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	practice.start_drill()
	_cast(START)
	_begin(START + APART, 2)
	practice.circle.abandon()
	var drill: PracticeDrill = practice.drill
	assert_eq(drill.given_up, 1)
	assert_eq(drill.casts_done(), 2)
	assert_eq(drill.streak, 0)
	assert_true("cast 3 of 10" in practice.drill_status.text)


func test_stopping_a_drill_shows_what_it_came_to() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	practice.start_drill()
	_cast(START)
	practice.drill_button.pressed.emit()
	assert_null(practice.drill)
	assert_eq(practice.last_drill.casts_done(), 1)
	assert_true(practice.drill_summary.visible)
	assert_eq(practice.drill_title.text, "Drill of Fire Bolt: stopped after 1 of 10")
	assert_eq(practice.drill_button.text, RangeScript.DRILL_TEXT)


func test_stopping_before_any_cast_shows_nothing() -> void:
	_open()
	practice.start_drill()
	practice.drill_button.pressed.emit()
	assert_null(practice.drill)
	assert_false(practice.drill_summary.visible)
	assert_true(practice.circle.accepts_input)
	assert_eq(practice.drill_status.text, "")


func test_stopping_part_way_through_a_cast_gives_it_up_uncounted() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	practice.start_drill()
	_cast(START)
	_begin(START + APART, 2)
	assert_eq(practice.circle.state, SpellCircle.State.CASTING)
	var ended: PracticeDrill = practice.stop_drill()
	assert_eq(ended.given_up, 0)
	assert_eq(ended.casts_done(), 1)
	assert_eq(practice.circle.state, SpellCircle.State.READY)
	assert_null(practice.stop_drill(), "and there is nothing more to stop")


func test_choosing_another_spell_ends_the_drill() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	practice.start_drill()
	_cast(START)
	_begin(START + APART, 2)
	var lightning := SpellLibrary.find(&"lightning")
	practice.spell_bar.choose_spell(lightning)
	assert_null(practice.drill)
	var ended: PracticeDrill = practice.last_drill
	assert_eq(ended.spell, _fire_bolt())
	assert_eq(ended.given_up, 0, "the cast given up by choosing is not counted")
	assert_eq(ended.casts_done(), 1)
	assert_true(practice.drill_summary.visible)
	assert_eq(practice.circle.spell, lightning)
	assert_eq(practice.drill_again.text, RangeScript.AGAIN_TEXT % [lightning.display_name], "drilling again is of the spell now chosen")


func test_choosing_the_drilled_spell_again_keeps_the_drill() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	practice.start_drill()
	_cast(START)
	_begin(START + APART, 2)
	practice.spell_bar.choose_spell(_fire_bolt())
	var drill: PracticeDrill = practice.drill
	assert_not_null(drill, "choosing the same spell is not choosing another")
	if drill == null:
		return
	assert_eq(drill.given_up, 1, "the cast part-way through is given up and counted, as Esc gives it up")
	assert_eq(drill.casts_done(), 2)
	assert_eq(drill.streak, 0)
	assert_false(practice.drill_summary.visible)
	assert_eq(practice.circle.state, SpellCircle.State.READY)
	assert_true("cast 3 of 10" in practice.drill_status.text)
	assert_eq(practice.drill_button.text, RangeScript.STOP_TEXT)


func test_choosing_a_spell_closes_the_summary() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	practice.start_drill(1)
	_cast(START)
	assert_true(practice.drill_summary.visible)
	var ended: PracticeDrill = practice.last_drill
	practice.spell_bar.choose(1)
	assert_false(practice.drill_summary.visible)
	assert_true(practice.circle.accepts_input)
	assert_eq(practice.last_drill, ended)


func test_drilling_again_begins_another_drill() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	practice.start_drill(1)
	_cast(START)
	assert_true(practice.drill_summary.visible)
	practice.drill_again.pressed.emit()
	var drill: PracticeDrill = practice.drill
	assert_not_null(drill)
	if drill == null:
		return
	assert_eq(drill.casts_done(), 0)
	assert_eq(drill.spell, practice.circle.spell)
	assert_false(practice.drill_summary.visible)
	assert_true(practice.circle.accepts_input)


func test_a_range_with_no_spells_cannot_drill() -> void:
	_open(Spellbook.new())
	assert_null(practice.circle.spell)
	assert_true(practice.drill_button.disabled)
	assert_false(practice.start_drill())
	assert_null(practice.drill)


func test_leaving_drops_the_drill() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	practice.start_drill()
	_cast(START)
	practice._on_back_pressed()
	assert_null(practice.drill)
	assert_null(practice.last_drill, "and nothing is said of it")
	assert_false(practice.drill_summary.visible)
	assert_true(practice.drill_button.disabled)
	assert_false(practice.start_drill())


func test_leaving_closes_the_summary() -> void:
	_open()
	practice.spell_bar.choose_spell(_fire_bolt())
	practice.start_drill(1)
	_cast(START)
	assert_true(practice.drill_summary.visible)
	practice._on_back_pressed()
	assert_false(practice.drill_summary.visible)
	assert_false(practice.circle.accepts_input, "and the circle stays deaf on the way out")


func test_drill_has_the_tone_under_back() -> void:
	_open()
	var primary: AudioStreamPlayer2D = practice.get_node("MenuAudioPlayer/PrimaryPlayer")
	practice.drill_button.mouse_entered.emit()
	assert_eq(primary.stream, Loader.RESOURCES["sound"]["common_menu_map"]["opt2_sel"])
