extends RefCounted
## Gives a menu the tones the main menu has.
##
## On the main menu each button has a tone of its own, going down the menu a
## semitone a button (see menu_audio_player.gd). This gives the buttons of
## another menu the same: the first button given has the highest tone and
## each after it a semitone lower, so they go down the menu as the buttons
## do when they are given from the top. A button past the last tone shares
## the lowest.
##
## The cursor coming to a button plays its tone, brighter, and pushing the
## button plays it, as on the main menu. A button that cannot be pushed is
## silent.

const Player := preload("res://magiteknician/menus/menu_audio_player.gd")
const PLAYER_SCENE := preload("res://magiteknician/menus/menu_audio_player.tscn")
## What the player is called under the menu, as it is on the main menu.
const PLAYER_NAME := "MenuAudioPlayer"


## Puts a player of menu sounds under `menu` and has each of `buttons` play
## its tone. Returns the player.
static func give(menu: Node, buttons: Array) -> Player:
	var player := PLAYER_SCENE.instantiate() as Player
	player.name = PLAYER_NAME
	player.audio_streams = Loader.RESOURCES["sound"]["common_menu_map"]
	menu.add_child(player)
	for i in buttons.size():
		var button := buttons[i] as BaseButton
		if button == null:
			continue
		var tone := tone_of(i)
		button.mouse_entered.connect(func() -> void:
			if not button.disabled:
				player.play_tone(tone, true)
		)
		button.pressed.connect(player.play_tone.bind(tone))
	return player


## The tone of the button at `index` among those given, in semitones below
## the highest.
static func tone_of(index: int) -> int:
	return clampi(index, 0, Player.TONE_COUNT - 1)
