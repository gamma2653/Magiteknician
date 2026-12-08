extends TestCase
## The tones of the menus other than the main menu: the main menu's, one to
## a button, going down the buttons as they are given.

const MenuTones := preload("res://magiteknician/menus/menu_tones.gd")
const Player := preload("res://magiteknician/menus/menu_audio_player.gd")
const REPLAYS_MENU := preload("res://magiteknician/menus/replays_menu.tscn")
const CAMPAIGN_MENU := preload("res://magiteknician/menus/campaign_menu.tscn")


func before_each() -> void:
	forget_progress()
	forget_replays()


func after_each() -> void:
	forget_progress()
	forget_replays()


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
