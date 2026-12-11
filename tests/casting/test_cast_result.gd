extends TestCase
## CastResult read back from a dictionary: a save or a message can hold
## anything, and what is not a cast result is read as one that came to
## nothing, without stopping the read.


func _good() -> Dictionary:
	return {
		"deviations": [0.0, 0.1, -0.2],
		"judgements": [CastResult.Judgement.PERFECT, CastResult.Judgement.GREAT, CastResult.Judgement.GOOD],
		"aim_errors": [0.0, 0.5, 1.0],
		"strays": 1,
		"usec_per_tick": 400_000.0,
		"origin_usec": 1_000_000.0,
		"duration_usec": 2_000_000,
		"rhythm_was_measured": true,
		"rhythm_score": 0.9,
		"aim_score": 0.8,
		"quality": 0.85,
		"grade": CastResult.Grade.A,
		"potency": 1.1,
		"cadence_links": 2,
		"cadence_bonus": 0.1,
	}


## Everything a result is shown or told by, so that a result that cannot
## be shown raises an engine error and fails the test.
func _assert_can_be_shown(result: CastResult) -> void:
	assert_true(not result.grade_name.is_empty())
	ResultPanel.summary_text(result)
	ResultPanel.tempo_text(result)
	ResultPanel.judgements_text(result)
	str(result)
	for judgement in result.judgements:
		assert_true(Rune.JUDGEMENT_COLORS.has(judgement))


func test_a_good_result_is_read_as_it_was_written() -> void:
	var result := CastResult.from_dict(JSON.parse_string(JSON.stringify(_good())))
	assert_eq(result.stroke_count, 3)
	assert_eq(result.judgements.size(), 3)
	assert_eq(result.judgements[1], CastResult.Judgement.GREAT)
	assert_almost_eq(result.aim_errors[2], 1.0)
	assert_eq(result.strays, 1)
	assert_eq(result.duration_usec, 2_000_000)
	assert_true(result.rhythm_was_measured)
	assert_eq(result.grade, CastResult.Grade.A)
	assert_almost_eq(result.potency, 1.1)
	assert_eq(result.cadence_links, 2)
	assert_almost_eq(result.cadence_bonus, 0.1)


func test_a_grade_that_is_none_of_them_is_a_fizzle() -> void:
	for written: Variant in [9, -1, 2.5, "best", null, [1], {}, INF]:
		var data := _good()
		data["grade"] = written
		var result := CastResult.from_dict(data)
		assert_eq(result.grade, CastResult.Grade.FIZZLE, str(written))
		assert_eq(result.grade_name, "Fizzle", str(written))
		assert_almost_eq(result.potency, 0.0, 1e-6, "a fizzle has no potency: %s" % [written])


func test_a_grade_written_whole_as_a_float_is_read() -> void:
	var data := _good()
	data["grade"] = 1.0
	assert_eq(CastResult.from_dict(data).grade, CastResult.Grade.A)


func test_a_fizzle_has_no_potency_whatever_is_written() -> void:
	var data := _good()
	data["grade"] = CastResult.Grade.FIZZLE
	data["potency"] = 1.4
	assert_almost_eq(CastResult.from_dict(data).potency, 0.0)


func test_strokes_that_are_not_a_list_are_read_as_none() -> void:
	for written: Variant in [5, 2.0, "0.1, 0.2", {}, null]:
		for field in ["deviations", "judgements", "aim_errors"]:
			var data := _good()
			data[field] = written
			var result := CastResult.from_dict(data)
			assert_eq(result.stroke_count, 0, "%s: %s" % [field, written])
			assert_eq(result.judgements.size(), 0)
			assert_eq(result.aim_errors.size(), 0)
			_assert_can_be_shown(result)


func test_a_list_with_something_else_in_it_is_read_as_none() -> void:
	for field in ["deviations", "judgements", "aim_errors"]:
		var data := _good()
		var list: Array = data[field].duplicate()
		list[1] = "late"
		data[field] = list
		assert_eq(CastResult.from_dict(data).stroke_count, 0, field)


func test_a_judgement_that_is_none_of_them_is_not_shown() -> void:
	for written: Variant in [7, -1, 1.5]:
		var data := _good()
		data["judgements"] = [0, written, 1]
		var result := CastResult.from_dict(data)
		assert_eq(result.judgements.size(), 0, str(written))
		assert_eq(result.stroke_count, 0, "the strokes go with it: %s" % [written])
		_assert_can_be_shown(result)


func test_only_the_strokes_every_list_speaks_of_are_read() -> void:
	var data := _good()
	data["judgements"] = [0, 1]
	var result := CastResult.from_dict(data)
	assert_eq(result.stroke_count, 2)
	assert_eq(result.judgements.size(), 2)
	assert_eq(result.aim_errors.size(), 2)
	assert_almost_eq(result.deviations[1], 0.1)
	_assert_can_be_shown(result)


func test_figures_that_are_not_numbers_are_read_as_none() -> void:
	var fields := [
		"strays", "usec_per_tick", "origin_usec", "duration_usec", "rhythm_was_measured",
		"rhythm_score", "aim_score", "quality", "potency", "cadence_links", "cadence_bonus",
	]
	for written: Variant in [null, [1], {"a": 1}, "lots", NAN]:
		var data := _good()
		for field in fields:
			data[field] = written
		var result := CastResult.from_dict(data)
		assert_eq(result.strays, 0, str(written))
		assert_almost_eq(result.usec_per_tick, 0.0)
		assert_almost_eq(result.origin_usec, 0.0)
		assert_eq(result.duration_usec, 0)
		assert_false(result.rhythm_was_measured)
		assert_almost_eq(result.quality, 0.0)
		assert_almost_eq(result.potency, 0.0)
		assert_eq(result.cadence_links, 0)
		assert_almost_eq(result.cadence_bonus, 0.0)
		_assert_can_be_shown(result)


func test_figures_are_kept_to_what_a_cast_can_have() -> void:
	var data := _good()
	data["quality"] = 3.0
	data["rhythm_score"] = -1.0
	data["aim_score"] = 1.5
	data["strays"] = -4
	data["usec_per_tick"] = -400_000.0
	data["duration_usec"] = -1
	data["potency"] = -0.5
	data["cadence_links"] = -2
	data["cadence_bonus"] = -0.1
	var result := CastResult.from_dict(data)
	assert_almost_eq(result.quality, 1.0)
	assert_almost_eq(result.rhythm_score, 0.0)
	assert_almost_eq(result.aim_score, 1.0)
	assert_eq(result.strays, 0)
	assert_almost_eq(result.usec_per_tick, 0.0)
	assert_almost_eq(result.ticks_per_minute(), 0.0, 1e-6, "and so it has no tempo")
	assert_eq(result.duration_usec, 0)
	assert_almost_eq(result.potency, 0.0)
	assert_eq(result.cadence_links, 0)
	assert_almost_eq(result.cadence_bonus, 0.0)


func test_only_true_is_taken_for_a_measured_rhythm() -> void:
	for written: Variant in [1, "true", [true]]:
		var data := _good()
		data["rhythm_was_measured"] = written
		assert_false(CastResult.from_dict(data).rhythm_was_measured, str(written))


func test_nothing_at_all_is_a_fizzle() -> void:
	var result := CastResult.from_dict({})
	assert_true(result.fizzled)
	assert_eq(result.stroke_count, 0)
	_assert_can_be_shown(result)
