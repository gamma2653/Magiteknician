extends TestCase
## DrillBests: the best drill of each spell, kept from one run of the game
## to the next.

const PATH := "user://test_drill_bests.json"

const S := CastResult.Grade.S
const A := CastResult.Grade.A
const B := CastResult.Grade.B
const C := CastResult.Grade.C
const FIZZLE := CastResult.Grade.FIZZLE
const PERFECT := CastResult.Judgement.PERFECT
const GREAT := CastResult.Judgement.GREAT
const GOOD := CastResult.Judgement.GOOD
const MISS := CastResult.Judgement.MISS
const EASY := CastTuning.Difficulty.EASY
const NORMAL := CastTuning.Difficulty.NORMAL
const HARD := CastTuning.Difficulty.HARD
## A quality that earns each grade.
const QUALITY_OF := {
	CastResult.Grade.S: 1.0,
	CastResult.Grade.A: 0.9,
	CastResult.Grade.B: 0.75,
	CastResult.Grade.C: 0.6,
	CastResult.Grade.D: 0.4,
	CastResult.Grade.FIZZLE: 0.1,
}


# Before as well as after, so that a run killed part-way through does not
# leave a file for the next to find where it expects none.
func before_each() -> void:
	_forget()


func after_each() -> void:
	_forget()


func _forget() -> void:
	for path in [PATH, PATH + KeptFile.WRITING, PATH + KeptFile.UNREADABLE]:
		DirAccess.remove_absolute(path)


func _fire_bolt() -> Spell:
	return SpellLibrary.find(&"fire_bolt")


func _result(grade: CastResult.Grade, judgements: Array = []) -> CastResult:
	var tuning := CastScorer.default_tuning()
	var result := CastResult.new()
	result.quality = QUALITY_OF[grade]
	result.grade = grade
	result.potency = tuning.potency(result.quality)
	result.judgements.assign(judgements)
	result.rhythm_was_measured = true
	return result


## A drill of `spell` (Fire Bolt if none) at `difficulty`, of `rounds` casts
## (as many as there are grades if none), with a cast of each of `grades`.
func _drill(grades: Array, spell: Spell = null, difficulty: CastTuning.Difficulty = NORMAL, rounds: int = -1) -> PracticeDrill:
	var drill := PracticeDrill.new(spell if spell != null else _fire_bolt(), grades.size() if rounds < 0 else rounds)
	drill.difficulty = difficulty
	for grade: CastResult.Grade in grades:
		drill.take(_result(grade))
	return drill


func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


# Keeping a best

func test_there_is_no_best_before_a_drill_is_finished() -> void:
	var bests := DrillBests.new()
	assert_eq(bests.best_of(_fire_bolt(), NORMAL), {})
	assert_eq(bests.kept_best(_fire_bolt(), NORMAL), {})
	assert_eq(bests.kept_best(null, NORMAL), {})
	assert_eq(bests.line_for(_fire_bolt(), NORMAL), "No best drill of Fire Bolt yet\n%s" % [DrillBests.NONE_YET_TEXT])
	assert_eq(bests.line_for(null, NORMAL), "", "nothing is said where there is no spell")


func test_a_drill_run_to_its_last_cast_sets_a_best() -> void:
	var bests := DrillBests.new()
	var drill := _drill([S, A])
	var outcome := bests.record(drill)
	assert_true(outcome["counted"])
	assert_true(outcome["is_new"])
	assert_eq(outcome["previous"], {})
	assert_eq(outcome["outgrown"], {})
	var best := bests.best_of(_fire_bolt(), NORMAL, 2)
	assert_eq(best.get("score"), drill.score)
	assert_eq(best.get("best_streak"), 2)
	assert_eq(best.get("rounds"), 2)
	assert_eq(best.get("fingerprint"), _fire_bolt().fingerprint())
	assert_false(best.has("on_the_beat"), "no stroke was judged, so nothing is said of the beat")
	assert_eq(DrillBests.verdict(drill, outcome), "A first best of Fire Bolt.")


func test_a_drill_stopped_early_sets_no_best() -> void:
	var bests := DrillBests.new()
	var drill := _drill([S, S], null, NORMAL, 3)
	assert_false(drill.is_over())
	var outcome := bests.record(drill)
	assert_false(outcome["counted"])
	assert_false(outcome["is_new"])
	assert_true(bests.bests.is_empty())
	assert_eq(DrillBests.verdict(drill, outcome), "%s There is none yet." % [DrillBests.STOPPED_TEXT])


func test_a_drill_stopped_early_names_the_best_it_did_not_beat() -> void:
	var bests := DrillBests.new()
	var first := _drill([S, S, S])
	bests.record(first)
	var stopped := _drill([S], null, NORMAL, 3)
	var outcome := bests.record(stopped)
	assert_false(outcome["counted"])
	assert_eq(DrillBests.verdict(stopped, outcome), "%s The best is %d." % [DrillBests.STOPPED_TEXT, first.score])
	assert_eq(bests.best_of(_fire_bolt(), NORMAL, 3).get("score"), first.score, "and the best is as it was")


func test_a_better_drill_replaces_the_best_and_a_worse_does_not() -> void:
	var bests := DrillBests.new()
	var fair := _drill([A, A])
	bests.record(fair)
	var good := _drill([S, S])
	var outcome := bests.record(good)
	assert_true(outcome["is_new"])
	assert_eq(outcome["previous"].get("score"), fair.score)
	assert_eq(DrillBests.verdict(good, outcome), "A new best! The last was %d, with a best streak of 2." % [fair.score])
	var poor := _drill([C, C])
	outcome = bests.record(poor)
	assert_true(outcome["counted"])
	assert_false(outcome["is_new"])
	assert_eq(bests.best_of(_fire_bolt(), NORMAL, 2).get("score"), good.score)
	assert_eq(DrillBests.verdict(poor, outcome), "No new best: the best is %d, %d more than this." % [good.score, good.score - poor.score])


func test_a_tie_on_score_goes_to_the_longer_streak() -> void:
	var bests := DrillBests.new()
	var broken := _drill([S, FIZZLE, S])
	var unbroken := _drill([S, S, FIZZLE])
	assert_eq(broken.score, unbroken.score)
	bests.record(broken)
	assert_true(bests.record(unbroken)["is_new"])
	assert_eq(bests.best_of(_fire_bolt(), NORMAL, 3).get("best_streak"), 2)
	var again := _drill([S, S, FIZZLE])
	var outcome := bests.record(again)
	assert_false(outcome["is_new"], "a drill no better than the best is not a new best")
	assert_eq(DrillBests.verdict(again, outcome), "No new best: this matched the best's score of 200, and did no better on streak or on the beat.")


func test_a_tie_on_score_and_streak_goes_to_more_on_the_beat() -> void:
	var loose := PracticeDrill.new(_fire_bolt(), 1)
	loose.take(_result(S, [PERFECT, MISS]))
	var tight := PracticeDrill.new(_fire_bolt(), 1)
	tight.take(_result(S, [PERFECT, GREAT]))
	assert_true(DrillBests.is_better(DrillBests.entry_of(tight), DrillBests.entry_of(loose)))
	assert_false(DrillBests.is_better(DrillBests.entry_of(loose), DrillBests.entry_of(tight)))
	assert_true(DrillBests.is_better(DrillBests.entry_of(loose), {}), "any drill is better than none")


func test_each_difficulty_keeps_a_best_of_its_own() -> void:
	var bests := DrillBests.new()
	var easy := _drill([S, S], null, EASY)
	bests.record(easy)
	assert_eq(bests.best_of(_fire_bolt(), NORMAL, 2), {}, "a drill on Easy is not set against one on Normal")
	assert_eq(bests.best_of(_fire_bolt(), HARD, 2), {})
	var hard := _drill([C, C], null, HARD)
	var outcome := bests.record(hard)
	assert_true(outcome["is_new"], "a worse score on Hard is still the first best on Hard")
	assert_eq(outcome["outgrown"], {}, "and the best on Easy is not told of as if it had been outgrown")
	assert_eq(DrillBests.verdict(hard, outcome), "A first best of Fire Bolt at Hard.")
	assert_eq(bests.best_of(_fire_bolt(), EASY, 2).get("score"), easy.score, "the best on Easy is kept")
	assert_eq(bests.best_of(_fire_bolt(), HARD, 2).get("score"), hard.score)


func test_a_best_of_a_spell_since_changed_is_not_set_against_it() -> void:
	var bests := DrillBests.new()
	var old := _drill([S, S])
	bests.record(old)
	var changed: Spell = _fire_bolt().duplicate()
	changed.chi_cost += 5.0
	assert_ne(changed.fingerprint(), _fire_bolt().fingerprint())
	assert_eq(bests.best_of(changed, NORMAL, 2), {})
	assert_false(bests.kept_best(changed, NORMAL).is_empty(), "it is still kept")
	assert_eq(bests.line_for(changed, NORMAL, 2), "No best drill of Fire Bolt as it is now\nIts best of %d was from before it changed" % [old.score])
	var worse := _drill([C, C], changed)
	var outcome := bests.record(worse)
	assert_true(outcome["is_new"], "a drill of the spell as it is now takes the old best's place")
	assert_eq(outcome["outgrown"].get("score"), old.score)
	assert_eq(DrillBests.verdict(worse, outcome), "A first best of Fire Bolt as it is now. Its best of %d was from before it changed." % [old.score])
	assert_eq(bests.best_of(changed, NORMAL, 2).get("score"), worse.score)
	assert_eq(bests.best_of(_fire_bolt(), NORMAL, 2), {}, "and the spell as it was has none now")


func test_a_drill_stopped_early_says_there_is_no_best_of_the_spell_as_it_is() -> void:
	var bests := DrillBests.new()
	bests.record(_drill([S, S]))
	var changed: Spell = _fire_bolt().duplicate()
	changed.chi_cost += 5.0
	var stopped := _drill([S], changed, NORMAL, 2)
	assert_eq(DrillBests.verdict(stopped, bests.record(stopped)), "%s There is none of Fire Bolt as it is now." % [DrillBests.STOPPED_TEXT])


func test_a_best_of_a_drill_of_another_length_is_not_set_against_it() -> void:
	var bests := DrillBests.new()
	var short := _drill([S, S])
	bests.record(short)
	assert_eq(bests.best_of(_fire_bolt(), NORMAL, 3), {})
	assert_eq(bests.line_for(_fire_bolt(), NORMAL, 3), "No best drill of Fire Bolt as it is now\nIts best of %d was a drill of 2 casts" % [short.score])


func test_the_range_line_shows_the_figures_of_the_best() -> void:
	var bests := DrillBests.new()
	var drill := PracticeDrill.new(_fire_bolt(), 2)
	drill.take(_result(S, [PERFECT, GREAT, GOOD, MISS]))
	drill.take(_result(FIZZLE, [MISS, MISS, MISS, MISS]))
	bests.record(drill)
	assert_eq(bests.line_for(_fire_bolt(), NORMAL, 2), "Best drill of Fire Bolt\nScore 100 · Streak 1 · On the beat 25%")
	assert_eq(DrillBests.figures({"score": 300, "best_streak": 3}), "Score 300 · Streak 3 · On the beat –", "a best with no stroke judged says nothing of the beat")


# The file

func test_bests_survive_being_written_and_read() -> void:
	var bests := DrillBests.new()
	var drill := PracticeDrill.new(_fire_bolt(), 2)
	drill.take(_result(S, [PERFECT, GREAT, GOOD, MISS]))
	drill.take(_result(A, [PERFECT, PERFECT, PERFECT, PERFECT]))
	bests.record(drill)
	var hard := _drill([B], SpellLibrary.find(&"lightning"), HARD)
	bests.record(hard)
	assert_eq(bests.write(PATH), OK)
	var read := DrillBests.read(PATH)
	var best := read.best_of(_fire_bolt(), NORMAL, 2)
	assert_eq(best.get("score"), drill.score)
	assert_eq(best.get("best_streak"), 2)
	assert_almost_eq(float(best.get("on_the_beat", -1.0)), 0.75)
	assert_eq(read.best_of(SpellLibrary.find(&"lightning"), HARD, 1).get("score"), hard.score)
	assert_false(read.record(drill)["is_new"], "read back, the same drill is no better than itself")


func test_the_file_is_json_a_person_can_read() -> void:
	var bests := DrillBests.new()
	var drill := _drill([S, S])
	bests.record(drill)
	bests.write(PATH)
	var text := FileAccess.get_file_as_string(PATH)
	assert_true("\n" in text, "one thing to a line")
	var data: Dictionary = JSON.parse_string(text)
	assert_eq(int(data["version"]), DrillBests.VERSION)
	assert_eq(int(data["spells"]["fire_bolt"]["normal"]["score"]), drill.score, "by the spell's id and the difficulty's name")


func test_there_are_no_bests_where_nothing_was_written() -> void:
	var read := DrillBests.read(PATH)
	assert_not_null(read)
	assert_true(read.bests.is_empty())
	assert_false(FileAccess.file_exists(PATH), "and reading writes nothing")


func test_bests_that_cannot_be_read_are_put_aside() -> void:
	allow_errors = true
	var text := '{"version": 1, "spells": {"fire_bolt":'
	_write_text(PATH, text)
	var read := DrillBests.read(PATH)
	assert_true(read.bests.is_empty())
	assert_false(FileAccess.file_exists(PATH), "so that the next best does not write over them")
	assert_eq(FileAccess.get_file_as_string(PATH + KeptFile.UNREADABLE), text, "and they can still be mended")
	read.record(_drill([S]))
	assert_eq(read.write(PATH), OK)
	assert_eq(FileAccess.get_file_as_string(PATH + KeptFile.UNREADABLE), text, "a new best leaves them where they were put")


func test_a_file_that_is_not_bests_reads_as_none() -> void:
	allow_errors = true
	_write_text(PATH, "[1, 2, 3]")
	assert_true(DrillBests.read(PATH).bests.is_empty())
	assert_true(DrillBests.from_dict({"spells": [1, 2]}).bests.is_empty())
	assert_true(DrillBests.from_dict({}).bests.is_empty())


func test_bests_written_whole_but_not_put_in_place_are_read() -> void:
	var bests := DrillBests.new()
	bests.record(_drill([S, S]))
	_write_text(PATH + KeptFile.WRITING, JSON.stringify(bests.to_dict()))
	var read := DrillBests.read(PATH)
	assert_eq(read.best_of(_fire_bolt(), NORMAL, 2).get("score"), 200)
	assert_false(FileAccess.file_exists(PATH + KeptFile.WRITING))


func test_bests_mended_badly_are_tidied() -> void:
	var print_ := _fire_bolt().fingerprint()
	var read := DrillBests.from_dict({
		"spells": {
			"fire_bolt": {
				"normal": {"score": -5, "best_streak": 3, "rounds": 0, "fingerprint": print_, "on_the_beat": 4},
				"hard": {"score": "lots", "best_streak": 3, "rounds": 10, "fingerprint": print_},
				"brutal": {"score": 900, "best_streak": 3, "rounds": 10, "fingerprint": print_},
				"easy": {"score": 900, "best_streak": 3, "rounds": 10},
			},
			"lightning": "not a best",
			"spark": {"normal": {"score": INF, "best_streak": 3, "rounds": 10, "fingerprint": print_}},
			"ward": {"normal": [1, 2, 3]},
		},
	})
	assert_eq(read.bests.keys(), ["fire_bolt"], "what is not a best is left out")
	var kept: Dictionary = read.bests.get("fire_bolt", {})
	assert_eq(kept.keys(), ["normal"], "as is a difficulty there is none of, a word for a number and a best with no fingerprint")
	var best: Dictionary = kept.get("normal", {})
	assert_eq(best.get("score"), 0, "a score is no less than none")
	assert_eq(best.get("rounds"), 1, "a drill is at least one cast")
	assert_almost_eq(float(best.get("on_the_beat", -1.0)), 1.0, 1e-6, "and no more than all of it was on the beat")
