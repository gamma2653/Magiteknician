extends TestCase
## Starring recordings, and the recordings that cannot be played.

const REPLAYS_MENU := preload("res://magiteknician/menus/replays_menu.tscn")
const MenuTones := preload("res://magiteknician/menus/menu_tones.gd")


func before_each() -> void:
	forget_settings()
	forget_replays()


func after_each() -> void:
	forget_settings()
	forget_replays()


func _recording(at: String, against: String = "Rizzle Dram") -> DuelRecording:
	var recording := DuelRecording.new()
	recording.recorded_at = at
	recording.sides[DuelRecording.PLAYER] = {"name": "You", "spells": ["spark"]}
	recording.sides[DuelRecording.OPPONENT] = {"name": against, "spells": ["spark"]}
	recording.events.append({"t": 0.0, "side": 0, "kind": int(DuelRecording.Kind.PREPARE), "spell": "spark"})
	recording.winner = DuelRecording.PLAYER
	recording.seconds = 10.0
	return recording


func _write(file_name: String, text: String) -> String:
	DirAccess.make_dir_recursive_absolute(Session.replay_dir)
	var path := Session.replay_dir.path_join(file_name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return path


## A recording written by a version of the game whose recordings are of
## a later shape than this one reads.
func _from_later_version(file_name: String, starred: bool = false) -> String:
	var written := _recording("2026-09-30T12:00:00").to_dict()
	written["version"] = DuelRecording.VERSION + 1
	written["game_version"] = "9.9.9"
	if starred:
		written["starred"] = true
	return _write(file_name, JSON.stringify(written))


# The star in the file

func test_a_recording_is_not_starred_until_it_is() -> void:
	var recording := _recording("2026-09-28T21:30:05")
	assert_false(recording.starred)
	assert_false(recording.to_dict().has("starred"), "a recording that is not starred is written as before")
	assert_false(DuelRecording.from_dict(recording.to_dict()).starred)


func test_a_star_is_kept_when_written_and_read() -> void:
	var recording := _recording("2026-09-28T21:30:05")
	recording.starred = true
	assert_eq(recording.to_dict()["starred"], true)
	assert_true(DuelRecording.from_dict(recording.to_dict()).starred)


func test_a_star_that_is_not_true_or_false_is_no_star() -> void:
	var written := _recording("2026-09-28T21:30:05").to_dict()
	written["starred"] = "yes"
	var read := DuelRecording.from_dict(written)
	assert_not_null(read, "it is still a recording")
	assert_false(read.starred)


func test_a_recording_knows_where_it_is_kept() -> void:
	var recording := _recording("2026-09-28T21:30:05")
	assert_eq(recording.kept_at, "")
	var path := recording.keep_in(Session.replay_dir)
	assert_eq(recording.kept_at, path)
	assert_eq(DuelRecording.read(path).kept_at, path)


func test_starring_a_recording_writes_it_to_its_file() -> void:
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	var recording := DuelRecording.read(path)
	assert_eq(recording.set_starred(true), OK)
	assert_true(DuelRecording.read(path).starred)
	assert_true(DuelRecording.is_starred_at(path))
	assert_eq(DuelRecording.read(path).title(), "Victory against Rizzle Dram", "and the rest of it is as it was")
	assert_eq(recording.set_starred(false), OK)
	assert_false(DuelRecording.read(path).starred)
	assert_false(DuelRecording.is_starred_at(path))


func test_a_recording_left_only_under_its_writing_name_is_taken_up() -> void:
	# As one written again for its star is, where the old file was removed
	# before the new one could take its place.
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	DuelRecording.read(path).set_starred(true)
	assert_eq(DirAccess.rename_absolute(path, path + KeptFile.WRITING), OK)
	var listed := DuelRecording.paths_in(Session.replay_dir)
	assert_eq(listed.size(), 1, "it is listed")
	assert_eq(listed[0], path, "under its own name")
	assert_false(FileAccess.file_exists(path + KeptFile.WRITING))
	assert_true(DuelRecording.read(path).starred, "with its star")


func test_a_recording_in_no_file_cannot_be_starred() -> void:
	var recording := _recording("2026-09-28T21:30:05")
	assert_ne(recording.set_starred(true), OK)
	assert_false(recording.starred, "nothing changed")


func test_starred_recordings_are_kept_however_many_there_are() -> void:
	var first := _recording("2026-09-28T09:00:00").keep_in(Session.replay_dir)
	DuelRecording.read(first).set_starred(true)
	for i in DuelRecording.KEEP + 2:
		_recording("2026-09-28T10:%02d:00" % [i]).keep_in(Session.replay_dir)
	assert_true(FileAccess.file_exists(first), "the oldest is starred, and kept")
	var kept := DuelRecording.all_in(Session.replay_dir)
	assert_eq(kept.size(), DuelRecording.KEEP + 1, "the last few, and the starred one beside them")
	assert_eq(kept[-2].recorded_at, "2026-09-28T10:02:00", "the two oldest that were not starred are gone")


func test_a_star_on_a_recording_from_a_later_version_is_kept_too() -> void:
	var path := _from_later_version("2026-09-28T08-00-00_later.json", true)
	assert_true(DuelRecording.is_starred_at(path))
	for i in DuelRecording.KEEP + 1:
		_recording("2026-09-28T10:%02d:00" % [i]).keep_in(Session.replay_dir)
	assert_true(FileAccess.file_exists(path))


# Why a file cannot be read

func test_a_recording_that_can_be_read_has_nothing_wrong_with_it() -> void:
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	assert_eq(DuelRecording.why_unreadable(path), "")


func test_a_file_that_is_not_a_recording_is_damaged() -> void:
	assert_eq(DuelRecording.why_unreadable(_write("a.json", "nonsense")), DuelRecording.DAMAGED)
	assert_eq(DuelRecording.why_unreadable(_write("b.json", "[1, 2]")), DuelRecording.DAMAGED)
	assert_eq(DuelRecording.why_unreadable(_write("c.json", "{}")), DuelRecording.DAMAGED, "it does not say what it is")


func test_a_recording_with_parts_missing_is_damaged_in_part() -> void:
	var written := _recording("2026-09-28T21:30:05").to_dict()
	written.erase("sides")
	var path := _write("a.json", JSON.stringify(written))
	assert_null(DuelRecording.read(path))
	assert_eq(DuelRecording.why_unreadable(path), DuelRecording.DAMAGED_IN_PART)


func test_a_version_that_is_not_a_number_is_not_taken() -> void:
	var written := _recording("2026-09-28T21:30:05").to_dict()
	written["version"] = str(DuelRecording.VERSION)
	assert_null(DuelRecording.from_dict(written))
	# Nor one that is not whole, which int() would take as the version below it.
	written["version"] = DuelRecording.VERSION + 0.5
	assert_null(DuelRecording.from_dict(written))
	var path := _write("a.json", JSON.stringify(written))
	assert_null(DuelRecording.read(path))
	assert_eq(DuelRecording.why_unreadable(path), DuelRecording.DAMAGED)


func test_a_recording_from_a_later_version_says_so() -> void:
	var path := _from_later_version("a.json")
	assert_null(DuelRecording.read(path))
	var why := DuelRecording.why_unreadable(path)
	assert_true("later version of the game (9.9.9)" in why, why)


func test_a_file_that_is_gone_says_so() -> void:
	assert_ne(DuelRecording.why_unreadable(Session.replay_dir.path_join("no_such_file.json")), "")


# In the menu

func test_the_replays_menu_lists_a_file_it_cannot_read_last_and_says_why() -> void:
	_recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	_from_later_version("2026-09-30T12-00-00_later.json")
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	assert_eq(menu.list.get_child_count(), 2)
	assert_eq(menu.selected, 0, "it opens on the recording that can be read, though the other is newer")
	assert_eq(menu.heading.text, "Victory against Rizzle Dram")
	var entry: Button = menu.list.get_child(1)
	assert_eq(entry.text, menu.CANNOT_BE_READ + "2026-09-30T12-00-00_later.json")
	assert_true("later version" in entry.tooltip_text)
	menu.select(1)
	assert_eq(menu.heading.text, menu.UNREADABLE_HEADING)
	assert_eq(menu.subtitle.text, "2026-09-30T12-00-00_later.json")
	assert_true(menu.changes.visible)
	assert_true("later version of the game (9.9.9)" in menu.changes.text, menu.changes.text)
	assert_true(menu.watch_button.disabled)
	assert_true(menu.star_button.disabled, "what cannot be read cannot be starred")
	menu._on_watch_pressed()
	assert_null(Session.replay)


func test_the_replays_menu_marks_a_recording_that_cannot_be_watched() -> void:
	var broken := _recording("2026-09-28T21:30:05")
	broken.events[0]["spell"] = "fireball"
	broken.keep_in(Session.replay_dir)
	_recording("2026-09-27T10:00:00", "Mary Farwell").keep_in(Session.replay_dir)
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	var marked: Button = menu.list.get_child(0)
	assert_true(marked.text.begins_with(menu.CANNOT_BE_WATCHED), marked.text)
	assert_true("fireball" in marked.tooltip_text)
	var plain: Button = menu.list.get_child(1)
	assert_eq(plain.text, "Victory against Mary Farwell   —   10 s")
	assert_false(menu.star_button.disabled, "one that cannot be watched can still be starred")


func test_starring_in_the_replays_menu_lists_it_first_and_keeps_it() -> void:
	_recording("2026-09-27T10:00:00", "Mary Farwell").keep_in(Session.replay_dir)
	_recording("2026-09-28T21:30:05", "Rizzle Dram").keep_in(Session.replay_dir)
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	assert_eq(menu.star_button.text, menu.STAR_TEXT)
	menu.select(1)
	assert_eq(menu.heading.text, "Victory against Mary Farwell")
	menu._on_star_pressed()
	assert_eq(menu.selected, 0, "it is now first, and still the one shown")
	assert_eq(menu.heading.text, "Victory against Mary Farwell")
	assert_eq(menu.star_button.text, menu.UNSTAR_TEXT)
	assert_eq((menu.list.get_child(0) as Button).text, menu.STARRED + "Victory against Mary Farwell   —   10 s")
	assert_eq(menu.list.get_child_count(), 2)

	# Another time the menu is opened, it is still starred and still first.
	var again: Node = add_managed(REPLAYS_MENU.instantiate())
	assert_eq(again.heading.text, "Victory against Mary Farwell")
	assert_true(again.recordings[0].starred)
	assert_eq(again.star_button.text, again.UNSTAR_TEXT)
	again._on_star_pressed()
	assert_eq(again.recordings[0].name_of(DuelRecording.OPPONENT), "Rizzle Dram", "unstarred, it goes back among the rest")
	assert_eq(again.heading.text, "Victory against Mary Farwell", "and is still the one shown")
	assert_eq(again.selected, 1)
	assert_false(DuelRecording.all_in(Session.replay_dir).any(func (recording): return recording.starred))


func test_a_star_that_cannot_be_written_changes_nothing_and_says_so() -> void:
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	# Said to be kept under its own file, where nothing can be written.
	menu.recordings[0].kept_at = path.path_join("elsewhere.json")
	menu._on_star_pressed()
	assert_true(menu.STAR_NOT_KEPT in menu.explanation.text, menu.explanation.text)
	assert_false(menu.recordings[0].starred, "nothing changed")
	assert_eq(menu.star_button.text, menu.STAR_TEXT)
	assert_false((menu.list.get_child(0) as Button).text.begins_with(menu.STARRED))
	assert_false(DuelRecording.is_starred_at(path))
	# A star that is kept takes the word that one was not away.
	menu.recordings[0].kept_at = path
	menu._on_star_pressed()
	assert_false(menu.STAR_NOT_KEPT in menu.explanation.text)
	assert_true(DuelRecording.is_starred_at(path))


func test_star_sounds_as_watch() -> void:
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	assert_eq(menu.star_button.get_meta(MenuTones.TONE_META), menu.watch_button.get_meta(MenuTones.TONE_META))
