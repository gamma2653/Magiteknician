class_name KeptFile
extends RefCounted
## The writing of a file the player would not want to lose: the options,
## the progress through the campaign, the best drills in the practice
## range, and the recordings of duels.
##
## A file opened to be written is emptied there and then. A game that
## stopped while it wrote one, because it was closed, it crashed, the
## machine lost its power or the disk was full, would leave the file half
## written or empty, and all that was in it would be lost the next time it
## was read. So what is to be kept is written to a file of its own first,
## and takes the old one's place only once all of it is there.
##
## A file that cannot be read is put aside rather than written over, so
## that it can still be mended in a text editor.
##
## Read such a file only after recover(): on some systems the old file is
## removed before the new one takes its place, and a game that stopped
## between the two left only the new one, under its writing name.

## Added to the name of a file while it is being written.
const WRITING := ".writing"
## Added to the name of a file that could not be read, when it is put aside.
const UNREADABLE := ".unreadable"


## Writes `text` to the file at `path`, all of it or none of it. If it
## cannot all be written, the file at `path` is left as it was, and the
## error is returned.
static func write(path: String, text: String) -> Error:
	return write_bytes(path, text.to_utf8_buffer())


## Writes `bytes` to the file at `path`, as write() writes text: all of
## them or none of them. A copy of a file is written so.
static func write_bytes(path: String, bytes: PackedByteArray) -> Error:
	var writing := path + WRITING
	var file := FileAccess.open(writing, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var is_whole := file.store_buffer(bytes)
	var error := file.get_error()
	file.close()
	if error == OK and not is_whole:
		error = ERR_FILE_CANT_WRITE
	if error == OK:
		error = DirAccess.rename_absolute(writing, path)
		if error != OK and not FileAccess.file_exists(path):
			# The old file was removed and the new one could not be moved in.
			# What was written is whole, and the only copy: recover() takes it up.
			return error
	if error != OK:
		DirAccess.remove_absolute(writing)
	return error


## Takes up a file that was written whole but never took the place of the
## one at `path`, because that one was removed first and the game stopped,
## or the move failed, before it could. It is taken up only when there is
## nothing at `path`: beside a file that is there, it is what was left of a
## write that stopped part-way, and the next write replaces it. One taken
## up that is not whole cannot be read, and is put aside as any other.
static func recover(path: String) -> void:
	var writing := path + WRITING
	if FileAccess.file_exists(path) or not FileAccess.file_exists(writing):
		return
	DirAccess.rename_absolute(writing, path)


## Puts the file at `path`, which could not be read, aside: it is renamed
## to `path` followed by UNREADABLE, in place of any that was put there
## before, so that what is written at `path` next does not write over it.
## Returns where it was put, or "" if there was nothing to put aside or it
## could not be moved.
static func set_aside(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var aside := path + UNREADABLE
	if FileAccess.file_exists(aside):
		DirAccess.remove_absolute(aside)
	if DirAccess.rename_absolute(path, aside) != OK:
		return ""
	return aside
