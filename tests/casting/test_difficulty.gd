extends TestCase
## The difficulty: how forgiving the timing of the player's casts is, and
## where it holds. Where it is chosen and kept is in test_settings.gd and
## test_options.gd.

const ARENA := preload("res://magiteknician/levels/duel_arena.tscn")
const RANGE := preload("res://magiteknician/levels/practice_range.tscn")
const VERSUS_ARENA := preload("res://magiteknician/levels/versus_arena.tscn")
const TRAINING_SPHERE := preload("res://magiteknician/opponents/training_sphere.tres")
const BEAT := 250_000
const EASY := CastTuning.Difficulty.EASY
const NORMAL := CastTuning.Difficulty.NORMAL
const HARD := CastTuning.Difficulty.HARD


func before_each() -> void:
	Session.clear()
	forget_settings()
	FakeLink.forget_hosts()


func after_each() -> void:
	Session.clear()
	forget_settings()
	FakeLink.forget_hosts()


# The tuning

func test_normal_is_the_tuning_as_it_was() -> void:
	var tuning := CastTuning.new()
	assert_eq(tuning.at_difficulty(NORMAL), tuning, "not even a copy of it")
	assert_almost_eq(CastTuning.DIFFICULTY_TIMING[NORMAL], 1.0)


func test_easy_widens_and_hard_narrows_every_timing_window() -> void:
	var tuning := CastTuning.new()
	assert_gt(CastTuning.DIFFICULTY_TIMING[EASY], 1.0)
	assert_lt(CastTuning.DIFFICULTY_TIMING[HARD], 1.0)
	for which in [EASY, HARD]:
		var share: float = CastTuning.DIFFICULTY_TIMING[which]
		var at := tuning.at_difficulty(which)
		var said := CastTuning.difficulty_name(which)
		assert_almost_eq(at.rhythm_tolerance, tuning.rhythm_tolerance * share, 1e-6, said)
		assert_almost_eq(at.perfect_window, tuning.perfect_window * share, 1e-6, said)
		assert_almost_eq(at.great_window, tuning.great_window * share, 1e-6, said)
		assert_almost_eq(at.good_window, tuning.good_window * share, 1e-6, said)
		assert_almost_eq(at.poor_window, tuning.poor_window * share, 1e-6, said)
		assert_almost_eq(at.cadence_entry_window, tuning.cadence_entry_window * share, 1e-6, said)


func test_a_difficulty_leaves_aim_strays_grades_and_the_tempo_alone() -> void:
	var tuning := CastTuning.new()
	for which in [EASY, HARD]:
		var at := tuning.at_difficulty(which)
		assert_almost_eq(at.aim_weight, tuning.aim_weight)
		assert_almost_eq(at.aim_edge_score, tuning.aim_edge_score)
		assert_almost_eq(at.stray_penalty, tuning.stray_penalty)
		assert_almost_eq(at.fizzle_below, tuning.fizzle_below)
		assert_almost_eq(at.grade_s, tuning.grade_s)
		assert_almost_eq(at.potency_at_worst, tuning.potency_at_worst)
		assert_almost_eq(at.cadence_tempo_window, tuning.cadence_tempo_window)
		assert_eq(at.cadence_max_rest, tuning.cadence_max_rest)
	assert_almost_eq(tuning.rhythm_tolerance, CastTuning.new().rhythm_tolerance, 1e-6, "and the tuning it was made from is as it was")


func test_the_same_cast_scores_higher_on_easy_and_lower_on_hard() -> void:
	var tuning := CastScorer.default_tuning()
	var ticks := [0, 1, 2, 3, 4]
	var times := [0, 270_000, 480_000, 770_000, 1_000_000]
	var normal := CastScorer.score(ticks, times, [], 0, tuning)
	var easy := CastScorer.score(ticks, times, [], 0, tuning.at_difficulty(EASY))
	var hard := CastScorer.score(ticks, times, [], 0, tuning.at_difficulty(HARD))
	assert_gt(easy.quality, normal.quality)
	assert_lt(hard.quality, normal.quality)


func test_every_difficulty_has_a_name_and_a_share_of_its_own() -> void:
	var names := {}
	for which in CastTuning.Difficulty.values():
		assert_true(CastTuning.DIFFICULTY_NAMES.has(which))
		assert_true(CastTuning.DIFFICULTY_TIMING.has(which))
		names[CastTuning.DIFFICULTY_NAMES[which]] = true
	assert_eq(names.size(), CastTuning.Difficulty.size())
	assert_eq(CastTuning.difficulty_name(EASY), "Easy")
	assert_eq(CastTuning.difficulty_name(NORMAL), "Normal")
	assert_eq(CastTuning.difficulty_name(HARD), "Hard")


func test_what_is_not_the_name_of_a_difficulty_is_normal() -> void:
	assert_eq(CastTuning.difficulty_named("easy"), EASY)
	assert_eq(CastTuning.difficulty_named("hard"), HARD)
	for written: Variant in ["", "Hard", "brutal", 2, 0, 0.0, null, true, ["hard"], {}]:
		assert_eq(CastTuning.difficulty_named(written), NORMAL, str(written))


# A duel

func _duel(player_difficulty: CastTuning.Difficulty) -> Duel:
	var duel: Duel = add_managed(Duel.new())
	duel.set_process(false)
	var circles: Array[SpellCircle] = []
	for i in 2:
		var circle := SpellCircle.new()
		duel.add_child(circle)
		circle.set_process(false)
		circle.hide()
		circles.append(circle)
	var npc := NpcCaster.new()
	duel.add_child(npc)
	npc.profile = TRAINING_SPHERE.profile
	duel.player_difficulty = player_difficulty
	duel.setup(Duelist.new("You"), TRAINING_SPHERE.make_duelist(), circles[0], circles[1], npc)
	return duel


func test_a_duel_judges_the_player_at_their_difficulty_and_the_npc_at_normal() -> void:
	var duel := _duel(EASY)
	assert_almost_eq(duel.player_circle.tuning.rhythm_tolerance, duel.tuning.rhythm_tolerance * CastTuning.DIFFICULTY_TIMING[EASY], 1e-6)
	assert_eq(duel.opponent_circle.tuning, duel.tuning, "an NPC is judged as it always was")


func test_a_duel_at_normal_is_as_it_was() -> void:
	var duel := _duel(NORMAL)
	assert_eq(duel.player_circle.tuning, duel.tuning)
	assert_eq(duel.opponent_circle.tuning, duel.tuning)


func test_a_chill_narrows_the_windows_from_where_the_difficulty_put_them() -> void:
	var duel := _duel(HARD)
	var share: float = CastTuning.DIFFICULTY_TIMING[HARD]
	duel.player.precision_changed.emit(0.5)
	assert_almost_eq(duel.player_circle.tuning.rhythm_tolerance, duel.tuning.rhythm_tolerance * share * 0.5, 1e-6)
	duel.player.precision_changed.emit(1.0)
	assert_almost_eq(duel.player_circle.tuning.rhythm_tolerance, duel.tuning.rhythm_tolerance * share, 1e-6, "and back when it wears off")


# The duel arena

func _arena() -> Node:
	var arena: Node = ARENA.instantiate()
	arena.opponent_seed = 9
	add_managed(arena)
	arena.duel.set_process(false)
	return arena


func test_the_duel_arena_judges_the_player_at_the_difficulty_chosen() -> void:
	Settings.choose_difficulty(EASY)
	var arena := _arena()
	var normal := CastScorer.default_tuning()
	assert_eq(arena.duel.player_difficulty, EASY)
	assert_almost_eq(arena.player_circle.tuning.rhythm_tolerance, normal.rhythm_tolerance * CastTuning.DIFFICULTY_TIMING[EASY], 1e-6)
	assert_eq(arena.opponent_circle.tuning, normal, "and the opponent at Normal")
	assert_true("judged at Easy" in arena.overlay.body.text, "the card before the duel says so")
	assert_true(arena.overlay.body.text.begins_with(arena.opponent.introduction))
	assert_eq(arena.recorder.recording.difficulty_of(DuelRecording.PLAYER), EASY, "and the recording notes it")


func test_at_normal_the_card_says_nothing_of_it() -> void:
	var arena := _arena()
	assert_eq(arena.duel.player_difficulty, NORMAL)
	assert_false("judged at" in arena.overlay.body.text)
	assert_eq(arena.player_circle.tuning, CastScorer.default_tuning())


# The practice range

## Casts Fire Bolt on `practice`'s circle with the hand a little unsteady,
## and returns the verdict.
func _cast_in(practice: Node) -> CastResult:
	var spell := SpellLibrary.find(&"fire_bolt")
	practice.spell_bar.choose_spell(spell)
	var nudges := [0.0, 0.12, -0.06, 0.05]
	for i in spell.strokes.size():
		var stroke := spell.strokes[i]
		var nudge: float = nudges[i] if i < nudges.size() else 0.0
		practice.circle.strike(stroke.rune, stroke.position, 2_000_000 + int((stroke.tick + nudge) * BEAT))
	return practice.circle.last_result


func _quality_in_the_range_at(difficulty: CastTuning.Difficulty) -> float:
	Settings.choose_difficulty(difficulty)
	var practice: Node = add_managed(RANGE.instantiate())
	var said: String = practice.difficulty_label.text
	if difficulty == NORMAL:
		assert_eq(said, "", "Normal is the game as it was, and nothing is said of it")
	else:
		assert_true(CastTuning.difficulty_name(difficulty) in said, "the range says how it judges")
	var result := _cast_in(practice)
	assert_not_null(result)
	remove_child(practice)
	practice.free()
	return result.quality if result != null else 0.0


func test_the_practice_range_judges_at_the_difficulty_chosen() -> void:
	var normal := _quality_in_the_range_at(NORMAL)
	var easy := _quality_in_the_range_at(EASY)
	var hard := _quality_in_the_range_at(HARD)
	assert_gt(easy, normal, "the same strokes are judged more gently on Easy")
	assert_lt(hard, normal, "and more strictly on Hard")


# Versus

func _versus_arena(hosting: bool) -> Node:
	# An arena is entered by two who are joined. One entered alone says
	# that there is nobody to fight.
	var link: FakeLink = add_managed(FakeLink.new())
	var other: FakeLink = add_managed(FakeLink.new())
	var hosting_link: FakeLink = link if hosting else other
	var joining_link: FakeLink = other if hosting else link
	hosting_link.host()
	joining_link.join("127.0.0.1")
	joining_link.settle()
	Session.versus_is_host = hosting
	var arena: Node = VERSUS_ARENA.instantiate()
	arena.link = link
	add_managed(arena)
	arena.set_process(false)
	return arena


func test_the_host_judges_both_sides_at_normal_whatever_it_chose() -> void:
	Settings.choose_difficulty(EASY)
	var hosting := _versus_arena(true)
	var normal := CastScorer.default_tuning()
	assert_eq(hosting.host.duel.player_difficulty, NORMAL)
	assert_eq(hosting.host.duel.opponent_difficulty, NORMAL)
	assert_eq(hosting.player_circle.tuning, normal, "the host's own casts")
	assert_eq(hosting.opponent_circle.tuning, normal, "and the guest's, which the host judges")
	assert_true("Both of you are judged at Normal" in hosting.hud.overlay.body.text, "the card says so")
	assert_eq(hosting.recorder.recording.difficulty_of(DuelRecording.PLAYER), NORMAL)


func test_the_guest_judges_its_own_casts_at_normal_too() -> void:
	Settings.choose_difficulty(HARD)
	var joining := _versus_arena(false)
	assert_eq(joining.player_circle.tuning, CastScorer.default_tuning(), "as the host will judge them")
	assert_true("Both of you are judged at Normal" in joining.hud.overlay.body.text)


func test_at_normal_the_versus_card_says_nothing_of_it() -> void:
	var hosting := _versus_arena(true)
	assert_true("They bring" in hosting.hud.overlay.body.text)
	assert_false("judged at" in hosting.hud.overlay.body.text, "the host's card")
	var joining := _versus_arena(false)
	assert_true("They bring" in joining.hud.overlay.body.text)
	assert_false("judged at" in joining.hud.overlay.body.text, "and the guest's")
