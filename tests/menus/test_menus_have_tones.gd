extends TestCase
## The tones of the menus other than the main menu: the main menu's, one to
## a button, going down the buttons as they are given.

const MenuTones := preload("res://magiteknician/menus/menu_tones.gd")
const Player := preload("res://magiteknician/menus/menu_audio_player.gd")
const REPLAYS_MENU := preload("res://magiteknician/menus/replays_menu.tscn")
const CAMPAIGN_MENU := preload("res://magiteknician/menus/campaign_menu.tscn")
const OPTIONS := preload("res://magiteknician/menus/options.tscn")


func before_each() -> void:
	forget_progress()
	forget_replays()
	forget_settings()


func after_each() -> void:
	forget_progress()
	forget_replays()
	forget_settings()


func _sounds() -> Dictionary:
	return Loader.RESOURCES["sound"]["common_menu_map"]


## A menu of `count` plain buttons, with tones given to them.
func _menu_of(count: int) -> Array:
	var menu: Node2D = add_managed(Node2D.new())
	var buttons := []
	for i in count:
		var button := Button.new()
		menu.add_child(button)
		buttons.append(button)
	var player := MenuTones.give(menu, buttons)
	return [buttons, player.get_node("PrimaryPlayer")]


func test_the_tones_go_down_the_buttons_as_they_are_given() -> void:
	for i in Player.TONE_COUNT:
		assert_eq(MenuTones.tone_of(i), i)
	assert_eq(MenuTones.tone_of(Player.TONE_COUNT + 3), Player.TONE_COUNT - 1, "a button past the last tone has the lowest")


func test_coming_to_a_button_plays_its_tone_and_brighter() -> void:
	var made := _menu_of(6)
	var buttons: Array = made[0]
	var primary: AudioStreamPlayer2D = made[1]

	buttons[0].mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"])
	assert_almost_eq(primary.pitch_scale, 1.0)

	buttons[5].mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt4_sel"])
	assert_almost_eq(primary.pitch_scale, 1.0 / pow(Player.SEMITONE, 2.0))


func test_pushing_a_button_plays_its_tone() -> void:
	var made := _menu_of(3)
	var buttons: Array = made[0]
	var primary: AudioStreamPlayer2D = made[1]

	buttons[1].pressed.emit()
	assert_eq(primary.stream, _sounds()["opt2"])
	assert_almost_eq(primary.pitch_scale, 1.0)


func test_a_button_that_cannot_be_pushed_is_silent() -> void:
	var made := _menu_of(2)
	var buttons: Array = made[0]
	var primary: AudioStreamPlayer2D = made[1]

	buttons[0].mouse_entered.emit()
	buttons[1].disabled = true
	buttons[1].mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "the last sound is still the first button's")


func test_the_replays_menu_has_tones() -> void:
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	var primary: AudioStreamPlayer2D = menu.get_node("MenuAudioPlayer/PrimaryPlayer")
	assert_true(menu.watch_button.disabled, "there is nothing to watch")

	menu.get_node("Back").mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"], "Back is the second button")

	menu.watch_button.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"], "Watch cannot be pushed, and is silent")


func test_the_campaign_menu_has_tones() -> void:
	Session.new_game()
	var menu: Node = add_managed(CAMPAIGN_MENU.instantiate())
	var primary: AudioStreamPlayer2D = menu.get_node("MenuAudioPlayer/PrimaryPlayer")

	menu.spells_button.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "Spells is the first button")

	menu.get_node("Back").mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt3_sel"], "Back is the third button")


func test_buttons_given_together_share_a_tone() -> void:
	var menu: Node2D = add_managed(Node2D.new())
	var buttons := []
	for i in 4:
		var button := Button.new()
		menu.add_child(button)
		buttons.append(button)
	var player := MenuTones.give(menu, [[buttons[0], buttons[1]], [buttons[2]], buttons[3]])
	var primary: AudioStreamPlayer2D = player.get_node("PrimaryPlayer")

	buttons[1].mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "the second of the first place has the first tone")
	buttons[2].mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"])
	buttons[3].mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt3_sel"], "a place is a tone, however many buttons it has")


func test_an_entry_has_the_tone_of_the_button_it_is_like() -> void:
	var made := _menu_of(3)
	var buttons: Array = made[0]
	var primary: AudioStreamPlayer2D = made[1]
	var player: Node = primary.get_parent()
	var entry := Button.new()
	add_managed(entry)
	MenuTones.give_like(player, [entry], buttons[1])

	buttons[0].mouse_entered.emit()
	entry.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"], "the entry sounds as the second button")
	buttons[0].pressed.emit()
	entry.pressed.emit()
	assert_eq(primary.stream, _sounds()["opt2"])

	entry.disabled = true
	buttons[0].mouse_entered.emit()
	entry.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "an entry that cannot be pushed is silent")


func test_the_options_have_tones() -> void:
	var options: Node = add_managed(OPTIONS.instantiate())
	var primary: AudioStreamPlayer2D = options.get_node("MenuAudioPlayer/PrimaryPlayer")

	options.ring.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "the cursors are the first row")
	options.brush.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "and share its tone")
	options.distinct.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"], "the colours are the second")
	options.precise.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt3_sel"], "the timing is the third")
	options.full_screen.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt4_sel"], "the window is the fourth")
	assert_almost_eq(primary.pitch_scale, 1.0)
	options.hard.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt3_sel"], "the difficulties share the timing's tone")

	var key: Button = options.key_button_of(KeyBindings.REBINDABLE[0])
	key.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt4_sel"])
	assert_almost_eq(primary.pitch_scale, 1.0 / Player.SEMITONE, 0.0001, "the keys are a semitone below the window")
	key.pressed.emit()
	assert_eq(primary.stream, _sounds()["opt4"], "pushing a key's button plays its tone")
	options.take_key(KeyBindings.CANCEL)

	assert_true(options.reset_keys.disabled, "the keys are as they came")
	options.reset_keys.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt4"], "and the button that would bring them back is silent")

	options.get_node("ButtonManager/Back").mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt4_sel"])
	assert_almost_eq(primary.pitch_scale, 1.0 / pow(Player.SEMITONE, 3.0), 0.0001, "Back is the lowest")


func test_the_duels_of_the_campaign_sound_as_duel() -> void:
	Session.new_game()
	var menu: Node = add_managed(CAMPAIGN_MENU.instantiate())
	var primary: AudioStreamPlayer2D = menu.get_node("MenuAudioPlayer/PrimaryPlayer")
	var first: Button = menu.stage_list.get_child(0)
	var second: Button = menu.stage_list.get_child(1)

	menu.spells_button.mouse_entered.emit()
	assert_true(second.disabled, "the second duel is locked")
	second.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "a locked duel is silent")
	first.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"], "the first duel sounds as Duel, the second button")


func test_the_recordings_sound_as_watch() -> void:
	var recording := DuelRecording.new()
	recording.recorded_at = "2026-09-28T21:30:05"
	recording.sides[DuelRecording.PLAYER] = {"name": "You", "spells": ["spark"]}
	recording.sides[DuelRecording.OPPONENT] = {"name": "Rizzle Dram", "spells": ["spark"]}
	recording.events.append({"t": 0.0, "side": 0, "kind": int(DuelRecording.Kind.PREPARE), "spell": "spark"})
	recording.winner = DuelRecording.PLAYER
	recording.seconds = 10.0
	recording.keep_in(Session.replay_dir)
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	var primary: AudioStreamPlayer2D = menu.get_node("MenuAudioPlayer/PrimaryPlayer")

	menu.get_node("Back").mouse_entered.emit()
	(menu.list.get_child(0) as Button).mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "a recording sounds as Watch, the first button")
