extends TestCase
## Recordings that say something other than a number where a number
## belongs, or other than text where text belongs, as one mended by hand
## can. int() and float() of null, a list or a dictionary stop the read
## with a script error, and a script error fails the test.

const REPLAYS_MENU := preload("res://magiteknician/menus/replays_menu.tscn")
const REPLAY_ARENA := preload("res://magiteknician/levels/replay_arena.tscn")
## What a number is spoiled with, in the tests that spoil one.
const NOT_NUMBERS := [null, [10], {"about": 10}, "soon", INF]


func before_each() -> void:
	forget_settings()
	forget_replays()


func after_each() -> void:
	forget_settings()
	forget_replays()


## A recording that can be watched, as it is read back from its file.
func _written() -> Dictionary:
	var recording := DuelRecording.new()
	recording.game_version = SelfCheck.version()
	recording.recorded_at = "2026-09-28T21:30:05"
	for side in [DuelRecording.PLAYER, DuelRecording.OPPONENT]:
		recording.sides[side] = {
			"name": "You" if side == DuelRecording.PLAYER else "Rizzle Dram",
			"title": "",
			"max_health": 100.0,
			"max_chi": 100.0,
			"chi_per_second": 7.0,
			"spells": ["spark"],
		}
	recording.events.append({"t": 0.5, "side": 0, "kind": int(DuelRecording.Kind.PREPARE), "spell": "spark"})
	recording.events.append({
		"t": 1.0, "side": 0, "kind": int(DuelRecording.Kind.STRIKE),
		"rune": int(Rune.Type.FLOW), "x": 10.0, "y": -20.0, "usec": 1_000_000,
	})
	recording.winner = DuelRecording.PLAYER
	recording.seconds = 10.0
	recording.mean_quality = 0.8
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(recording.to_dict()))
	return parsed


func _write(file_name: String, text: String) -> String:
	DirAccess.make_dir_recursive_absolute(Session.replay_dir)
	var path := Session.replay_dir.path_join(file_name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return path


func test_the_recording_the_tests_spoil_can_be_watched() -> void:
	var read := DuelRecording.from_dict(_written())
	assert_not_null(read)
	assert_true(read.problems().is_empty(), " ".join(read.problems()))


# What is said of the duel as a whole

func test_what_is_not_a_number_about_the_duel_is_read_as_if_it_were_not_there() -> void:
	for odd: Variant in NOT_NUMBERS:
		var written := _written()
		for field in ["seconds", "winner", "mean_quality"]:
			written[field] = odd
		var read := DuelRecording.from_dict(written)
		assert_not_null(read, "it is a recording all the same, with %s" % [str(odd)])
		if read == null:
			continue
		assert_eq(read.seconds, 0.0, str(odd))
		assert_eq(read.winner, -1, "nobody is said to have won, with %s" % [str(odd)])
		assert_eq(read.mean_quality, 0.0, str(odd))
		assert_eq(read.events.size(), 2, "and what was done is all there")
		assert_true(read.problems().is_empty(), "and it can be watched")


func test_what_is_not_text_is_read_as_if_it_were_not_there() -> void:
	for odd: Variant in [null, 5, ["Rizzle"], {"name": "Rizzle"}]:
		var written := _written()
		for field in ["game_version", "recorded_at", "occasion"]:
			written[field] = odd
		written["sides"][DuelRecording.OPPONENT]["name"] = odd
		written["sides"][DuelRecording.OPPONENT]["title"] = odd
		var read := DuelRecording.from_dict(written)
		assert_not_null(read, str(odd))
		if read == null:
			continue
		assert_eq(read.game_version, "", str(odd))
		assert_false(read.fought_in_another_version(), "it is taken to be of this version")
		assert_eq(read.recorded_at, "", str(odd))
		assert_eq(read.occasion, "duel", str(odd))
		assert_eq(read.name_of(DuelRecording.OPPONENT), "", "and not \"<null>\" or the like")
		assert_eq(read.title_of(DuelRecording.OPPONENT), "", str(odd))
		assert_true("The recording does not say who the opponent was." in read.problems(), str(odd))


func test_a_number_written_as_text_is_the_number() -> void:
	var written := _written()
	written["seconds"] = "12.5"
	written["winner"] = "1"
	written["events"][1]["usec"] = "1500000"
	var read := DuelRecording.from_dict(written)
	assert_not_null(read)
	if read == null:
		return
	assert_eq(read.seconds, 12.5)
	assert_eq(read.winner, DuelRecording.OPPONENT)
	assert_eq(read.events[1]["usec"], 1_500_000)


func test_a_length_and_a_quality_are_read_within_their_bounds() -> void:
	var written := _written()
	written["seconds"] = -5.0
	written["mean_quality"] = 3.0
	var read := DuelRecording.from_dict(written)
	assert_eq(read.seconds, 0.0)
	assert_eq(read.mean_quality, 1.0)
	written["mean_quality"] = -0.5
	assert_eq(DuelRecording.from_dict(written).mean_quality, 0.0)


# What was done

func test_a_stroke_that_does_not_say_what_it_was_or_whose_makes_the_file_unreadable() -> void:
	for field in ["kind", "side", "rune"]:
		# 0.5 is neither side, kind nor rune: int() would make it 0.
		for odd: Variant in [null, [1], {"what": 1}, "a stroke", 0.5, "1.5"]:
			var spoiled := _written()
			spoiled["events"][1][field] = odd
			assert_null(DuelRecording.from_dict(spoiled), "a %s of %s" % [field, JSON.stringify(odd)])
	var written := _written()
	written["events"][1]["kind"] = null
	var path := _write("2026-09-28T21-30-05_rizzle_dram.json", JSON.stringify(written))
	assert_null(DuelRecording.read(path))
	assert_eq(DuelRecording.why_unreadable(path), DuelRecording.DAMAGED_IN_PART)


## Read as 0, they would be a stroke made at the centre of the circle, at
## the start of the duel or on a clock that never ran: not the stroke that
## was made, and the replay would go otherwise than the duel did.
func test_a_time_or_place_that_is_not_a_number_makes_the_file_unreadable() -> void:
	for field in ["t", "x", "y", "usec"]:
		for odd: Variant in NOT_NUMBERS:
			var spoiled := _written()
			spoiled["events"][1][field] = odd
			assert_null(DuelRecording.from_dict(spoiled), "a %s of %s" % [field, str(odd)])
		var missing := _written()
		missing["events"][1].erase(field)
		assert_null(DuelRecording.from_dict(missing), "a stroke without a %s" % [field])
	var untimed := _written()
	untimed["events"][0]["t"] = null
	assert_null(DuelRecording.from_dict(untimed), "a spell laid out at no time")
	var written := _written()
	written["events"][1]["usec"] = "soon"
	var path := _write("2026-09-28T21-30-05_rizzle_dram.json", JSON.stringify(written))
	assert_null(DuelRecording.read(path))
	assert_eq(DuelRecording.why_unreadable(path), DuelRecording.DAMAGED_IN_PART)


# The two duelists

func test_a_duelist_whose_figures_are_not_numbers_is_made_all_the_same_and_not_watched() -> void:
	for field in ["max_health", "max_chi", "chi_per_second"]:
		for odd: Variant in NOT_NUMBERS:
			var written := _written()
			written["sides"][DuelRecording.OPPONENT][field] = odd
			var read := DuelRecording.from_dict(written)
			assert_not_null(read, "a %s of %s" % [field, str(odd)])
			if read == null:
				continue
			var made := read.duelist(DuelRecording.OPPONENT)
			assert_not_null(made, "the duelist can still be made, to be shown")
			if made == null:
				continue
			assert_eq(made.max_health, 100.0, "a %s of %s" % [field, str(odd)])
			assert_eq(made.max_chi, 100.0, "a %s of %s" % [field, str(odd)])
			assert_false(made.is_defeated(), "and is not beaten before the first stroke")
			assert_gt(read.problems().size(), 0, "but it is not watched: a %s of %s" % [field, str(odd)])


func test_figures_no_duelist_can_have_make_it_one_that_cannot_be_watched() -> void:
	for figure: Array in [["max_health", 0.0], ["max_health", -20.0], ["max_chi", 0.0], ["chi_per_second", -1.0]]:
		var written := _written()
		written["sides"][DuelRecording.PLAYER][figure[0]] = figure[1]
		var read := DuelRecording.from_dict(written)
		assert_gt(read.problems().size(), 0, "a %s of %s" % figure)
		assert_gt(read.duelist(DuelRecording.PLAYER).max_health, 0.0, "a %s of %s" % figure)
	# None at all coming back is a figure a duelist can have.
	var still := _written()
	still["sides"][DuelRecording.PLAYER]["chi_per_second"] = 0.0
	var read_still := DuelRecording.from_dict(still)
	assert_true(read_still.problems().is_empty(), " ".join(read_still.problems()))
	assert_eq(read_still.duelist(DuelRecording.PLAYER).chi_per_second, 0.0)


func test_a_duelist_whose_figures_are_not_written_begins_as_any_does() -> void:
	var written := _written()
	for field in ["max_health", "max_chi", "chi_per_second"]:
		written["sides"][DuelRecording.OPPONENT].erase(field)
	var read := DuelRecording.from_dict(written)
	assert_true(read.problems().is_empty(), " ".join(read.problems()))
	var made := read.duelist(DuelRecording.OPPONENT)
	assert_eq(made.max_health, 100.0)
	assert_eq(made.max_chi, 100.0)
	assert_eq(made.chi_per_second, Duelist.new().chi_per_second)


# In the menu and the arena

func test_the_replays_menu_shows_one_whose_duelist_is_not_made_of_numbers() -> void:
	var written := _written()
	written["sides"][DuelRecording.OPPONENT]["max_health"] = null
	_write("2026-09-28T21-30-05_rizzle_dram.json", JSON.stringify(written))
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	assert_eq(menu.recordings.size(), 1, "it can be read")
	assert_eq(menu.list.get_child_count(), 1)
	var entry: Button = menu.list.get_child(0)
	assert_true(entry.text.begins_with(menu.CANNOT_BE_WATCHED), entry.text)
	assert_true("Rizzle Dram brought Spark." in menu.brought.text, menu.brought.text)
	assert_true(menu.watch_button.disabled)
	assert_true("how much health the opponent" in menu.changes.text, menu.changes.text)


func test_the_replay_arena_will_not_play_one_whose_duelist_is_not_made_of_numbers() -> void:
	var written := _written()
	written["sides"][DuelRecording.PLAYER]["max_chi"] = "plenty"
	Session.replay = DuelRecording.from_dict(written)
	var arena: Node = add_managed(REPLAY_ARENA.instantiate())
	assert_eq(arena.hud.overlay.heading.text, "Nothing to watch")
	assert_true("how much chi the player" in arena.hud.overlay.body.text, arena.hud.overlay.body.text)
	assert_null(arena.player.duel, "no duel is fought with it")


# More of what is said of the duel, and of what was done

func test_a_winner_that_is_neither_side_is_nobody() -> void:
	for odd: Variant in [5, -3, 0.5, "2", "the player"]:
		var written := _written()
		written["winner"] = odd
		var read := DuelRecording.from_dict(written)
		assert_not_null(read, str(odd))
		if read == null:
			continue
		assert_eq(read.winner, -1, "nobody is said to have won, with %s" % [str(odd)])
		assert_true(read.title().ends_with("not finished"), read.title())


func test_a_spell_laid_out_that_is_not_named_with_text_names_none() -> void:
	for odd: Variant in [null, 5, ["spark"]]:
		var written := _written()
		written["events"][0]["spell"] = odd
		var read := DuelRecording.from_dict(written)
		assert_not_null(read, str(odd))
		if read == null:
			continue
		assert_eq(read.events[0]["spell"], "", "and not \"<null>\" or the like, with %s" % [str(odd)])
		assert_true("There is no spell with the id ''." in read.problems(), " ".join(read.problems()))


## The guest of a versus duel reads each note from the host with event_from()
## only once event_problems() has found nothing wrong with it. What is read
## past in a file is still refused there, and what is let through is read
## as it always was.
func test_a_note_from_a_host_is_read_as_before() -> void:
	var stroke: Dictionary = _written()["events"][1]
	assert_true(DuelRecording.event_problems(stroke).is_empty(), " ".join(DuelRecording.event_problems(stroke)))
	var read := DuelRecording.event_from(stroke)
	for field in ["side", "kind", "rune", "usec"]:
		assert_eq(typeof(read[field]), TYPE_INT, field)
	for field in ["t", "x", "y"]:
		assert_eq(typeof(read[field]), TYPE_FLOAT, field)
	assert_eq(read["t"], 1.0)
	assert_eq(read["x"], 10.0)
	assert_eq(read["y"], -20.0)
	assert_eq(read["rune"], int(Rune.Type.FLOW))
	assert_eq(read["usec"], 1_000_000)
	for field in ["t", "side", "kind", "rune", "x", "y", "usec"]:
		for odd: Variant in NOT_NUMBERS + ["1"]:
			var spoiled := stroke.duplicate()
			spoiled[field] = odd
			assert_false(DuelRecording.event_problems(spoiled).is_empty(), "a %s of %s is refused" % [field, str(odd)])
	var laid_out: Dictionary = _written()["events"][0]
	assert_true(DuelRecording.event_problems(laid_out).is_empty(), " ".join(DuelRecording.event_problems(laid_out)))
	for odd: Variant in [null, 5, ["spark"]]:
		var spoiled := laid_out.duplicate()
		spoiled["spell"] = odd
		assert_false(DuelRecording.event_problems(spoiled).is_empty(), "a spell of %s is refused" % [str(odd)])
