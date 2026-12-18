extends Transitionable
## The duels that have been recorded: the starred ones first, then the
## rest, each the newest first, and after them any file that could not be
## read. Choose one to watch it, to star it, to give it a name, to export a
## copy of it, or to delete it.

const NONE_YET := "No duel has been recorded yet. Every duel you finish is, against an NPC or against another player."
## Said when there are files among the recordings, but none can be read.
const NONE_READABLE := "No recording here can be read."
## What begins the entry of a starred recording in the list.
const STARRED := "Starred · "
## What begins the entry of a recording that can be read but not played.
const CANNOT_BE_WATCHED := "Cannot be watched · "
## What begins the entry of a file that cannot be read as a recording.
const CANNOT_BE_READ := "Cannot be read · "
## The heading shown for a file that cannot be read.
const UNREADABLE_HEADING := "This file cannot be read"
const STAR_TEXT := "Star"
const UNSTAR_TEXT := "Unstar"
## Said when a star could not be written to the recording's file. Why
## follows it.
const STAR_NOT_KEPT := "The star could not be kept."
## Said when a name could not be written to the recording's file.
const NAME_NOT_KEPT := "The name could not be kept."
## Said when a file could not be deleted.
const NOT_DELETED := "It could not be deleted."
## Said when a copy could not be exported.
const NOT_EXPORTED := "It could not be exported."
## Said once a recording has been deleted, with what it was listed as.
const DELETED := "“%s” has been deleted."
## Said when what was to be deleted was no longer there.
const ALREADY_GONE := "Its file was no longer there, so there was nothing to delete."
## Said once a copy has been exported, with where it went.
const EXPORTED := "A copy has been written to %s."
## What is asked before a recording is deleted.
const DELETE_QUESTION := "Delete “%s”? It cannot be undone."
const EXPORT_TITLE := "Export a copy of the recording"
const EXPORT_SIZE := Vector2i(820, 520)
## How an entry that cannot be played is dimmed.
const DIMMED := Color(1, 1, 1, 0.6)

const MenuTones := preload("res://magiteknician/menus/menu_tones.gd")

## Where the last copy was exported to, so that the next is offered there.
static var export_dir: String = ""

@onready var explanation: Label = %Explanation
@onready var list: VBoxContainer = %List
@onready var heading: Label = %Title
@onready var subtitle: Label = %Subtitle
@onready var brought: Label = %Brought
@onready var changes: Label = %Changes
@onready var watch_button: Button = %Watch
@onready var star_button: Button = %Star
@onready var manage: HBoxContainer = %Manage
@onready var rename_button: Button = %Rename
@onready var export_button: Button = %Export
@onready var delete_button: Button = %Delete
@onready var naming: HBoxContainer = %Naming
@onready var name_edit: LineEdit = %NameEdit
@onready var keep_name_button: Button = %KeepName
@onready var cancel_name_button: Button = %CancelName
@onready var confirming: HBoxContainer = %Confirming
@onready var question: Label = %Question
@onready var confirm_delete_button: Button = %ConfirmDelete
@onready var cancel_delete_button: Button = %CancelDelete
@onready var fade: ColorRect = $FadeTransition
@onready var scroll: ScrollContainer = $Recordings

## The recordings that can be read, in the order they are listed.
var recordings: Array[DuelRecording] = []
## How many files among the recordings could not be read as one.
var unreadable: int = 0
## Those files, listed after the recordings: each a dictionary with
## "path" and "why".
var unreadable_files: Array[Dictionary] = []
var selected: int = -1
## Where a copy of the entry shown is exported to, as the player chooses.
var export_dialog: FileDialog
var _group := ButtonGroup.new()
var _destination: String = ""
var _tones: Node


func _ready() -> void:
	# A file that cannot be read is listed too, last, and says why.
	for path in DuelRecording.paths_in(Session.replay_dir):
		var recording := DuelRecording.read(path)
		if recording == null:
			var why := DuelRecording.why_unreadable(path)
			if why.is_empty():
				why = DuelRecording.DAMAGED
			unreadable_files.append({"path": path, "why": why})
		else:
			recordings.append(recording)
	unreadable = unreadable_files.size()
	_order()
	explanation.text = explanation_text()
	# Everything done to the recording shown sits beside Watch, and shares
	# its tone.
	_tones = MenuTones.give(self, [
		[watch_button, star_button, rename_button, export_button, delete_button,
			keep_name_button, cancel_name_button, confirm_delete_button, cancel_delete_button],
		$Back,
	])
	_make_export_dialog()
	_fill_list()
	if list.get_child_count() > 0:
		select(0)
	else:
		_show_nothing()
	fade.end_transition()


## What is said above the list: how many duels are kept, and how many
## files could not be read, if any.
func explanation_text() -> String:
	var parts: PackedStringArray = []
	if not recordings.is_empty():
		parts.append("The last %d duels are kept, and every one you star." % [DuelRecording.KEEP])
	elif unreadable == 0:
		parts.append(NONE_YET)
	else:
		parts.append(NONE_READABLE)
	if unreadable == 1:
		parts.append("One file there could not be read. It is listed last, and says why.")
	elif unreadable > 1:
		parts.append("%d files there could not be read. They are listed last, and each says why." % [unreadable])
	return " ".join(parts)


## What the entry at `index` in the list says.
func entry_text(index: int) -> String:
	if index >= recordings.size():
		return CANNOT_BE_READ + str(unreadable_files[index - recordings.size()]["path"]).get_file()
	var recording := recordings[index]
	var text := "%s   —   %d s" % [recording.display_title(), roundi(recording.seconds)]
	if not recording.problems().is_empty():
		text = CANNOT_BE_WATCHED + text
	if recording.starred:
		text = STARRED + text
	return text


## Shows the entry at `index` in the panel on the right.
func select(index: int) -> void:
	if index < 0 or index >= list.get_child_count():
		return
	selected = index
	_put_away()
	(list.get_child(index) as Button).set_pressed_no_signal(true)
	if index >= recordings.size():
		_show_unreadable(unreadable_files[index - recordings.size()])
		return
	var recording := recordings[index]
	heading.text = recording.display_title()
	# A recording with a name of its own still says what it was.
	subtitle.text = recording.subtitle()
	if not recording.given_name.is_empty():
		subtitle.text = "%s · %s" % [recording.title(), subtitle.text]
	brought.text = "%s brought %s.\n%s brought %s." % [
		recording.name_of(DuelRecording.PLAYER), _spell_names(recording, DuelRecording.PLAYER),
		recording.name_of(DuelRecording.OPPONENT), _spell_names(recording, DuelRecording.OPPONENT),
	]
	# Beside the version it was fought in: which of its spells have changed
	# since, and whether each is played as it was or as it is now. Or, for
	# one that cannot be played at all, why not.
	var problems := recording.problems()
	if problems.is_empty():
		changes.text = recording.spell_changes()
	else:
		changes.text = "It cannot be watched. %s" % [" ".join(problems)]
	changes.visible = not changes.text.is_empty()
	watch_button.disabled = not problems.is_empty()
	# One that cannot be watched can still be starred, named, exported and
	# deleted.
	star_button.disabled = false
	star_button.text = UNSTAR_TEXT if recording.starred else STAR_TEXT
	rename_button.disabled = false
	export_button.disabled = false
	delete_button.disabled = false


func _show_unreadable(file: Dictionary) -> void:
	heading.text = UNREADABLE_HEADING
	subtitle.text = str(file["path"]).get_file()
	brought.text = ""
	changes.text = str(file["why"])
	changes.show()
	watch_button.disabled = true
	star_button.disabled = true
	star_button.text = STAR_TEXT
	# What cannot be read cannot be given a name, but it can be copied out to
	# be mended, or thrown away.
	rename_button.disabled = true
	export_button.disabled = false
	delete_button.disabled = false


## Shows that nothing is chosen, as when there is nothing to choose.
func _show_nothing() -> void:
	selected = -1
	_put_away()
	heading.text = ""
	subtitle.text = ""
	brought.text = ""
	changes.text = ""
	changes.hide()
	watch_button.disabled = true
	star_button.disabled = true
	star_button.text = STAR_TEXT
	rename_button.disabled = true
	export_button.disabled = true
	delete_button.disabled = true


## Puts away the field a name is written in and the question asked before
## deleting, and brings back the buttons they stand in for.
func _put_away() -> void:
	naming.hide()
	confirming.hide()
	manage.show()


## Says `message` after what is said of the list, in place of what was
## said last.
func _say(message: String) -> void:
	explanation.text = "%s %s" % [explanation_text(), message]


## Puts the starred recordings first, each part the newest first, so one
## whose star is taken away goes back among the rest by its age.
func _order() -> void:
	# Files are named by when the duel was fought, and ordered as
	# DuelRecording.paths_in orders them: as text, a tenth copy of the same
	# second would come after the ninth.
	recordings.sort_custom(func (a: DuelRecording, b: DuelRecording) -> bool: return DuelRecording.kept_later(a.kept_at, b.kept_at))
	var ordered: Array[DuelRecording] = []
	for recording in recordings:
		if recording.starred:
			ordered.append(recording)
	for recording in recordings:
		if not recording.starred:
			ordered.append(recording)
	recordings = ordered


## Makes the list afresh from the recordings and the unreadable files.
func _fill_list() -> void:
	for old: Node in list.get_children():
		(old as Button).button_group = null
		list.remove_child(old)
		old.queue_free()
	for i in recordings.size() + unreadable_files.size():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = _group
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 40)
		button.clip_text = true
		button.text = entry_text(i)
		if i >= recordings.size():
			button.tooltip_text = str(unreadable_files[i - recordings.size()]["why"])
			button.modulate = DIMMED
		elif not recordings[i].problems().is_empty():
			button.tooltip_text = " ".join(recordings[i].problems())
			button.modulate = DIMMED
		button.pressed.connect(select.bind(i))
		list.add_child(button)
	# Choosing a recording is choosing what Watch will show.
	MenuTones.give_like(_tones, list.get_children(), watch_button)


func _spell_names(recording: DuelRecording, side: int) -> String:
	var names: PackedStringArray = []
	for spell in recording.duelist(side).spellbook.spells:
		names.append(spell.display_name)
	return ", ".join(names) if not names.is_empty() else "nothing"


## True if an entry of the list is chosen.
func _is_chosen() -> bool:
	return selected >= 0 and selected < recordings.size() + unreadable_files.size()


## Where the entry at `index` is kept.
func _path_of(index: int) -> String:
	if index < recordings.size():
		return recordings[index].kept_at
	return str(unreadable_files[index - recordings.size()]["path"])


## What the entry at `index` is called: what a recording is listed as, or
## the name of a file that cannot be read.
func _label_of(index: int) -> String:
	if index < recordings.size():
		return recordings[index].display_title()
	return _path_of(index).get_file()


func _on_watch_pressed() -> void:
	if selected < 0 or selected >= recordings.size():
		return
	Session.replay = recordings[selected]
	_go_to(Session.REPLAY_ARENA_SCENE)


## Stars the selected recording, or takes its star away, and keeps that
## in its file. The list is put in order again, on the same recording.
func _on_star_pressed() -> void:
	if selected < 0 or selected >= recordings.size():
		return
	var recording := recordings[selected]
	var error := recording.set_starred(not recording.starred)
	if error != OK:
		_say("%s %s" % [STAR_NOT_KEPT, DuelRecording.what_stopped(error)])
		return
	explanation.text = explanation_text()
	_order()
	_fill_list()
	select(recordings.find(recording))
	# Starred, it has gone up the list, and unstarred down it, maybe out
	# of sight. The list is laid out when it can be, and then followed.
	_bring_into_view.call_deferred(selected)


# Naming

## Puts a field for a name in place of the buttons, with the recording's
## name in it, if it has one.
func _on_rename_pressed() -> void:
	if selected < 0 or selected >= recordings.size():
		return
	_put_away()
	var recording := recordings[selected]
	name_edit.text = recording.given_name
	# Left empty, it is listed by its title, as it was.
	name_edit.placeholder_text = recording.title()
	manage.hide()
	naming.show()
	name_edit.grab_focus()
	name_edit.select_all()


func _on_name_submitted(_text: String) -> void:
	_on_keep_name_pressed()


## Gives the selected recording the name written, and keeps it in its
## file. An empty name gives it back its title.
func _on_keep_name_pressed() -> void:
	if not naming.visible or selected < 0 or selected >= recordings.size():
		return
	var recording := recordings[selected]
	var error := recording.set_given_name(name_edit.text)
	_put_away()
	if error != OK:
		_say("%s %s" % [NAME_NOT_KEPT, DuelRecording.what_stopped(error)])
		rename_button.grab_focus()
		return
	explanation.text = explanation_text()
	# Its place in the list is by its age and its star, and neither changed.
	var index := selected
	_fill_list()
	select(index)
	rename_button.grab_focus()


func _on_cancel_name_pressed() -> void:
	_put_away()
	rename_button.grab_focus()


# Deleting

## Asks whether to delete the entry shown. Nothing is deleted until the
## player says so.
func _on_delete_pressed() -> void:
	if not _is_chosen():
		return
	_put_away()
	question.text = DELETE_QUESTION % [_label_of(selected)]
	manage.hide()
	confirming.show()
	# Keeping it is what a stray press of Enter does.
	cancel_delete_button.grab_focus()


func _on_cancel_delete_pressed() -> void:
	_put_away()
	delete_button.grab_focus()


## Deletes the entry shown, once the player has said to, and takes it off
## the list. One whose file was already gone is taken off it too.
func _on_delete_confirmed() -> void:
	if not confirming.visible or not _is_chosen():
		return
	_put_away()
	var label := _label_of(selected)
	var error := DuelRecording.delete_at(_path_of(selected))
	if error != OK and error != ERR_FILE_NOT_FOUND:
		_say("%s %s" % [NOT_DELETED, DuelRecording.what_stopped_deleting(error)])
		# The question, and the button that had focus, have been put away.
		delete_button.grab_focus()
		return
	_forget(selected)
	_say(ALREADY_GONE if error == ERR_FILE_NOT_FOUND else DELETED % [label])
	_focus_after_delete()


## Gives focus to Delete again, for the entry now shown, or to Back when
## nothing is left to delete. The button that had it was put away with the
## question.
func _focus_after_delete() -> void:
	if delete_button.disabled:
		($Back as Button).grab_focus()
	else:
		delete_button.grab_focus()


## Takes the entry at `index` off the list, and shows the one that takes
## its place, if any.
func _forget(index: int) -> void:
	if index < recordings.size():
		recordings.remove_at(index)
	else:
		unreadable_files.remove_at(index - recordings.size())
		unreadable = unreadable_files.size()
	_fill_list()
	if list.get_child_count() == 0:
		_show_nothing()
		return
	select(mini(index, list.get_child_count() - 1))
	_bring_into_view.call_deferred(selected)


# Exporting

func _make_export_dialog() -> void:
	export_dialog = FileDialog.new()
	export_dialog.name = "ExportDialog"
	export_dialog.title = EXPORT_TITLE
	export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	export_dialog.filters = PackedStringArray(["*.json ; Recordings"])
	export_dialog.ok_button_text = "Export"
	export_dialog.file_selected.connect(export_to)
	add_child(export_dialog)


## Sets the dialog up to export the entry shown: in the folder the last
## copy went to, or else the player's documents, under the name it is kept
## under, or the name it was given. Returns false if nothing is chosen.
func prepare_export() -> bool:
	if not _is_chosen():
		return false
	_put_away()
	export_dialog.current_dir = _export_folder()
	export_dialog.current_file = _export_name(selected)
	return true


func _on_export_pressed() -> void:
	if prepare_export():
		export_dialog.popup_centered(EXPORT_SIZE)


## Writes a copy of the entry shown to `path`, whole or not at all, and
## says where it went, or why it could not.
func export_to(path: String) -> void:
	if not _is_chosen():
		return
	var error := DuelRecording.copy_file(_path_of(selected), path)
	if error != OK:
		_say("%s %s" % [NOT_EXPORTED, DuelRecording.what_stopped(error)])
		return
	# The dialog goes about the whole file system, and is given a folder of it.
	export_dir = ProjectSettings.globalize_path(path.get_base_dir())
	_say(EXPORTED % [ProjectSettings.globalize_path(path)])


## The folder a copy is first offered to be exported to.
static func _export_folder() -> String:
	for folder: String in [export_dir, OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)]:
		if folder.is_absolute_path() and DirAccess.dir_exists_absolute(folder):
			return folder
	return OS.get_user_data_dir()


## The name a copy of the entry at `index` is first offered under.
func _export_name(index: int) -> String:
	if index < recordings.size() and not recordings[index].given_name.is_empty():
		var named := recordings[index].given_name.validate_filename().strip_edges()
		if not named.is_empty():
			return named + ".json"
	return _path_of(index).get_file()


## Scrolls the list to the entry at `index`, if it is still the one chosen.
func _bring_into_view(index: int) -> void:
	if index != selected or index < 0 or index >= list.get_child_count():
		return
	scroll.ensure_control_visible(list.get_child(index) as Control)


func _on_back_pressed() -> void:
	_go_to(Session.MAIN_MENU_SCENE)


func _go_to(scene_path: String) -> void:
	if not _destination.is_empty():
		return
	_destination = scene_path
	fade.start_transition()


func _on_fade_transition_timeout() -> void:
	# The same signal fires when the fade that opens the scene ends.
	if not _destination.is_empty():
		get_tree().change_scene_to_file(_destination)
