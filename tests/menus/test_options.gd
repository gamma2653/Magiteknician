extends TestCase
## The options menu.

const OPTIONS := preload("res://magiteknician/menus/options.tscn")


func before_each() -> void:
	forget_settings()
	GameCursor.point()


func after_each() -> void:
	forget_settings()
	GameCursor.point()


func _open() -> Node:
	return add_managed(OPTIONS.instantiate())


func test_the_options_offer_both_cursors() -> void:
	var options := _open()
	assert_eq(options.ring.text, "Ring")
	assert_eq(options.brush.text, "Brush")
	assert_not_null(options.ring.icon, "with a picture of each")
	assert_eq(options.brush.icon, Loader.RESOURCES["img"]["cursor"]["brush"])
	assert_eq(options.ring.icon.get_size(), options.brush.icon.get_size(), "of one size, so that they line up")
	var ring: Image = options.ring.icon.get_image()
	var middle: Vector2i = ring.get_size() / 2
	assert_gt(ring.get_pixelv(middle).a, 0.9, "the ring's dot is in the middle of its picture")
	assert_almost_eq(ring.get_pixel(0, 0).a, 0.0, 0.001)


func test_the_options_open_on_what_is_chosen() -> void:
	var options := _open()
	assert_true(options.ring.button_pressed)
	assert_false(options.brush.button_pressed)
	assert_eq(options.cursor_note.text, options.RING_NOTE)
	remove_child(options)
	options.free()

	Settings.choose_cursor(Settings.Cursor.BRUSH)
	options = _open()
	assert_true(options.brush.button_pressed)
	assert_false(options.ring.button_pressed)
	assert_eq(options.cursor_note.text, options.BRUSH_NOTE)


func test_choosing_the_brush_changes_the_cursor_and_is_kept() -> void:
	var options := _open()
	options.brush.pressed.emit()
	assert_eq(Settings.cursor, Settings.Cursor.BRUSH)
	assert_eq(GameCursor.picture(), Loader.RESOURCES["img"]["cursor"]["brush"], "there and then")
	assert_true(options.brush.button_pressed)
	assert_false(options.ring.button_pressed)
	assert_eq(options.cursor_note.text, options.BRUSH_NOTE)
	Settings.reset()
	Settings.read()
	assert_eq(Settings.cursor, Settings.Cursor.BRUSH, "and it is on disk")


func test_the_ring_can_be_chosen_again() -> void:
	Settings.choose_cursor(Settings.Cursor.BRUSH)
	var options := _open()
	options.ring.pressed.emit()
	assert_eq(Settings.cursor, Settings.Cursor.DRAWN)
	assert_false(GameCursor.is_brush())
	assert_true(options.ring.button_pressed)
	assert_eq(options.cursor_note.text, options.RING_NOTE)


func test_one_cursor_is_always_chosen() -> void:
	var options := _open()
	assert_not_null(options.ring.button_group)
	assert_eq(options.ring.button_group, options.brush.button_group)
	assert_false(options.ring.button_group.allow_unpress)
	# Pressing the one that is chosen leaves it chosen.
	options.ring.pressed.emit()
	assert_true(options.ring.button_pressed)
	assert_eq(Settings.cursor, Settings.Cursor.DRAWN)


func test_a_menu_that_has_closed_stops_listening() -> void:
	var options := _open()
	remove_child(options)
	options.free()
	Settings.choose_cursor(Settings.Cursor.BRUSH)
	assert_eq(Settings.cursor, Settings.Cursor.BRUSH)


# How loud

func test_the_slider_is_where_the_volume_is() -> void:
	var options := _open()
	assert_almost_eq(options.volume.value, 100.0)
	assert_eq(options.volume_text.text, "100%")
	remove_child(options)
	options.free()

	Settings.choose_volume(0.35)
	options = _open()
	assert_almost_eq(options.volume.value, 35.0)
	assert_eq(options.volume_text.text, "35%")


func test_moving_the_slider_changes_how_loud_the_game_is() -> void:
	var options := _open()
	options.volume.value = 60.0
	assert_almost_eq(Settings.volume, 0.6)
	assert_eq(options.volume_text.text, "60%")
	var bus := AudioServer.get_bus_index(Settings.BUS)
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), linear_to_db(0.36), 0.001)
	Settings.reset()
	Settings.read()
	assert_almost_eq(Settings.volume, 0.6, 1e-6, "a slider moved by the keys is kept as it moves")


func test_a_slider_being_dragged_is_kept_when_it_is_let_go() -> void:
	var options := _open()
	options.volume.drag_started.emit()
	options.volume.value = 80.0
	options.volume.value = 45.0
	assert_almost_eq(Settings.volume, 0.45)
	assert_false(FileAccess.file_exists(Settings.path))
	assert_false(options.sample.playing, "and it is quiet while it is dragged")
	options.volume.drag_ended.emit(true)
	assert_true(FileAccess.file_exists(Settings.path))
	Settings.reset()
	Settings.read()
	assert_almost_eq(Settings.volume, 0.45)


func test_letting_the_slider_go_sounds_a_chime() -> void:
	var options := _open()
	assert_eq(options.sample.stream, options.SAMPLE)
	options.volume.drag_started.emit()
	options.volume.value = 50.0
	options.volume.drag_ended.emit(true)
	assert_true(options.sample.playing)


func test_the_slider_goes_all_the_way_down() -> void:
	var options := _open()
	options.volume.value = 0.0
	assert_almost_eq(Settings.volume, 0.0)
	assert_eq(options.volume_text.text, "Off")
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(Settings.BUS)))


func test_going_back_keeps_what_was_not_yet_kept() -> void:
	var options := _open()
	options.volume.drag_started.emit()
	options.volume.value = 25.0
	options._on_back_pressed()
	Settings.reset()
	Settings.read()
	assert_almost_eq(Settings.volume, 0.25)


func test_choosing_a_cursor_leaves_the_volume_alone() -> void:
	Settings.choose_volume(0.7)
	var options := _open()
	options.brush.pressed.emit()
	assert_almost_eq(Settings.volume, 0.7)
	assert_almost_eq(options.volume.value, 70.0)


# How closely the keys are read

func test_the_switch_is_where_the_option_is() -> void:
	var options := _open()
	assert_true(options.precise.button_pressed)
	assert_eq(options.timing_note.text, options.PRECISE_NOTE % [StrokePace.QUICK_PER_SECOND])
	assert_true("500" in options.timing_note.text, "it says how often")
	remove_child(options)
	options.free()

	Settings.choose_precise_timing(false)
	options = _open()
	assert_false(options.precise.button_pressed)
	assert_eq(options.timing_note.text, options.FRAME_NOTE)


func test_the_switch_changes_how_closely_the_keys_are_read_and_is_kept() -> void:
	var options := _open()
	options.precise.button_pressed = false
	assert_false(Settings.precise_timing)
	assert_eq(options.timing_note.text, options.FRAME_NOTE)
	Settings.reset()
	Settings.read()
	assert_false(Settings.precise_timing)
	options.precise.button_pressed = true
	assert_true(Settings.precise_timing)


# The window

func test_the_window_switch_is_where_the_option_is() -> void:
	var options := _open()
	assert_false(options.full_screen.button_pressed)
	remove_child(options)
	options.free()

	Settings.choose_full_screen(true)
	options = _open()
	assert_true(options.full_screen.button_pressed)


func test_the_window_switch_changes_the_option_and_is_kept() -> void:
	var options := _open()
	options.full_screen.button_pressed = true
	assert_true(Settings.full_screen)
	Settings.reset()
	Settings.read()
	assert_true(Settings.full_screen)
	options.full_screen.button_pressed = false
	assert_false(Settings.full_screen)


# How forgiving the timing is

func test_the_difficulty_buttons_are_where_the_option_is() -> void:
	var options := _open()
	assert_true(options.normal.button_pressed)
	assert_false(options.easy.button_pressed)
	assert_false(options.hard.button_pressed)
	assert_eq(options.difficulty_note.text, options.difficulty_note_of(CastTuning.Difficulty.NORMAL))
	remove_child(options)
	options.free()

	Settings.choose_difficulty(CastTuning.Difficulty.HARD)
	options = _open()
	assert_true(options.hard.button_pressed)
	assert_false(options.normal.button_pressed)
	assert_true("30% narrower" in options.difficulty_note.text)


func test_choosing_a_difficulty_changes_it_and_it_is_kept() -> void:
	var options := _open()
	options.easy.pressed.emit()
	assert_eq(Settings.difficulty, CastTuning.Difficulty.EASY)
	assert_true(options.easy.button_pressed)
	assert_false(options.normal.button_pressed)
	assert_true("50% wider" in options.difficulty_note.text)
	Settings.reset()
	Settings.read()
	assert_eq(Settings.difficulty, CastTuning.Difficulty.EASY, "and it is on disk")


func test_one_difficulty_is_always_chosen() -> void:
	var options := _open()
	assert_not_null(options.easy.button_group)
	assert_eq(options.easy.button_group, options.normal.button_group)
	assert_eq(options.hard.button_group, options.normal.button_group)
	assert_false(options.normal.button_group.allow_unpress)
	options.normal.pressed.emit()
	assert_true(options.normal.button_pressed)
	assert_eq(Settings.difficulty, CastTuning.Difficulty.NORMAL)


func test_every_difficulty_says_that_versus_is_judged_at_normal() -> void:
	var options := _open()
	assert_eq(options.difficulty_note_of(CastTuning.Difficulty.NORMAL), "As the game was tuned. Versus is always judged at Normal.")
	for which in CastTuning.Difficulty.values():
		assert_true("Versus is always judged at Normal." in options.difficulty_note_of(which))


func test_the_card_is_clear_of_back_at_the_longest_difficulty_note() -> void:
	var options := _open()
	var longest: int = CastTuning.Difficulty.NORMAL
	for which in CastTuning.Difficulty.values():
		if options.difficulty_note_of(which).length() > options.difficulty_note_of(longest).length():
			longest = which
	Settings.choose_difficulty(longest as CastTuning.Difficulty)
	assert_eq(options.difficulty_note.text, options.difficulty_note_of(longest))
	await get_tree().process_frame
	await get_tree().process_frame
	var back_top: float = options.get_node("ButtonManager/Back").get_global_rect().position.y
	assert_lt(options.get_node("Card").get_global_rect().end.y, back_top - 4.0, "the card is clear of the button under it")


func test_the_options_menu_itself_keeps_the_usual_pace() -> void:
	_open()
	assert_false(StrokePace.is_quick, "there is nothing in it to time")


func test_back_goes_back() -> void:
	var options := _open()
	options._on_back_pressed()
	assert_true(options.going_back)


func test_back_pressed_again_while_the_menu_fades_out_changes_nothing() -> void:
	var options := _open()
	options._on_back_pressed()
	var timer: Timer = options.get_node("FadeTransition/FadeTimer")
	await get_tree().create_timer(0.2).timeout
	var left := timer.time_left
	options._on_back_pressed()
	assert_almost_eq(timer.time_left, left, 0.01, "the fade goes on, and is not begun again")
	assert_true(options.going_back)
