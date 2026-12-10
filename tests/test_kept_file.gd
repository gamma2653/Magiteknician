extends TestCase
## KeptFile: a file written whole or not at all, and one that cannot be
## read put aside.

const PATH := "user://test_kept_file.json"


func before_each() -> void:
	_forget()


func after_each() -> void:
	_forget()


func _forget() -> void:
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + KeptFile.WRITING)
	DirAccess.remove_absolute(PATH + KeptFile.UNREADABLE)


func test_a_file_is_written() -> void:
	assert_eq(KeptFile.write(PATH, "first"), OK)
	assert_eq(FileAccess.get_file_as_string(PATH), "first")
	assert_eq(KeptFile.write(PATH, "second"), OK)
	assert_eq(FileAccess.get_file_as_string(PATH), "second", "in place of what was there")
	assert_false(FileAccess.file_exists(PATH + KeptFile.WRITING), "and nothing is left beside it")


func test_a_file_that_cannot_be_written_leaves_the_one_that_was_there() -> void:
	allow_errors = true
	assert_eq(KeptFile.write(PATH, "kept"), OK)
	# Something is in the way of the file that is written first.
	DirAccess.make_dir_absolute(PATH + KeptFile.WRITING)
	assert_ne(KeptFile.write(PATH, "lost"), OK, "it says that it could not")
	assert_eq(FileAccess.get_file_as_string(PATH), "kept", "and what was there is as it was")


func test_a_file_that_cannot_be_read_is_put_aside() -> void:
	KeptFile.write(PATH, "{ mended badly")
	assert_eq(KeptFile.set_aside(PATH), PATH + KeptFile.UNREADABLE)
	assert_false(FileAccess.file_exists(PATH), "so that what is written next does not write over it")
	assert_eq(FileAccess.get_file_as_string(PATH + KeptFile.UNREADABLE), "{ mended badly")
	KeptFile.write(PATH, "{ mended badly again")
	assert_eq(KeptFile.set_aside(PATH), PATH + KeptFile.UNREADABLE)
	assert_eq(FileAccess.get_file_as_string(PATH + KeptFile.UNREADABLE), "{ mended badly again", "in place of the one put aside before")


func _write_beside(text: String) -> void:
	var file := FileAccess.open(PATH + KeptFile.WRITING, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_a_file_written_whole_but_not_put_in_place_is_taken_up() -> void:
	# The old file was removed to make way, and the new one never moved in.
	_write_beside("whole")
	KeptFile.recover(PATH)
	assert_eq(FileAccess.get_file_as_string(PATH), "whole")
	assert_false(FileAccess.file_exists(PATH + KeptFile.WRITING), "and nothing is left beside it")


func test_what_was_left_beside_a_file_in_place_is_not_taken_up() -> void:
	assert_eq(KeptFile.write(PATH, "kept"), OK)
	# A write that stopped part-way.
	_write_beside("par")
	KeptFile.recover(PATH)
	assert_eq(FileAccess.get_file_as_string(PATH), "kept")
	assert_eq(KeptFile.write(PATH, "next"), OK)
	assert_eq(FileAccess.get_file_as_string(PATH), "next", "and the next write replaces what was left")
	assert_false(FileAccess.file_exists(PATH + KeptFile.WRITING))


func test_nothing_is_taken_up_where_there_is_nothing() -> void:
	KeptFile.recover(PATH)
	assert_false(FileAccess.file_exists(PATH))


func test_nothing_is_put_aside_where_there_is_nothing() -> void:
	assert_eq(KeptFile.set_aside(PATH), "")
	assert_false(FileAccess.file_exists(PATH + KeptFile.UNREADABLE))
