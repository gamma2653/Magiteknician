extends TestCase
## The volume of each kind of sound: the runes' chimes, the spells
## landing and the menus' tones, each under the volume of everything.

const OPTIONS := preload("res://magiteknician/menus/options.tscn")
const MENU_PLAYER := preload("res://magiteknician/menus/menu_audio_player.tscn")


func before_each() -> void:
	forget_settings()


func after_each() -> void:
	forget_settings()


func _bus(kind: int) -> int:
	return AudioServer.get_bus_index(Settings.SOUND_BUSES[kind])


func _write(text: String) -> void:
	var file := FileAccess.open(Settings.path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _on_disk() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(Settings.path))


func _open() -> Node:
	return add_managed(OPTIONS.instantiate())


# The buses

func test_each_kind_of_sound_has_a_bus_of_its_own_that_goes_into_everything() -> void:
	var buses := {}
	for kind in Settings.Sound.values():
		var bus := _bus(kind)
		assert_gt(bus, 0, "%s has a bus, and it is not the master" % [Settings.SOUND_NAMES[kind]])
		assert_eq(AudioServer.get_bus_send(bus), Settings.BUS)
		buses[bus] = true
	assert_eq(buses.size(), Settings.Sound.size())


func test_making_the_buses_again_makes_no_more() -> void:
	var count := AudioServer.bus_count
	Settings.make_buses()
	assert_eq(AudioServer.bus_count, count)


func test_every_kind_of_sound_has_a_name_of_its_own() -> void:
	var names := {}
	for kind in Settings.Sound.values():
		assert_true(Settings.SOUND_NAMES.has(kind))
		assert_true(Settings.SOUND_BUSES.has(kind))
		names[Settings.SOUND_NAMES[kind]] = true
	assert_eq(names.size(), Settings.Sound.size())


# How loud each is

func test_the_game_comes_with_every_kind_as_loud_as_it_was_made() -> void:
	for kind in Settings.Sound.values():
		assert_almost_eq(Settings.sound_volumes[kind], 1.0)
		assert_almost_eq(AudioServer.get_bus_volume_db(_bus(kind)), 0.0, 0.001)
		assert_false(AudioServer.is_bus_mute(_bus(kind)))


func test_a_kind_of_sound_is_heard_at_once_and_kept() -> void:
	Settings.choose_sound_volume(Settings.Sound.SPELLS, 0.5)
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.SPELLS], 0.5)
	assert_almost_eq(AudioServer.get_bus_volume_db(_bus(Settings.Sound.SPELLS)), linear_to_db(0.25), 0.001)
	assert_almost_eq(AudioServer.get_bus_volume_db(_bus(Settings.Sound.RUNES)), 0.0, 0.001, "the runes are as loud as they were")
	assert_almost_eq(Settings.volume, 1.0, 1e-6, "and so is everything")
	assert_almost_eq(_on_disk()["sound_volumes"]["spells"], 0.5)
	Settings.reset()
	assert_almost_eq(AudioServer.get_bus_volume_db(_bus(Settings.Sound.SPELLS)), 0.0, 0.001)
	assert_true(Settings.read())
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.SPELLS], 0.5)
	assert_almost_eq(AudioServer.get_bus_volume_db(_bus(Settings.Sound.SPELLS)), linear_to_db(0.25), 0.001, "and is heard again when it is read")


func test_no_volume_silences_that_kind_and_no_other() -> void:
	Settings.choose_sound_volume(Settings.Sound.MENUS, 0.0)
	assert_true(AudioServer.is_bus_mute(_bus(Settings.Sound.MENUS)))
	assert_false(AudioServer.is_bus_mute(_bus(Settings.Sound.RUNES)))
	assert_false(AudioServer.is_bus_mute(_bus(Settings.Sound.SPELLS)))
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index(Settings.BUS)))
	Settings.choose_sound_volume(Settings.Sound.MENUS, 0.05)
	assert_false(AudioServer.is_bus_mute(_bus(Settings.Sound.MENUS)))


func test_a_kind_is_kept_between_nothing_and_everything() -> void:
	Settings.choose_sound_volume(Settings.Sound.RUNES, 3.0)
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.RUNES], 1.0)
	Settings.choose_sound_volume(Settings.Sound.RUNES, -1.0)
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.RUNES], 0.0)


func test_a_kind_being_dragged_writes_nothing_until_it_is_let_go() -> void:
	Settings.choose_sound_volume(Settings.Sound.RUNES, 0.8, false)
	Settings.choose_sound_volume(Settings.Sound.RUNES, 0.4, false)
	assert_almost_eq(AudioServer.get_bus_volume_db(_bus(Settings.Sound.RUNES)), linear_to_db(0.16), 0.001, "it is heard as it goes")
	assert_false(FileAccess.file_exists(Settings.path))
	Settings.keep()
	assert_almost_eq(_on_disk()["sound_volumes"]["runes"], 0.4)


func test_choosing_what_a_kind_already_is_writes_nothing() -> void:
	Settings.choose_sound_volume(Settings.Sound.SPELLS, 1.0)
	assert_false(FileAccess.file_exists(Settings.path))


func test_a_change_to_a_kind_says_that_it_was_made() -> void:
	var heard := [0]
	var listen := func () -> void: heard[0] += 1
	Settings.changed.connect(listen)
	Settings.choose_sound_volume(Settings.Sound.MENUS, 0.4)
	Settings.choose_sound_volume(Settings.Sound.MENUS, 0.4)
	assert_eq(heard[0], 1)
	Settings.changed.disconnect(listen)


func test_a_kind_the_game_does_not_have_changes_nothing() -> void:
	Settings.choose_sound_volume(99, 0.2)
	assert_false(FileAccess.file_exists(Settings.path))
	for kind in Settings.Sound.values():
		assert_almost_eq(Settings.sound_volumes[kind], 1.0)


func test_a_file_from_before_there_were_kinds_of_sound_is_read() -> void:
	_write('{"version": 1, "volume": 0.5}')
	assert_true(Settings.read())
	assert_almost_eq(Settings.volume, 0.5)
	for kind in Settings.Sound.values():
		assert_almost_eq(Settings.sound_volumes[kind], 1.0)


func test_a_kind_that_cannot_be_understood_is_ignored() -> void:
	_write('{"version": 1, "cursor": "brush", "sound_volumes": {"runes": "loud", "spells": 0.25, "menus": 9, "music": 0.1}}')
	assert_true(Settings.read())
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.RUNES], 1.0, 1e-6, "and the runes are not silenced by a file that was mended badly")
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.SPELLS], 0.25)
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.MENUS], 1.0, 1e-6, "too much is as much as there is")
	assert_eq(Settings.cursor, Settings.Cursor.BRUSH, "the rest of the file is still read")
	_write('{"version": 1, "sound_volumes": [0.1, 0.2]}')
	assert_true(Settings.read())
	for kind in Settings.Sound.values():
		assert_almost_eq(Settings.sound_volumes[kind], 1.0)


func test_everything_and_each_kind_are_kept_together() -> void:
	Settings.choose_volume(0.7)
	Settings.choose_sound_volume(Settings.Sound.RUNES, 0.3)
	assert_almost_eq(_on_disk()["volume"], 0.7)
	assert_almost_eq(_on_disk()["sound_volumes"]["runes"], 0.3)
	assert_almost_eq(_on_disk()["sound_volumes"]["spells"], 1.0)


# Where each sound goes

func test_every_rune_chimes_through_the_runes_bus() -> void:
	for type in Rune.Type.values():
		var rune := Rune.create(type)
		add_managed(rune)
		assert_eq(rune.audio_player.bus, Settings.SOUND_BUSES[Settings.Sound.RUNES])


func test_every_voice_of_a_spell_sounds_through_the_spells_bus() -> void:
	var voice := SpellVoice.new()
	add_managed(voice)
	assert_eq(voice.get_child_count(), SpellVoice.VOICES)
	for player: AudioStreamPlayer in voice.get_children():
		assert_eq(player.bus, Settings.SOUND_BUSES[Settings.Sound.SPELLS])


func test_a_menu_tones_through_the_menus_bus() -> void:
	var player := add_managed(MENU_PLAYER.instantiate())
	var primary: AudioStreamPlayer2D = player.get_node("PrimaryPlayer")
	assert_eq(primary.bus, Settings.SOUND_BUSES[Settings.Sound.MENUS])


# The options

func test_the_options_have_a_slider_for_each_kind() -> void:
	var options := _open()
	for kind in Settings.Sound.values():
		assert_not_null(options.sound_sliders.get(kind), "a slider for %s" % [Settings.SOUND_NAMES[kind]])
		assert_eq(options.sound_sliders[kind].get_parent(), options.sounds_row)
		assert_almost_eq(options.sound_sliders[kind].value, 100.0)
		assert_eq(options.sound_texts[kind].text, "100%")


func test_the_sliders_open_on_what_is_chosen() -> void:
	Settings.choose_sound_volume(Settings.Sound.SPELLS, 0.35)
	Settings.choose_sound_volume(Settings.Sound.MENUS, 0.0)
	var options := _open()
	assert_almost_eq(options.sound_sliders[Settings.Sound.SPELLS].value, 35.0)
	assert_eq(options.sound_texts[Settings.Sound.SPELLS].text, "35%")
	assert_eq(options.sound_texts[Settings.Sound.MENUS].text, "Off")
	assert_almost_eq(options.sound_sliders[Settings.Sound.RUNES].value, 100.0)


func test_moving_a_slider_changes_that_kind_and_no_other() -> void:
	var options := _open()
	options.sound_sliders[Settings.Sound.RUNES].value = 60.0
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.RUNES], 0.6)
	assert_eq(options.sound_texts[Settings.Sound.RUNES].text, "60%")
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.SPELLS], 1.0)
	assert_almost_eq(Settings.volume, 1.0)
	assert_almost_eq(options.volume.value, 100.0, 0.001, "the volume of everything stays where it was")
	assert_true(options.sound_samples[Settings.Sound.RUNES].playing, "and the runes are heard at it")
	Settings.reset()
	Settings.read()
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.RUNES], 0.6, 1e-6, "a slider moved by the keys is kept as it moves")


func test_a_kind_being_dragged_is_quiet_and_kept_when_it_is_let_go() -> void:
	var options := _open()
	var slider: HSlider = options.sound_sliders[Settings.Sound.SPELLS]
	slider.drag_started.emit()
	slider.value = 80.0
	slider.value = 45.0
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.SPELLS], 0.45)
	assert_false(FileAccess.file_exists(Settings.path))
	assert_false(options.sound_samples[Settings.Sound.SPELLS].playing, "and it is quiet while it is dragged")
	slider.drag_ended.emit(true)
	assert_true(FileAccess.file_exists(Settings.path))
	assert_true(options.sound_samples[Settings.Sound.SPELLS].playing)
	Settings.reset()
	Settings.read()
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.SPELLS], 0.45)


func test_each_slider_sounds_its_own_kind_through_its_own_bus() -> void:
	var options := _open()
	for kind in Settings.Sound.values():
		var sample: AudioStreamPlayer = options.sound_samples[kind]
		assert_not_null(sample.stream, "%s has something to be heard by" % [Settings.SOUND_NAMES[kind]])
		assert_eq(sample.bus, Settings.SOUND_BUSES[kind])
	assert_eq(options.sound_samples[Settings.Sound.RUNES].stream, options.SAMPLE)


func test_going_back_keeps_a_kind_that_was_not_yet_kept() -> void:
	var options := _open()
	var slider: HSlider = options.sound_sliders[Settings.Sound.MENUS]
	slider.drag_started.emit()
	slider.value = 25.0
	options._on_back_pressed()
	Settings.reset()
	Settings.read()
	assert_almost_eq(Settings.sound_volumes[Settings.Sound.MENUS], 0.25)


func test_the_volume_of_everything_leaves_the_kinds_alone() -> void:
	var options := _open()
	options.volume.value = 50.0
	for kind in Settings.Sound.values():
		assert_almost_eq(Settings.sound_volumes[kind], 1.0)
		assert_almost_eq(options.sound_sliders[kind].value, 100.0)
