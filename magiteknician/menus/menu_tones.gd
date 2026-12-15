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
## Buttons given together, as an array in the place of one button, share
## that place's tone: the buttons side by side on one row, or every entry
## of a list. An entry of a list that is made later is given the tone of
## the button it is the choice for (`give_like`), so that choosing a duel
## sounds as Duel does and choosing a recording as Watch.
##
## The cursor coming to a button plays its tone, brighter, and pushing the
## button plays it, as on the main menu. A button that cannot be pushed is
## silent.

const Player := preload("res://magiteknician/menus/menu_audio_player.gd")
const PLAYER_SCENE := preload("res://magiteknician/menus/menu_audio_player.tscn")
## What the player is called under the menu, as it is on the main menu.
const PLAYER_NAME := "MenuAudioPlayer"
## What a button keeps its tone under, so that another can be given it.
const TONE_META := &"menu_tone"


## Puts a player of menu sounds under `menu` and has each of `buttons` play
## its tone. An element of `buttons` that is an array is a place in the
## menu whose buttons share one tone. Returns the player.
static func give(menu: Node, buttons: Array) -> Player:
	var player := new_player()
	menu.add_child(player)
	for i in buttons.size():
		var tone := tone_of(i)
		var place: Array = buttons[i] if buttons[i] is Array else [buttons[i]]
		for button in place:
			sound(player, button as BaseButton, tone)
	return player


## A player of menu sounds with the main menu's recordings, heard at the
## volume of the menus, for a node to put where it likes. The spell bar
## keeps one among its own children.
static func new_player() -> Player:
	var player := PLAYER_SCENE.instantiate() as Player
	player.name = PLAYER_NAME
	player.audio_streams = Loader.RESOURCES["sound"]["common_menu_map"]
	return player


## Has each of `entries` play the tone that `like` was given, on `player`.
## A button that was given no tone counts as the lowest.
static func give_like(player: Player, entries: Array, like: BaseButton) -> void:
	var tone: int = Player.TONE_COUNT - 1
	if like != null:
		tone = int(like.get_meta(TONE_META, tone))
	for entry in entries:
		sound(player, entry as BaseButton, tone)


## Has `button` play `tone` on `player`: brighter as the cursor comes to
## it, and as it is pushed. Silent while it cannot be pushed.
static func sound(player: Player, button: BaseButton, tone: int) -> void:
	if button == null:
		return
	button.set_meta(TONE_META, tone)
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			player.play_tone(tone, true)
	)
	button.pressed.connect(player.play_tone.bind(tone))


## The tone of the button at `index` among those given, in semitones below
## the highest.
static func tone_of(index: int) -> int:
	return clampi(index, 0, Player.TONE_COUNT - 1)
