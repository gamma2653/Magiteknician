extends TestCase
## The tones of what was silent: the card on which the spells to bring are
## chosen, the buttons of the arenas and the card over them, and the
## question asked before starting over.

const Player := preload("res://magiteknician/menus/menu_audio_player.gd")
const PRACTICE := preload("res://magiteknician/levels/practice_range.tscn")
const ARENA := preload("res://magiteknician/levels/duel_arena.tscn")
const REPLAY_ARENA := preload("res://magiteknician/levels/replay_arena.tscn")
const MAIN_MENU := preload("res://magiteknician/menus/main_menu.tscn")


func before_each() -> void:
	forget_progress()
	forget_replays()
	forget_settings()


func after_each() -> void:
	Session.replay = null
	forget_progress()
	forget_replays()
	forget_settings()


func _sounds() -> Dictionary:
	return Loader.RESOURCES["sound"]["common_menu_map"]


func test_the_spells_on_the_card_share_a_tone_and_done_has_the_next() -> void:
	var panel := LoadoutPanel.new()
	add_managed(panel)
	panel.open(SpellLibrary.all(), Loadout.STANDARD)
	var primary: AudioStreamPlayer2D = panel.get_node("MenuAudioPlayer/PrimaryPlayer")
	var first: Button = panel.picker.button_of(Loadout.STANDARD[0])
	var second: Button = panel.picker.button_of(Loadout.STANDARD[1])

	panel.done.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"], "Done is the second place")
	second.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "a spell is the first")
	panel.done.mouse_entered.emit()
	first.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "and every spell shares it")

	first.pressed.emit()
	assert_eq(primary.stream, _sounds()["opt1"], "pushing a spell plays its tone")


func test_the_spells_offered_again_have_their_tone() -> void:
	var panel := LoadoutPanel.new()
	add_managed(panel)
	panel.open(SpellLibrary.all(), Loadout.STANDARD)
	panel.close()
	panel.open(SpellLibrary.all(), [Loadout.STANDARD[0]])
	var primary: AudioStreamPlayer2D = panel.get_node("MenuAudioPlayer/PrimaryPlayer")
	var only: Button = panel.picker.button_of(Loadout.STANDARD[0])
	var other: Button = panel.picker.button_of(Loadout.STANDARD[1])

	panel.done.mouse_entered.emit()
	other.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "a spell made by the second offer sounds")

	assert_true(only.disabled, "the last spell brought cannot be taken out")
	panel.done.mouse_entered.emit()
	only.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"], "and is silent")


func test_the_practice_ranges_back_has_a_tone() -> void:
	var practice: Node = add_managed(PRACTICE.instantiate())
	var primary: AudioStreamPlayer2D = practice.get_node("MenuAudioPlayer/PrimaryPlayer")
	practice.get_node("HUD/Back").mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"])


func test_the_card_over_a_duel_has_tones() -> void:
	var arena: Node = add_managed(ARENA.instantiate())
	arena.duel.set_process(false)
	var overlay: DuelOverlay = arena.overlay
	var primary: AudioStreamPlayer2D = overlay.get_node("MenuAudioPlayer/PrimaryPlayer")

	overlay.confirm.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "going on is the first")
	overlay.decline.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"], "leaving is the second")


func test_the_buttons_under_a_recording_have_tones() -> void:
	Session.replay = null
	var arena: Node = add_managed(REPLAY_ARENA.instantiate())
	var primary: AudioStreamPlayer2D = arena.get_node("MenuAudioPlayer/PrimaryPlayer")

	arena.pause_button.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "Pause is the first")
	arena.slower_button.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"], "Slower is the second")
	arena.pause_button.mouse_entered.emit()
	arena.faster_button.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"], "and Faster shares it")
	arena.pause_button.mouse_entered.emit()
	arena.later_button.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"], "and so do the buttons that go back and on")
	arena.again_button.mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt3_sel"], "Again is the third")
	arena.get_node("HUD/Strip/Back").mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt4_sel"], "Back is the lowest")

	var on_card: AudioStreamPlayer2D = arena.hud.overlay.get_node("MenuAudioPlayer/PrimaryPlayer")
	arena.hud.overlay.decline.mouse_entered.emit()
	assert_eq(on_card.stream, _sounds()["opt2_sel"], "the card over it says leave as a duel's does")


func test_the_question_before_starting_over_has_tones() -> void:
	var menu: Node = add_managed(MAIN_MENU.instantiate())
	var primary: AudioStreamPlayer2D = menu.get_node("MenuAudioPlayer/PrimaryPlayer")
	var question: ConfirmationDialog = menu.get_node("StartOver")

	question.get_cancel_button().mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt2_sel"], "going back is a semitone under New Game")
	question.get_ok_button().mouse_entered.emit()
	assert_eq(primary.stream, _sounds()["opt1_sel"], "going on sounds as New Game")
