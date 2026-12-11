extends Transitionable
## The duels that have been recorded: the starred ones first, then the
## rest, each the newest first, and after them any file that could not be
## read. Choose one to watch it, or to star it.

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
## Said when a star could not be written to the recording's file.
const STAR_NOT_KEPT := "The star could not be kept: the recording's file could not be written."
## How an entry that cannot be played is dimmed.
const DIMMED := Color(1, 1, 1, 0.6)

const MenuTones := preload("res://magiteknician/menus/menu_tones.gd")

@onready var explanation: Label = %Explanation
@onready var list: VBoxContainer = %List
@onready var heading: Label = %Title
@onready var subtitle: Label = %Subtitle
@onready var brought: Label = %Brought
@onready var changes: Label = %Changes
@onready var watch_button: Button = %Watch
@onready var star_button: Button = %Star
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
	# Star sits beside Watch, and shares its tone.
	_tones = MenuTones.give(self, [[watch_button, star_button], $Back])
	_fill_list()
	watch_button.disabled = true
	star_button.disabled = true
	star_button.text = STAR_TEXT
	heading.text = ""
	subtitle.text = ""
	brought.text = ""
	changes.text = ""
	changes.hide()
	if list.get_child_count() > 0:
		select(0)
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
	var text := "%s   —   %d s" % [recording.title(), roundi(recording.seconds)]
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
	(list.get_child(index) as Button).set_pressed_no_signal(true)
	if index >= recordings.size():
		_show_unreadable(unreadable_files[index - recordings.size()])
		return
	var recording := recordings[index]
	heading.text = recording.title()
	subtitle.text = recording.subtitle()
	brought.text = "%s brought %s.\n%s brought %s." % [
		recording.name_of(DuelRecording.PLAYER), _spell_names(recording, DuelRecording.PLAYER),
		recording.name_of(DuelRecording.OPPONENT), _spell_names(recording, DuelRecording.OPPONENT),
	]
	# Beside the version it was fought in: which of its spells have changed
	# since, and are played as they are now. Or, for one that cannot be
	# played at all, why not.
	var problems := recording.problems()
	if problems.is_empty():
		changes.text = recording.spell_changes()
	else:
		changes.text = "It cannot be watched. %s" % [" ".join(problems)]
	changes.visible = not changes.text.is_empty()
	watch_button.disabled = not problems.is_empty()
	# One that cannot be watched can still be starred, and kept.
	star_button.disabled = false
	star_button.text = UNSTAR_TEXT if recording.starred else STAR_TEXT


func _show_unreadable(file: Dictionary) -> void:
	heading.text = UNREADABLE_HEADING
	subtitle.text = str(file["path"]).get_file()
	brought.text = ""
	changes.text = str(file["why"])
	changes.show()
	watch_button.disabled = true
	star_button.disabled = true
	star_button.text = STAR_TEXT


## Puts the starred recordings first, each part the newest first, so one
## whose star is taken away goes back among the rest by its age.
func _order() -> void:
	# Files are named by when the duel was fought, as in DuelRecording.paths_in.
	recordings.sort_custom(func (a: DuelRecording, b: DuelRecording) -> bool: return a.kept_at > b.kept_at)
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
	if recording.set_starred(not recording.starred) != OK:
		explanation.text = "%s %s" % [explanation_text(), STAR_NOT_KEPT]
		return
	explanation.text = explanation_text()
	_order()
	_fill_list()
	select(recordings.find(recording))
	# Starred, it has gone up the list, and unstarred down it, maybe out
	# of sight. The list is laid out when it can be, and then followed.
	_bring_into_view.call_deferred(selected)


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
