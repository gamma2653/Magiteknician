extends Node2D
## The options: which cursor to play with, which colours the runes are,
## how loud the game is and each kind of sound in it, how closely the keys
## are read, whether the game is on the whole screen, how forgiving the
## timing of a cast is, and which keys they are: those of the runes and of
## a cast on one page, and on another those that choose a spell, which can
## be buttons of the mouse.
##
## A choice takes hold as it is made, and is kept. There is nothing to
## confirm. The cursor in the player's hand is the preview of the one,
## and a rune's chime, sounded as the slider is let go, of another.

## What is sounded to say how loud the game now is: the lowest of the
## runes' chimes.
const SAMPLE := preload("res://magiteknician/assets/audio/runes/analog_chime/C2.ogg")

const MenuTones := preload("res://magiteknician/menus/menu_tones.gd")

const RING_NOTE := "A ring that aims with its centre while there is a rune to strike, and a drop of sap the rest of the time."
const BRUSH_NOTE := "The brush the game began with. It aims with the tip of its bristles."
const PRECISE_NOTE := "Reads the keys %d times a second while there is a rune to strike. A fast cast is judged fairly, and the machine works harder."
const FRAME_NOTE := "Reads the keys once a frame. It is easy on the machine, and a fast cast is judged as less steady than it was."
const PAINTED_NOTE := "The runes as they were painted. Two are green and two are blue."
const DISTINCT_NOTE := "Seven colours that can be told apart by an eye that does not see red, or green, or blue."
const TUNED_NOTE := "As the game was tuned."
const WIDER_NOTE := "Every timing window is %d%% wider."
const NARROWER_NOTE := "Every timing window is %d%% narrower."
const VERSUS_NOTE := "Versus is always judged at %s."
const PRESS_A_KEY := "Press a key"
const KEYS_NOTE := "Press a key's button and then the key it is to be. A key that is in use changes places with it. Escape leaves it as it was."
const SPELL_KEYS_NOTE := "Press a spell's button, then a key or a button of the mouse. One in use changes places with it. Escape leaves it as it was."
## The button of a key in the list. Nine rows of them, the row of pages,
## the note and the button under it all have to fit on the card.
const KEY_BUTTON_SIZE := Vector2(150, 30)

var going_back = false
## The action a key is being chosen for, or "" if none is.
var choosing_for: StringName = &""
## Whether the keys that choose a spell are shown, in place of the others.
var showing_spells: bool = false

@onready var ring: Button = %Ring
@onready var brush: Button = %Brush
@onready var cursor_note: Label = %CursorNote
@onready var painted: Button = %Painted
@onready var distinct: Button = %Distinct
@onready var palette_note: Label = %PaletteNote
@onready var volume: HSlider = %Volume
@onready var volume_text: Label = %VolumeText
@onready var sample: AudioStreamPlayer = %Sample
@onready var sounds_row: HBoxContainer = %SoundsRow
@onready var precise: CheckButton = %Precise
@onready var timing_note: Label = %TimingNote
@onready var full_screen: CheckButton = %FullScreen
@onready var easy: Button = %Easy
@onready var normal: Button = %Normal
@onready var hard: Button = %Hard
@onready var difficulty_note: Label = %DifficultyNote
@onready var keys: GridContainer = %Keys
@onready var spell_keys: GridContainer = %SpellKeys
@onready var rune_page: Button = %RunePage
@onready var spell_page: Button = %SpellPage
@onready var keys_note: Label = %KeysNote
@onready var reset_keys: Button = %ResetKeys

## The slider of each kind of sound, the text beside it, and what is
## sounded to say how loud it now is, by the kind (one of Settings.Sound).
var sound_sliders: Dictionary[int, HSlider] = {}
var sound_texts: Dictionary[int, Label] = {}
var sound_samples: Dictionary[int, AudioStreamPlayer] = {}
## The button of each difficulty, by the difficulty.
var difficulty_buttons: Dictionary[CastTuning.Difficulty, Button] = {}

var _is_dragging: bool = false
# The kinds of sound whose sliders are being dragged.
var _dragging_sounds: Dictionary[int, bool] = {}
var _key_buttons: Dictionary[StringName, Button] = {}


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var cursors := ButtonGroup.new()
	ring.button_group = cursors
	brush.button_group = cursors
	brush.icon = Loader.RESOURCES["img"]["cursor"]["brush"]
	ring.icon = _picture_of_the_ring(brush.icon.get_size())
	ring.pressed.connect(Settings.choose_cursor.bind(Settings.Cursor.DRAWN))
	brush.pressed.connect(Settings.choose_cursor.bind(Settings.Cursor.BRUSH))

	var palettes := ButtonGroup.new()
	painted.button_group = palettes
	distinct.button_group = palettes
	painted.icon = RunePalette.swatches(RunePalette.Choice.PAINTED)
	distinct.icon = RunePalette.swatches(RunePalette.Choice.DISTINCT)
	painted.pressed.connect(Settings.choose_palette.bind(RunePalette.Choice.PAINTED))
	distinct.pressed.connect(Settings.choose_palette.bind(RunePalette.Choice.DISTINCT))

	sample.stream = SAMPLE
	volume.value_changed.connect(_on_volume_changed)
	volume.drag_started.connect(func (): _is_dragging = true)
	volume.drag_ended.connect(_on_volume_let_go)
	for kind in Settings.Sound.values():
		_add_sound_slider(kind)
	precise.toggled.connect(Settings.choose_precise_timing)
	full_screen.toggled.connect(Settings.choose_full_screen)

	difficulty_buttons = {
		CastTuning.Difficulty.EASY: easy,
		CastTuning.Difficulty.NORMAL: normal,
		CastTuning.Difficulty.HARD: hard,
	}
	var difficulties := ButtonGroup.new()
	for which in difficulty_buttons:
		var button: Button = difficulty_buttons[which]
		button.button_group = difficulties
		button.pressed.connect(Settings.choose_difficulty.bind(which))

	for action in KeyBindings.REBINDABLE:
		# The spells have a page of their own: the card has room for nine
		# keys, and not for eighteen.
		var grid := spell_keys if KeyBindings.is_spell(action) else keys
		var label := Label.new()
		label.text = KeyBindings.label_of(action)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(label)
		var button := Button.new()
		button.custom_minimum_size = KEY_BUTTON_SIZE
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(choose_key_for.bind(action))
		grid.add_child(button)
		_key_buttons[action] = button
	var pages := ButtonGroup.new()
	rune_page.button_group = pages
	spell_page.button_group = pages
	rune_page.pressed.connect(show_page.bind(false))
	spell_page.pressed.connect(show_page.bind(true))
	reset_keys.pressed.connect(_on_reset_keys_pressed)

	# Down the card on the left, a tone a row, and then down the keys on
	# the right. The buttons of a row share its tone, and so do the keys,
	# with the two that turn their pages. The difficulties share the tone
	# of how closely the keys are read: both are of the timing.
	MenuTones.give(self, [
		[ring, brush], [painted, distinct], [precise, easy, normal, hard], full_screen,
		[rune_page, spell_page] + _key_buttons.values(), reset_keys, $ButtonManager/Back,
	])

	Settings.changed.connect(_show_choices)
	_show_choices()
	$FadeTransition.end_transition()


## The ring in the middle of a picture of `size`, which is the size of
## the picture beside it, so that the two buttons line up.
func _picture_of_the_ring(size: Vector2i) -> ImageTexture:
	var reticle := CursorArt.reticle()
	size = size.max(reticle.get_size())
	var image := Image.create_empty(size.x, size.y, false, reticle.get_format())
	image.blit_rect(reticle, Rect2i(Vector2i.ZERO, reticle.get_size()), (size - reticle.get_size()) / 2)
	return ImageTexture.create_from_image(image)


## A slider, and the text beside it, for the kind of sound `kind`, and a
## player that sounds that kind through its bus.
func _add_sound_slider(kind: int) -> void:
	var label := Label.new()
	label.text = Settings.SOUND_NAMES[kind].capitalize()
	label.add_theme_font_size_override("font_size", 14)
	sounds_row.add_child(label)

	var slider := HSlider.new()
	slider.max_value = volume.max_value
	slider.step = volume.step
	slider.custom_minimum_size = Vector2(0, 24)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = slider.max_value
	slider.value_changed.connect(_on_sound_volume_changed.bind(kind))
	slider.drag_started.connect(func (): _dragging_sounds[kind] = true)
	slider.drag_ended.connect(_on_sound_volume_let_go.bind(kind))
	sounds_row.add_child(slider)
	sound_sliders[kind] = slider

	var text := Label.new()
	text.custom_minimum_size = Vector2(44, 0)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	text.add_theme_font_size_override("font_size", 14)
	sounds_row.add_child(text)
	sound_texts[kind] = text

	var player := AudioStreamPlayer.new()
	player.stream = _sample_of(kind)
	player.bus = Settings.SOUND_BUSES[kind]
	add_child(player)
	sound_samples[kind] = player


## What is sounded to say how loud `kind` now is: a rune's chime, a blow
## landing, or the highest of the menus' tones.
func _sample_of(kind: int) -> AudioStream:
	if kind == Settings.Sound.SPELLS:
		return SpellSounds.stream(SpellSounds.BLOW)
	if kind == Settings.Sound.MENUS:
		return Loader.RESOURCES["sound"]["common_menu_map"]["opt1"]
	return SAMPLE


## What is said under the difficulties of `which`: how much wider or
## narrower its windows are, and that versus is judged at Normal.
static func difficulty_note_of(which: CastTuning.Difficulty) -> String:
	var share: float = CastTuning.DIFFICULTY_TIMING.get(which, 1.0)
	var said := TUNED_NOTE
	if share > 1.0 and not is_equal_approx(share, 1.0):
		said = WIDER_NOTE % [roundi((share - 1.0) * 100.0)]
	elif share < 1.0 and not is_equal_approx(share, 1.0):
		said = NARROWER_NOTE % [roundi((1.0 - share) * 100.0)]
	return "%s %s" % [said, VERSUS_NOTE % [CastTuning.difficulty_name(CastTuning.Difficulty.NORMAL)]]


## How loud `how_loud`, from 0 to 1, is said beside a slider.
static func _loudness_text(how_loud: float) -> String:
	return "Off" if how_loud <= 0.0 else "%d%%" % [roundi(how_loud * 100.0)]


func key_button_of(action: StringName) -> Button:
	return _key_buttons.get(action)


func _show_choices() -> void:
	var is_brush := Settings.cursor == Settings.Cursor.BRUSH
	brush.set_pressed_no_signal(is_brush)
	ring.set_pressed_no_signal(not is_brush)
	cursor_note.text = BRUSH_NOTE if is_brush else RING_NOTE
	var is_distinct := Settings.palette == RunePalette.Choice.DISTINCT
	distinct.set_pressed_no_signal(is_distinct)
	painted.set_pressed_no_signal(not is_distinct)
	palette_note.text = DISTINCT_NOTE if is_distinct else PAINTED_NOTE
	volume.set_value_no_signal(Settings.volume * volume.max_value)
	volume_text.text = _loudness_text(Settings.volume)
	for kind in sound_sliders:
		var how_loud: float = Settings.sound_volumes.get(kind, Settings.DEFAULT_VOLUME)
		sound_sliders[kind].set_value_no_signal(how_loud * sound_sliders[kind].max_value)
		sound_texts[kind].text = _loudness_text(how_loud)
	precise.set_pressed_no_signal(Settings.precise_timing)
	timing_note.text = PRECISE_NOTE % [StrokePace.QUICK_PER_SECOND] if Settings.precise_timing else FRAME_NOTE
	full_screen.set_pressed_no_signal(Settings.full_screen)
	for which in difficulty_buttons:
		difficulty_buttons[which].set_pressed_no_signal(which == Settings.difficulty)
	difficulty_note.text = difficulty_note_of(Settings.difficulty)
	keys.visible = not showing_spells
	spell_keys.visible = showing_spells
	rune_page.set_pressed_no_signal(not showing_spells)
	spell_page.set_pressed_no_signal(showing_spells)
	for action in _key_buttons:
		_key_buttons[action].text = PRESS_A_KEY if action == choosing_for else KeyBindings.name_of(Settings.keys[action])
	reset_keys.disabled = KeyBindings.are_as_they_came(Settings.keys)


func _on_volume_changed(value: float) -> void:
	# A slider that is being dragged changes many times a second. What it
	# comes to rest on is what is kept.
	Settings.choose_volume(value / volume.max_value, not _is_dragging)
	if not _is_dragging:
		sample.play()


func _on_volume_let_go(_changed: bool) -> void:
	_is_dragging = false
	Settings.keep()
	sample.play()


func _on_sound_volume_changed(value: float, kind: int) -> void:
	# As with the volume of everything, what a dragged slider comes to rest
	# on is what is kept, and heard.
	var dragging: bool = _dragging_sounds.get(kind, false)
	Settings.choose_sound_volume(kind, value / sound_sliders[kind].max_value, not dragging)
	if not dragging:
		sound_samples[kind].play()


func _on_sound_volume_let_go(_changed: bool, kind: int) -> void:
	_dragging_sounds[kind] = false
	Settings.keep()
	sound_samples[kind].play()


## Shows the keys that choose a spell if `spells`, and otherwise those of
## the runes and of a cast. A key that was waited for is no longer.
func show_page(spells: bool) -> void:
	showing_spells = spells
	choosing_for = &""
	keys_note.text = _note()
	_show_choices()


# What is said under the keys of the page that is shown.
func _note() -> String:
	return SPELL_KEYS_NOTE if showing_spells else KEYS_NOTE


## Waits for a key, to have it do `action`, and shows its page.
func choose_key_for(action: StringName) -> void:
	choosing_for = action
	showing_spells = KeyBindings.is_spell(action)
	keys_note.text = _note()
	_show_choices()


## Takes `binding`, a key or a button of the mouse as KeyBindings writes
## them, as what was pressed while a key was waited for. One that cannot be
## had is refused, and the note says why.
func take_key(binding: int) -> void:
	if choosing_for.is_empty():
		return
	var action := choosing_for
	choosing_for = &""
	if binding != KeyBindings.CANCEL:
		var refused := KeyBindings.refusal(action, binding, Settings.keys)
		if refused.is_empty():
			Settings.choose_key(action, binding)
		else:
			keys_note.text = refused
	_show_choices()


# Stops waiting for a key, and leaves it as it was.
func _stop_choosing() -> void:
	choosing_for = &""
	keys_note.text = _note()
	_show_choices()


func _input(event: InputEvent) -> void:
	if choosing_for.is_empty() or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey:
		take_key(int((event as InputEventKey).physical_keycode))
	elif event is InputEventMouseButton:
		var button := int((event as InputEventMouseButton).button_index)
		if button == MOUSE_BUTTON_LEFT:
			# The left button is how everything else is done. A click leaves
			# the key as it was and goes on to what it was on, so that another
			# key's button, or Back, answers to it.
			_stop_choosing()
			return
		take_key(KeyBindings.mouse(button))
	else:
		return
	get_viewport().set_input_as_handled()


func _on_reset_keys_pressed() -> void:
	choosing_for = &""
	keys_note.text = _note()
	Settings.reset_keys()
	_show_choices()


func _on_fade_transition_timeout() -> void:
	if going_back:
		going_back = false
		get_tree().change_scene_to_packed(Loader.LEVELS["menu"]["main_menu"].call())


func _on_back_pressed() -> void:
	# Pressed again from the keyboard while the menu fades out, it would
	# start the fade over. It is going already.
	if going_back:
		return
	choosing_for = &""
	Settings.keep()
	$FadeTransition.start_transition()
	going_back = true
