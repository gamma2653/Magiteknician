extends TestCase
## SaveGame: progress as it is written to disk.

const PATH := "user://test_save_game.json"


# Before as well as after, so that a run killed part-way through does not
# leave a file for the next to find where it expects none.
func before_each() -> void:
	_forget()


func after_each() -> void:
	_forget()


func _forget() -> void:
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + KeptFile.WRITING)
	DirAccess.remove_absolute(PATH + KeptFile.UNREADABLE)


func _save() -> SaveGame:
	var save := SaveGame.new()
	save.campaign_id = &"a_campaign"
	save.stages_cleared = 3
	save.spell_ids = [&"spark", &"fire_bolt", &"ward", &"mend"]
	save.record_win(&"training_sphere", 0.91, 31.5)
	save.record_win(&"underclassman", 0.74, 58.0)
	return save


func test_a_save_survives_being_written_and_read() -> void:
	assert_eq(_save().write(PATH), OK)
	var read := SaveGame.read(PATH)
	assert_not_null(read)
	assert_eq(read.campaign_id, &"a_campaign")
	assert_eq(read.stages_cleared, 3)
	assert_eq(read.spell_ids, [&"spark", &"fire_bolt", &"ward", &"mend"])
	assert_almost_eq(read.best_against(&"training_sphere")["quality"], 0.91)
	assert_almost_eq(read.best_against(&"training_sphere")["seconds"], 31.5)
	assert_almost_eq(read.best_against(&"underclassman")["quality"], 0.74)


func test_the_file_is_json_a_person_can_read() -> void:
	_save().write(PATH)
	var text := FileAccess.get_file_as_string(PATH)
	assert_true("\n" in text, "one thing to a line")
	var data: Dictionary = JSON.parse_string(text)
	assert_eq(int(data["version"]), SaveGame.VERSION)
	assert_eq(data["spell_ids"], ["spark", "fire_bolt", "ward", "mend"])


func test_there_is_nothing_to_read_where_nothing_was_written() -> void:
	assert_null(SaveGame.read(PATH))


func test_a_file_that_is_not_a_save_is_ignored() -> void:
	allow_errors = true
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{ this is not json")
	file.close()
	assert_null(SaveGame.read(PATH))

	file = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("[1, 2, 3]")
	file.close()
	assert_null(SaveGame.read(PATH))


func test_a_save_that_cannot_be_read_is_put_aside() -> void:
	allow_errors = true
	var text := '{"campaign_id": "a_campaign", "stages_cleared": 3,'
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	assert_null(SaveGame.read(PATH))
	assert_false(FileAccess.file_exists(PATH), "so that a new game does not write over it")
	assert_eq(FileAccess.get_file_as_string(PATH + KeptFile.UNREADABLE), text, "and it can still be mended")


func test_a_save_written_whole_but_not_put_in_place_is_read() -> void:
	var file := FileAccess.open(PATH + KeptFile.WRITING, FileAccess.WRITE)
	file.store_string(JSON.stringify(_save().to_dict()))
	file.close()
	var read := SaveGame.read(PATH)
	assert_not_null(read)
	assert_eq(read.stages_cleared, 3)
	assert_false(FileAccess.file_exists(PATH + KeptFile.WRITING))


func test_a_save_is_written_with_nothing_left_beside_it() -> void:
	assert_eq(_save().write(PATH), OK)
	assert_eq(_save().write(PATH), OK, "and written again over itself")
	assert_false(FileAccess.file_exists(PATH + KeptFile.WRITING))
	assert_not_null(SaveGame.read(PATH))


func test_a_save_with_parts_missing_is_filled_in() -> void:
	var save := SaveGame.from_dict({"campaign_id": "a_campaign"})
	assert_eq(save.stages_cleared, 0)
	assert_eq(save.spell_ids.size(), 0)
	assert_eq(save.best.size(), 0)


func test_a_save_with_nonsense_in_it_is_tidied() -> void:
	var save := SaveGame.from_dict({
		"stages_cleared": -4,
		"spell_ids": "spark",
		"best": {"sphere": "quick", "student": {"quality": 0.5}},
	})
	assert_eq(save.stages_cleared, 0)
	assert_eq(save.spell_ids.size(), 0)
	assert_false(save.best.has("sphere"))
	assert_almost_eq(save.best_against(&"student")["quality"], 0.5)
	assert_almost_eq(save.best_against(&"student")["seconds"], 0.0)


func test_a_save_mended_with_the_wrong_kinds_of_thing_is_read() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"campaign_id": "a_campaign",
		"stages_cleared": null,
		"spell_ids": ["spark"],
		"best": {
			"sphere": {"quality": [0.9], "seconds": {"about": 30}},
			"student": {"quality": null, "seconds": "41.5"},
			"senior": {"quality": "0.8", "seconds": 20},
		},
	}))
	file.close()
	var read := SaveGame.read(PATH)
	assert_not_null(read, "rather than stopping part-way and being taken for no save")
	assert_true(FileAccess.file_exists(PATH), "and it is not put aside")
	assert_eq(read.campaign_id, &"a_campaign")
	assert_eq(read.stages_cleared, 0)
	assert_eq(read.spell_ids, [&"spark"])
	assert_almost_eq(read.best_against(&"sphere")["quality"], 0.0)
	assert_almost_eq(read.best_against(&"sphere")["seconds"], 0.0)
	assert_almost_eq(read.best_against(&"student")["quality"], 0.0)
	assert_almost_eq(read.best_against(&"student")["seconds"], 41.5, 1e-6, "a number written as text is the number")
	assert_almost_eq(read.best_against(&"senior")["quality"], 0.8)

	assert_eq(SaveGame.from_dict({"stages_cleared": "3"}).stages_cleared, 3, "stages written as text")
	assert_eq(SaveGame.from_dict({"stages_cleared": [3]}).stages_cleared, 0)
	assert_eq(SaveGame.from_dict({"stages_cleared": "three"}).stages_cleared, 0)


func test_a_best_out_of_range_is_brought_into_it() -> void:
	var save := SaveGame.from_dict({"best": {
		"sphere": {"quality": 1.7, "seconds": -5},
		"student": {"quality": -0.2, "seconds": 30},
	}})
	assert_almost_eq(save.best_against(&"sphere")["quality"], 1.0, 1e-6, "no cast is better than perfect")
	assert_almost_eq(save.best_against(&"sphere")["seconds"], 0.0, 1e-6, "nor over before it began")
	assert_almost_eq(save.best_against(&"student")["quality"], 0.0)
	assert_almost_eq(save.best_against(&"student")["seconds"], 30.0)


func test_a_number_too_large_to_be_one_is_read_as_missing() -> void:
	var save := SaveGame.from_dict({
		"stages_cleared": INF,
		"best": {
			"sphere": {"quality": NAN, "seconds": INF},
			"student": {"quality": INF, "seconds": -INF},
		},
	})
	assert_eq(save.stages_cleared, 0)
	assert_almost_eq(save.best_against(&"sphere")["quality"], 0.0)
	assert_almost_eq(save.best_against(&"sphere")["seconds"], 0.0, 1e-6, "a best that can be shown")
	assert_almost_eq(save.best_against(&"student")["quality"], 0.0)
	assert_almost_eq(save.best_against(&"student")["seconds"], 0.0)


func test_a_spell_known_twice_in_a_mended_save_is_known_once() -> void:
	var save := SaveGame.from_dict({"spell_ids": ["spark", "ward", "spark", "mend", "ward"]})
	assert_eq(save.spell_ids, [&"spark", &"ward", &"mend"], "where it was first listed")
	assert_eq(save.to_dict()["spell_ids"], ["spark", "ward", "mend"], "and it is written back once")


func test_a_better_win_replaces_the_best() -> void:
	var save := SaveGame.new()
	assert_true(save.record_win(&"sphere", 0.7, 40.0), "the first win is the best so far")
	assert_true(save.record_win(&"sphere", 0.8, 50.0), "cleaner, though slower")
	assert_almost_eq(save.best_against(&"sphere")["quality"], 0.8)
	assert_false(save.record_win(&"sphere", 0.75, 20.0), "faster, but not as clean")
	assert_almost_eq(save.best_against(&"sphere")["seconds"], 50.0)
	assert_true(save.record_win(&"sphere", 0.8, 45.0), "as clean, and faster")
	assert_almost_eq(save.best_against(&"sphere")["seconds"], 45.0)


func test_there_is_no_best_against_someone_never_beaten() -> void:
	assert_true(SaveGame.new().best_against(&"nobody").is_empty())
