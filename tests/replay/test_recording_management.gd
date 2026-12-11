extends TestCase
## Naming recordings, deleting them and exporting copies of them, from the
## replays menu, and being told when a duel could not be recorded.

const REPLAYS_MENU := preload("res://magiteknician/menus/replays_menu.tscn")
const ReplaysMenu := preload("res://magiteknician/menus/replays_menu.gd")
const MenuTones := preload("res://magiteknician/menus/menu_tones.gd")
const ARENA := preload("res://magiteknician/levels/duel_arena.tscn")
## Where the tests export copies to.
const EXPORT_DIR := "user://test_exports"
## A file where a folder would be, so that nothing can be written under it.
const NOT_A_FOLDER := "user://test_not_a_folder"
const BEAT := 250_000
const START := 5_000_000

var _replay_dir: String


func before_each() -> void:
	_replay_dir = Session.replay_dir
	forget_progress()
	forget_settings()
	forget_replays()
	_forget_exports()


func after_each() -> void:
	Session.replay_dir = _replay_dir
	forget_progress()
	forget_settings()
	forget_replays()
	_forget_exports()
	DirAccess.remove_absolute(NOT_A_FOLDER)


func _forget_exports() -> void:
	ReplaysMenu.export_dir = ""
	var dir := DirAccess.open(EXPORT_DIR)
	if dir == null:
		return
	for file in dir.get_files():
		DirAccess.remove_absolute(EXPORT_DIR.path_join(file))


func _recording(at: String, against: String = "Rizzle Dram") -> DuelRecording:
	var recording := DuelRecording.new()
	recording.recorded_at = at
	recording.sides[DuelRecording.PLAYER] = {"name": "You", "spells": ["spark"]}
	recording.sides[DuelRecording.OPPONENT] = {"name": against, "spells": ["spark"]}
	recording.events.append({"t": 0.0, "side": 0, "kind": int(DuelRecording.Kind.PREPARE), "spell": "spark"})
	recording.winner = DuelRecording.PLAYER
	recording.seconds = 10.0
	return recording


func _write(path: String, text: String) -> String:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return path


## Makes the file at `path` read-only, or writable again, in whichever way
## the system the tests run on has.
func _make_read_only(path: String, on: bool) -> void:
	FileAccess.set_read_only_attribute(path, on)
	var readable := FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_READ_GROUP | FileAccess.UNIX_READ_OTHER
	FileAccess.set_unix_permissions(path, readable if on else readable | FileAccess.UNIX_WRITE_OWNER)


## The two recordings most tests list: Rizzle Dram's, the newer, first.
func _two() -> Array[String]:
	var older := _recording("2026-09-27T10:00:00", "Mary Farwell").keep_in(Session.replay_dir)
	var newer := _recording("2026-09-28T21:30:05", "Rizzle Dram").keep_in(Session.replay_dir)
	return [newer, older]


# A name

func test_a_recording_has_no_name_until_it_is_given_one() -> void:
	var recording := _recording("2026-09-28T21:30:05")
	assert_eq(recording.given_name, "")
	assert_eq(recording.display_title(), recording.title())
	assert_false(recording.to_dict().has("given_name"), "one with no name is written as before names")


func test_a_name_is_kept_in_the_recordings_file() -> void:
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	var recording := DuelRecording.read(path)
	assert_eq(recording.set_given_name("  The comeback \n"), OK)
	assert_eq(recording.given_name, "The comeback", "on one line, without space around it")
	var read := DuelRecording.read(path)
	assert_eq(read.given_name, "The comeback")
	assert_eq(read.display_title(), "The comeback")
	assert_eq(read.title(), "Victory against Rizzle Dram", "and the rest of it is as it was")
	assert_eq(read.set_given_name(""), OK)
	assert_eq(DuelRecording.read(path).given_name, "")
	assert_eq(DuelRecording.read(path).display_title(), "Victory against Rizzle Dram", "no name gives it back its title")


func test_a_name_is_tidied() -> void:
	assert_eq(DuelRecording.tidy_name("a\nb\tc\r"), "a b c")
	assert_eq(DuelRecording.tidy_name("x".repeat(DuelRecording.MAX_NAME_LENGTH + 20)).length(), DuelRecording.MAX_NAME_LENGTH)
	var written := _recording("2026-09-28T21:30:05").to_dict()
	written["given_name"] = 5
	var read := DuelRecording.from_dict(written)
	assert_not_null(read, "a name that is not text does not spoil the recording")
	assert_eq(read.given_name, "")


func test_nothing_is_written_to_a_file_that_is_gone() -> void:
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	var recording := DuelRecording.read(path)
	DirAccess.remove_absolute(path)
	assert_eq(recording.set_given_name("Lost"), ERR_FILE_NOT_FOUND)
	assert_eq(recording.given_name, "", "nothing changed")
	assert_eq(recording.set_starred(true), ERR_FILE_NOT_FOUND)
	assert_false(recording.starred)
	assert_false(FileAccess.file_exists(path), "and it is not made again")
	assert_true("no longer there" in DuelRecording.what_stopped(ERR_FILE_NOT_FOUND))


func test_a_read_only_recording_is_neither_written_nor_deleted() -> void:
	allow_errors = true
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	var recording := DuelRecording.read(path)
	_make_read_only(path, true)
	if not DuelRecording.is_read_only(path):
		# The tests are let write to it all the same, as root is.
		_make_read_only(path, false)
		assert_true(FileAccess.file_exists(path))
		return
	assert_eq(recording.set_given_name("Mine"), ERR_FILE_NO_PERMISSION)
	assert_eq(recording.set_starred(true), ERR_FILE_NO_PERMISSION)
	assert_eq(DuelRecording.delete_at(path), ERR_FILE_NO_PERMISSION)
	assert_true(FileAccess.file_exists(path), "it is still there")
	assert_eq(DuelRecording.read(path).given_name, "", "as it was")
	assert_true("read-only" in DuelRecording.what_stopped(ERR_FILE_NO_PERMISSION))
	_make_read_only(path, false)
	assert_false(DuelRecording.is_read_only(path))


# Deleting

func test_deleting_a_recording_takes_what_was_left_beside_it_too() -> void:
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	# As a write that stopped part-way leaves. Were it left, it would be
	# taken up as the recording the next time they are listed.
	_write(path + KeptFile.WRITING, FileAccess.get_file_as_string(path))
	assert_eq(DuelRecording.delete_at(path), OK)
	assert_false(FileAccess.file_exists(path))
	assert_false(FileAccess.file_exists(path + KeptFile.WRITING))
	assert_eq(DuelRecording.paths_in(Session.replay_dir).size(), 0, "it does not come back")


func test_deleting_what_is_gone_says_so() -> void:
	assert_eq(DuelRecording.delete_at(Session.replay_dir.path_join("no_such_file.json")), ERR_FILE_NOT_FOUND)


# Exporting

func test_a_copy_is_exported_whole() -> void:
	DirAccess.make_dir_recursive_absolute(EXPORT_DIR)
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	var recording := DuelRecording.read(path)
	recording.set_given_name("The comeback")
	recording.set_starred(true)
	var to := EXPORT_DIR.path_join("comeback.json")
	assert_eq(DuelRecording.copy_file(path, to), OK)
	var copy := DuelRecording.read(to)
	assert_not_null(copy)
	if copy != null:
		assert_eq(copy.given_name, "The comeback", "its name goes with it")
		assert_true(copy.starred, "and its star")
		assert_eq(copy.title(), "Victory against Rizzle Dram")
	assert_false(FileAccess.file_exists(to + KeptFile.WRITING), "nothing is left beside it")
	assert_true(FileAccess.file_exists(path), "and the recording is still where it was")


func test_a_file_that_cannot_be_read_is_copied_as_it_is() -> void:
	DirAccess.make_dir_recursive_absolute(EXPORT_DIR)
	var path := _write(Session.replay_dir.path_join("2026-09-29T00-00-00_nonsense.json"), "nonsense")
	var to := EXPORT_DIR.path_join("nonsense.json")
	assert_eq(DuelRecording.copy_file(path, to), OK)
	assert_eq(FileAccess.get_file_as_string(to), "nonsense", "to be mended elsewhere")


func test_a_copy_is_not_written_over_the_recording_itself() -> void:
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	assert_eq(DuelRecording.copy_file(path, path), ERR_ALREADY_IN_USE)
	assert_eq(DuelRecording.copy_file(path, ProjectSettings.globalize_path(path)), ERR_ALREADY_IN_USE, "however its place is written")
	assert_not_null(DuelRecording.read(path))


func test_a_failed_export_leaves_nothing_beside_it() -> void:
	allow_errors = true
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	# A folder where the copy was to go: the copy is written, and cannot take
	# its place.
	var to := EXPORT_DIR.path_join("folder.json")
	_write(to.path_join("inside.txt"), "in the way")
	var error := DuelRecording.copy_file(path, to)
	var left := FileAccess.file_exists(to + KeptFile.WRITING)
	DirAccess.remove_absolute(to + KeptFile.WRITING)
	DirAccess.remove_absolute(to.path_join("inside.txt"))
	DirAccess.remove_absolute(to)
	assert_ne(error, OK)
	assert_false(left, "nothing recovers it there")
	assert_not_null(DuelRecording.read(path), "and the recording is as it was")


func test_a_copy_that_cannot_be_written_says_so() -> void:
	allow_errors = true
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	_write(NOT_A_FOLDER, "in the way")
	var to := NOT_A_FOLDER.path_join("copy.json")
	var error := DuelRecording.copy_file(path, to)
	assert_ne(error, OK)
	assert_false("no longer there" in DuelRecording.what_stopped(error), "it is the folder that is wrong, not the recording")
	assert_eq(DuelRecording.copy_file(Session.replay_dir.path_join("no_such_file.json"), EXPORT_DIR.path_join("x.json")), ERR_FILE_NOT_FOUND)


func test_a_recording_that_cannot_be_read_is_not_blamed_on_the_folder() -> void:
	allow_errors = true
	DirAccess.make_dir_recursive_absolute(EXPORT_DIR)
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	var readable := FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER | FileAccess.UNIX_READ_GROUP | FileAccess.UNIX_READ_OTHER
	FileAccess.set_unix_permissions(path, 0)
	if FileAccess.open(path, FileAccess.READ) != null:
		# Windows has no such permission, and root reads the file all the same.
		FileAccess.set_unix_permissions(path, readable)
		assert_true(FileAccess.file_exists(path))
		return
	var to := EXPORT_DIR.path_join("copy.json")
	var error := DuelRecording.copy_file(path, to)
	FileAccess.set_unix_permissions(path, readable)
	assert_eq(error, ERR_FILE_CANT_READ)
	assert_false("folder" in DuelRecording.what_stopped(error), DuelRecording.what_stopped(error))
	assert_false(FileAccess.file_exists(to), "nothing is written")


func test_what_stopped_it_is_said_in_a_sentence() -> void:
	for error in [ERR_FILE_NOT_FOUND, ERR_FILE_BAD_PATH, ERR_FILE_NO_PERMISSION, ERR_FILE_CANT_OPEN, ERR_CANT_CREATE, ERR_FILE_CANT_WRITE, ERR_ALREADY_IN_USE, ERR_FILE_CANT_READ, FAILED]:
		var said := DuelRecording.what_stopped(error)
		assert_false(said.is_empty(), error_string(error))
		assert_true(said.ends_with("."), said)
	assert_true("disk may be full" in DuelRecording.what_stopped(ERR_FILE_CANT_WRITE))
	assert_false("folder" in DuelRecording.what_stopped(ERR_FILE_CANT_READ), "a recording that cannot be read is not the folder's fault")


func test_what_stopped_a_delete_is_not_a_full_disk() -> void:
	for error in [ERR_FILE_NOT_FOUND, ERR_FILE_NO_PERMISSION, FAILED, ERR_BUSY]:
		var said := DuelRecording.what_stopped_deleting(error)
		assert_true(said.ends_with("."), said)
		assert_false("disk" in said, said)
	assert_true("read-only" in DuelRecording.what_stopped_deleting(ERR_FILE_NO_PERMISSION))
	assert_true("in use" in DuelRecording.what_stopped_deleting(FAILED), "what the system would not remove")


# A duel that could not be kept

func test_a_duel_that_could_not_be_kept_says_why() -> void:
	allow_errors = true
	_write(NOT_A_FOLDER, "in the way")
	var recording := _recording("2026-09-28T21:30:05")
	assert_eq(recording.keep_in(NOT_A_FOLDER.path_join("replays")), "")
	assert_ne(recording.keep_error, OK)
	var said := recording.keep_or_say_why(NOT_A_FOLDER.path_join("replays"))
	assert_true(said.begins_with("This duel could not be recorded"), said)
	assert_true(said.ends_with(DuelRecording.what_stopped(recording.keep_error)), said)
	assert_eq(recording.keep_or_say_why(Session.replay_dir), "", "kept, there is nothing to say")
	assert_eq(recording.keep_error, OK)
	assert_eq(DuelRecording.all_in(Session.replay_dir).size(), 1)


func test_a_duel_is_not_recorded_over_one_left_under_its_writing_name() -> void:
	var stem := Session.replay_dir.path_join("2026-09-28T21-30-05_rizzle_dram")
	# A recording written whole that never took its own name, as a game that
	# stopped while it wrote it leaves. It is taken up when the recordings are
	# listed.
	var left := _recording("2026-09-28T21:30:05")
	left.given_name = "Left behind"
	_write(stem + ".json" + KeptFile.WRITING, JSON.stringify(left.to_dict()))
	var recording := _recording("2026-09-28T21:30:05")
	var path := recording.keep_in(Session.replay_dir)
	assert_eq(path, stem + "_2.json", "the new one takes another name")
	assert_eq(recording.keep_error, OK)
	var kept := DuelRecording.read(stem + ".json")
	assert_not_null(kept, "the one left is taken up whole")
	if kept != null:
		assert_eq(kept.given_name, "Left behind", "and is not written over")
	assert_eq(DuelRecording.all_in(Session.replay_dir).size(), 2)


func test_a_duel_in_the_arena_that_could_not_be_recorded_says_so() -> void:
	allow_errors = true
	_write(NOT_A_FOLDER, "in the way")
	Session.replay_dir = NOT_A_FOLDER.path_join("replays")
	Session.spell_ids = [&"spark"]
	var arena: Node = add_managed(ARENA.instantiate())
	arena.duel.set_process(false)
	arena.overlay.confirm.pressed.emit()
	arena.npc.halt()
	arena.duel.opponent.health = 1.0
	var spark := SpellLibrary.find(&"spark")
	arena.duel.player.chi = 100.0
	arena.player_circle.prepare(spark)
	for stroke in spark.strokes:
		arena.player_circle.strike(stroke.rune, stroke.position, START + stroke.tick * BEAT)
	Session.replay_dir = _replay_dir
	assert_true(arena.duel.is_over())
	var body: String = arena.overlay.body.text
	assert_true("This duel could not be recorded" in body, body)
	assert_ne(arena.unrecorded, "")


func test_a_duel_that_was_recorded_says_nothing_of_it() -> void:
	Session.spell_ids = [&"spark"]
	var arena: Node = add_managed(ARENA.instantiate())
	arena.duel.set_process(false)
	arena.overlay.confirm.pressed.emit()
	arena.npc.halt()
	arena.duel.opponent.health = 1.0
	var spark := SpellLibrary.find(&"spark")
	arena.duel.player.chi = 100.0
	arena.player_circle.prepare(spark)
	for stroke in spark.strokes:
		arena.player_circle.strike(stroke.rune, stroke.position, START + stroke.tick * BEAT)
	assert_true(arena.duel.is_over())
	assert_false("could not be recorded" in arena.overlay.body.text)
	assert_eq(DuelRecording.all_in(Session.replay_dir).size(), 1)


# In the menu

func test_with_nothing_recorded_there_is_nothing_to_manage() -> void:
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	for button: Button in [menu.rename_button, menu.export_button, menu.delete_button, menu.star_button, menu.watch_button]:
		assert_true(button.disabled, button.name)
	menu._on_delete_pressed()
	assert_false(menu.confirming.visible, "nothing is asked")
	menu._on_rename_pressed()
	assert_false(menu.naming.visible)
	assert_false(menu.prepare_export())


func test_renaming_in_the_replays_menu() -> void:
	_two()
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	menu.select(1)
	assert_false(menu.rename_button.disabled)
	menu._on_rename_pressed()
	assert_true(menu.naming.visible, "a field to write the name in")
	assert_false(menu.manage.visible, "in place of the buttons")
	assert_eq(menu.name_edit.text, "")
	assert_eq(menu.name_edit.placeholder_text, "Victory against Mary Farwell")
	menu.name_edit.text = "Close one"
	menu._on_name_submitted(menu.name_edit.text)
	assert_false(menu.naming.visible)
	assert_true(menu.manage.visible)
	assert_eq(menu.selected, 1, "it is still where it was")
	assert_eq(menu.heading.text, "Close one")
	assert_true(menu.subtitle.text.begins_with("Victory against Mary Farwell · "), menu.subtitle.text)
	assert_eq((menu.list.get_child(1) as Button).text, "Close one   —   10 s")

	# Another time the menu is opened, it still has its name.
	var again: Node = add_managed(REPLAYS_MENU.instantiate())
	assert_eq((again.list.get_child(1) as Button).text, "Close one   —   10 s")
	again.select(1)
	again._on_rename_pressed()
	assert_eq(again.name_edit.text, "Close one")
	again.name_edit.text = "   "
	again._on_keep_name_pressed()
	assert_eq(again.heading.text, "Victory against Mary Farwell", "an empty name gives it back its title")


func test_choosing_another_puts_the_name_away_unkept() -> void:
	_two()
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	menu._on_rename_pressed()
	menu.name_edit.text = "Not this"
	menu.select(1)
	assert_false(menu.naming.visible)
	menu._on_keep_name_pressed()
	assert_eq(menu.recordings[0].given_name, "", "nothing was named")
	assert_eq(menu.recordings[1].given_name, "")
	menu._on_rename_pressed()
	menu._on_cancel_name_pressed()
	assert_false(menu.naming.visible)
	assert_eq(menu.recordings[1].given_name, "")


func test_a_name_that_cannot_be_kept_says_why() -> void:
	var paths := _two()
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	DirAccess.remove_absolute(paths[0])
	menu._on_rename_pressed()
	menu.name_edit.text = "Gone"
	menu._on_keep_name_pressed()
	assert_true(menu.NAME_NOT_KEPT in menu.explanation.text, menu.explanation.text)
	assert_true("no longer there" in menu.explanation.text, "and why")
	assert_eq(menu.recordings[0].given_name, "")
	assert_eq(menu.heading.text, "Victory against Rizzle Dram")
	assert_false(FileAccess.file_exists(paths[0]), "no file is made for it")


func test_delete_asks_first() -> void:
	var paths := _two()
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	menu._on_delete_pressed()
	assert_true(menu.confirming.visible)
	assert_false(menu.manage.visible)
	assert_true(menu.cancel_delete_button.has_focus(), "a stray Enter keeps it")
	assert_true("Victory against Rizzle Dram" in menu.question.text, menu.question.text)
	assert_true(FileAccess.file_exists(paths[0]), "nothing is deleted yet")
	menu._on_cancel_delete_pressed()
	assert_false(menu.confirming.visible)
	assert_true(menu.delete_button.has_focus(), "focus goes back to Delete")
	assert_true(FileAccess.file_exists(paths[0]), "nor once it is kept")
	assert_eq(menu.list.get_child_count(), 2)
	menu._on_delete_confirmed()
	assert_true(FileAccess.file_exists(paths[0]), "what was not asked is not done")


func test_deleting_in_the_replays_menu() -> void:
	var paths := _two()
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	menu._on_delete_pressed()
	menu._on_delete_confirmed()
	assert_false(FileAccess.file_exists(paths[0]))
	assert_true(FileAccess.file_exists(paths[1]))
	assert_eq(menu.list.get_child_count(), 1)
	assert_eq(menu.selected, 0)
	assert_eq(menu.heading.text, "Victory against Mary Farwell", "the next is shown")
	assert_true(menu.DELETED % ["Victory against Rizzle Dram"] in menu.explanation.text, menu.explanation.text)
	assert_false(menu.confirming.visible)
	assert_true(menu.delete_button.has_focus(), "focus is not lost with the question")
	menu._on_delete_confirmed()
	assert_eq(menu.list.get_child_count(), 1, "once asked, once deleted")


func test_deleting_the_last_leaves_nothing_chosen() -> void:
	_recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	menu._on_delete_pressed()
	menu._on_delete_confirmed()
	assert_eq(menu.list.get_child_count(), 0)
	assert_eq(menu.selected, -1)
	assert_eq(menu.heading.text, "")
	assert_true(menu.explanation.text.begins_with(menu.NONE_YET), menu.explanation.text)
	for button: Button in [menu.rename_button, menu.export_button, menu.delete_button, menu.star_button, menu.watch_button]:
		assert_true(button.disabled, button.name)
	assert_true((menu.get_node("Back") as Button).has_focus(), "with nothing left, focus goes to Back")


func test_a_file_that_cannot_be_read_can_be_deleted_but_not_named() -> void:
	var path := _write(Session.replay_dir.path_join("2026-09-29T00-00-00_nonsense.json"), "nonsense")
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	assert_eq(menu.heading.text, menu.UNREADABLE_HEADING)
	assert_true(menu.rename_button.disabled)
	assert_false(menu.export_button.disabled)
	assert_false(menu.delete_button.disabled)
	menu._on_rename_pressed()
	assert_false(menu.naming.visible)
	menu._on_delete_pressed()
	assert_true("2026-09-29T00-00-00_nonsense.json" in menu.question.text)
	menu._on_delete_confirmed()
	assert_false(FileAccess.file_exists(path))
	assert_eq(menu.unreadable, 0)
	assert_eq(menu.list.get_child_count(), 0)
	assert_false("could not be read" in menu.explanation.text)


func test_deleting_one_already_gone_takes_it_off_the_list() -> void:
	var paths := _two()
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	DirAccess.remove_absolute(paths[0])
	menu._on_delete_pressed()
	menu._on_delete_confirmed()
	assert_true(menu.ALREADY_GONE in menu.explanation.text, menu.explanation.text)
	assert_eq(menu.list.get_child_count(), 1)


func test_a_read_only_recording_is_not_deleted_from_the_menu() -> void:
	allow_errors = true
	var path := _recording("2026-09-28T21:30:05").keep_in(Session.replay_dir)
	_make_read_only(path, true)
	if not DuelRecording.is_read_only(path):
		_make_read_only(path, false)
		assert_true(FileAccess.file_exists(path))
		return
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	menu._on_delete_pressed()
	menu._on_delete_confirmed()
	var said: String = menu.explanation.text
	var focused_on_delete: bool = menu.delete_button.has_focus()
	_make_read_only(path, false)
	assert_true(focused_on_delete, "focus goes back to Delete")
	assert_true(menu.NOT_DELETED in said, said)
	assert_true("read-only" in said, "and why")
	assert_true(FileAccess.file_exists(path))
	assert_eq(menu.list.get_child_count(), 1)


func test_exporting_from_the_replays_menu() -> void:
	_two()
	DirAccess.make_dir_recursive_absolute(EXPORT_DIR)
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	assert_true(menu.prepare_export())
	assert_eq(menu.export_dialog.file_mode, FileDialog.FILE_MODE_SAVE_FILE)
	assert_eq(menu.export_dialog.current_file, "2026-09-28T21-30-05_rizzle_dram.json", "under the name it is kept under")
	menu.recordings[0].set_given_name("Close one")
	assert_true(menu.prepare_export())
	assert_eq(menu.export_dialog.current_file, "Close one.json", "or the name it was given")
	var to := ProjectSettings.globalize_path(EXPORT_DIR).path_join("copy.json")
	menu.export_to(to)
	assert_true(FileAccess.file_exists(to))
	assert_true(menu.EXPORTED % [to] in menu.explanation.text, menu.explanation.text)
	assert_eq(ReplaysMenu.export_dir, ProjectSettings.globalize_path(EXPORT_DIR), "the next is offered there")


func test_an_export_that_cannot_be_written_says_so() -> void:
	allow_errors = true
	_two()
	_write(NOT_A_FOLDER, "in the way")
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	menu.export_to(ProjectSettings.globalize_path(NOT_A_FOLDER).path_join("copy.json"))
	assert_true(menu.NOT_EXPORTED in menu.explanation.text, menu.explanation.text)
	assert_eq(ReplaysMenu.export_dir, "")


func test_the_new_buttons_sound_as_watch() -> void:
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	var tone: int = menu.watch_button.get_meta(MenuTones.TONE_META)
	for button: Button in [menu.rename_button, menu.export_button, menu.delete_button, menu.keep_name_button, menu.cancel_name_button, menu.confirm_delete_button, menu.cancel_delete_button]:
		assert_eq(button.get_meta(MenuTones.TONE_META), tone, button.name)
