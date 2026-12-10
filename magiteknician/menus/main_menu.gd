extends Transitionable

enum MenuItem {
	NEW_GAME,
	CONTINUE,
	PRACTICE,
	VERSUS,
	REPLAYS,
	OPTIONS,
	QUIT,
	NONE
}

## The tone of each button, in semitones below the highest. They go down
## the menu as the buttons do, and no two buttons share one.
const MenuItemsToTone: Dictionary[MenuItem, int] = {
	MenuItem.NEW_GAME: 0,
	MenuItem.CONTINUE: 1,
	MenuItem.PRACTICE: 2,
	MenuItem.VERSUS: 3,
	MenuItem.REPLAYS: 4,
	MenuItem.OPTIONS: 5,
	MenuItem.QUIT: 6,
}

const MenuTones := preload("res://magiteknician/menus/menu_tones.gd")

# Reasonable default in case the timer gets unexpectedly started.
var btn_pressed: MenuItem = MenuItem.NONE

func _ready():
	$MenuAudioPlayer.audio_streams = Loader.RESOURCES["sound"]["common_menu_map"]
	$ButtonManager/Continue.disabled = not Session.has_save()
	# The question asked before starting over: going on sounds as New Game
	# does, and going back a semitone under it.
	MenuTones.sound($MenuAudioPlayer, $StartOver.get_ok_button(), MenuItemsToTone[MenuItem.NEW_GAME])
	MenuTones.sound($MenuAudioPlayer, $StartOver.get_cancel_button(), MenuItemsToTone[MenuItem.NEW_GAME] + 1)
	$FadeTransition.end_transition()

func transition(state: MenuItem):
	# The fade keeps the mouse off the buttons, but not the keyboard: a
	# button that was clicked keeps the focus, and Space or Enter would press
	# it, or another, again, start the fade over and go somewhere else. The
	# first press stands.
	if is_leaving():
		return
	btn_pressed = state
	$MenuAudioPlayer.play_tone(MenuItemsToTone[state])
	$FadeTransition.start_transition()


## True once a button has been pressed that leaves the menu.
func is_leaving() -> bool:
	return btn_pressed != MenuItem.NONE

## Transition to new game
func _on_new_game_pressed() -> void:
	if is_leaving():
		return
	if Session.has_save():
		# Starting over throws progress away, so make sure it is meant.
		$StartOver.popup_centered()
		return
	transition(MenuItem.NEW_GAME)


func _on_start_over_confirmed() -> void:
	transition(MenuItem.NEW_GAME)


## Transition to continue last save
func _on_continue_pressed() -> void:
	transition(MenuItem.CONTINUE)


## Transition to the practice range
func _on_practice_pressed() -> void:
	transition(MenuItem.PRACTICE)


## Transition to duels against other players
func _on_versus_pressed() -> void:
	transition(MenuItem.VERSUS)


## Transition to the duels that have been recorded
func _on_replays_pressed() -> void:
	transition(MenuItem.REPLAYS)


## Transition to options menu
func _on_options_pressed() -> void:
	transition(MenuItem.OPTIONS)


## Quit the game
func _on_quit_pressed() -> void:
	transition(MenuItem.QUIT)


func _on_fade_transition_timeout() -> void:
	match btn_pressed:
		MenuItem.NEW_GAME:
			print("New game...")
			Session.new_game()
			get_tree().change_scene_to_packed(Loader.LEVELS["menu"]["campaign"].call())
		MenuItem.CONTINUE:
			if Session.continue_game():
				get_tree().change_scene_to_packed(Loader.LEVELS["menu"]["campaign"].call())
			else:
				# The save was there when the menu opened and is not now: it was
				# taken away, or can no longer be read. Stay, with nothing to
				# continue, and let the menu be used again.
				$ButtonManager/Continue.disabled = true
				btn_pressed = MenuItem.NONE
				$FadeTransition.end_transition()
		MenuItem.PRACTICE:
			get_tree().change_scene_to_packed(Loader.LEVELS["practice"]["range"].call())
		MenuItem.VERSUS:
			get_tree().change_scene_to_packed(Loader.LEVELS["menu"]["versus"].call())
		MenuItem.REPLAYS:
			get_tree().change_scene_to_packed(Loader.LEVELS["menu"]["replays"].call())
		MenuItem.OPTIONS:
			get_tree().change_scene_to_packed(Loader.LEVELS["menu"]["options"].call())
		MenuItem.QUIT:
			get_tree().quit()
		MenuItem.NONE:
			pass

#Attach additional sound handlers

func _on_new_game_mouse_entered() -> void:
	$MenuAudioPlayer.play_tone(MenuItemsToTone[MenuItem.NEW_GAME], true)


func _on_continue_mouse_entered() -> void:
	if $ButtonManager/Continue.disabled:
		return
	$MenuAudioPlayer.play_tone(MenuItemsToTone[MenuItem.CONTINUE], true)


func _on_practice_mouse_entered() -> void:
	$MenuAudioPlayer.play_tone(MenuItemsToTone[MenuItem.PRACTICE], true)


func _on_versus_mouse_entered() -> void:
	$MenuAudioPlayer.play_tone(MenuItemsToTone[MenuItem.VERSUS], true)


func _on_replays_mouse_entered() -> void:
	$MenuAudioPlayer.play_tone(MenuItemsToTone[MenuItem.REPLAYS], true)


func _on_options_mouse_entered() -> void:
	$MenuAudioPlayer.play_tone(MenuItemsToTone[MenuItem.OPTIONS], true)


func _on_quit_mouse_entered() -> void:
	$MenuAudioPlayer.play_tone(MenuItemsToTone[MenuItem.QUIT], true)
