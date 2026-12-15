extends TestCase
## Choosing the keys that choose a spell, and choosing a spell with the
## mouse.

const OPTIONS := preload("res://magiteknician/menus/options.tscn")
const FLOW := &"Rune-Flow"
const LISTEN := &"Cast-Listen"
const ABANDON := &"Cast-Abandon"
const FIRST := &"Spell-1"
const SECOND := &"Spell-2"
const THIRD := &"Spell-3"


func before_each() -> void:
	forget_progress()
	forget_settings()
	GameCursor.point()


func after_each() -> void:
	forget_progress()
	forget_settings()
	GameCursor.point()


func _open() -> Node:
	return add_managed(OPTIONS.instantiate())


func _press(keycode: int) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = keycode as Key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame


# A click of `button`, down in a corner where there is nothing to click.
func _click(button: MouseButton) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = Vector2(1140, 640)
		event.global_position = event.position
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame


func _on_disk() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(Settings.path))


func _middle() -> int:
	return KeyBindings.mouse(MOUSE_BUTTON_MIDDLE)


func _bar_of(ids: Array) -> SpellBar:
	var bar: SpellBar = add_managed(SpellBar.new())
	bar.spellbook = Spellbook.of(ids)
	return bar


# The keys the game comes with

func test_a_spell_comes_with_its_number_key() -> void:
	assert_eq(KeyBindings.SPELLS.size(), Spellbook.MAX_SLOTS, "one for each slot of the spell bar")
	var came := KeyBindings.came_with()
	for i in KeyBindings.SPELLS.size():
		var action := KeyBindings.SPELLS[i]
		assert_eq(action, StringName(SpellBar.SLOT_ACTION_PATTERN % [i + 1]))
		assert_true(action in KeyBindings.REBINDABLE, String(action))
		assert_true(KeyBindings.is_spell(action))
		assert_eq(came[action], KEY_1 + i, String(action))
		assert_eq(KeyBindings.key_of(action), KEY_1 + i)
		assert_eq(KeyBindings.label_of(action), "Spell %d" % [i + 1])
	assert_false(KeyBindings.is_spell(FLOW))
	assert_false(KeyBindings.is_spell(LISTEN))


# Choosing a key for a spell

func test_a_spell_key_can_be_chosen() -> void:
	Settings.choose_key(FIRST, KEY_Z)
	assert_eq(Settings.keys[FIRST], KEY_Z)
	assert_eq(KeyBindings.key_of(FIRST), KEY_Z, "and it is the key that does it")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_Z
	event.pressed = true
	assert_true(event.is_action(FIRST))
	event.physical_keycode = KEY_1
	assert_false(event.is_action(FIRST), "and 1 no longer does")


func test_spell_keys_change_places_with_each_other() -> void:
	Settings.choose_key(FIRST, KEY_2)
	assert_eq(Settings.keys[FIRST], KEY_2)
	assert_eq(Settings.keys[SECOND], KEY_1, "the second spell has the 1 the first had")
	assert_eq(KeyBindings.key_of(SECOND), KEY_1)


func test_a_spell_cannot_take_a_runes_key() -> void:
	var why := KeyBindings.refusal(FIRST, KEY_W, Settings.keys)
	assert_true(why.begins_with("W cannot be used"), why)
	# The rune is named as everywhere else, by its letter and its name.
	assert_true(KeyBindings.label_of(FLOW) in why, "and it says what has it: " + why)
	Settings.choose_key(FIRST, KEY_W)
	assert_eq(Settings.keys[FIRST], KEY_1)
	assert_eq(Settings.keys[FLOW], KEY_W)
	assert_false(FileAccess.file_exists(Settings.path), "nothing was chosen, and nothing is written")


func test_a_rune_can_have_a_number_key_once_the_spell_has_another() -> void:
	var why := KeyBindings.refusal(FLOW, KEY_1, Settings.keys)
	assert_true(why.begins_with("1 cannot be used"), why)
	assert_true("Spell 1" in why, why)
	Settings.choose_key(FIRST, KEY_Z)
	assert_eq(KeyBindings.refusal(FLOW, KEY_1, Settings.keys), "")
	Settings.choose_key(FLOW, KEY_1)
	assert_eq(KeyBindings.key_of(FLOW), KEY_1)
	assert_eq(KeyBindings.key_of(FIRST), KEY_Z)


# The mouse

func test_a_spell_can_be_put_on_a_button_of_the_mouse() -> void:
	assert_eq(_middle(), -3, "a button is written as its number made negative")
	assert_true(KeyBindings.is_mouse(_middle()))
	assert_false(KeyBindings.is_mouse(KEY_3))
	Settings.choose_key(THIRD, _middle())
	assert_eq(Settings.keys[THIRD], _middle())
	assert_eq(KeyBindings.key_of(THIRD), _middle())
	var buttons := 0
	var keys := 0
	for event in InputMap.action_get_events(THIRD):
		if event is InputEventMouseButton:
			buttons += 1
		if event is InputEventKey:
			keys += 1
	assert_eq(buttons, 1)
	assert_eq(keys, 0, "the button is in place of the key, and not beside it")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_MIDDLE
	click.pressed = true
	assert_true(click.is_action(THIRD))
	click.button_index = MOUSE_BUTTON_WHEEL_UP
	assert_false(click.is_action(THIRD))

	Settings.choose_key(THIRD, KEY_3)
	assert_eq(KeyBindings.key_of(THIRD), KEY_3, "and it can have a key again")
	for event in InputMap.action_get_events(THIRD):
		assert_false(event is InputEventMouseButton, "with no button left over")


func test_which_buttons_of_the_mouse_can_choose_a_spell() -> void:
	for button in KeyBindings.MOUSE_BUTTONS:
		var binding := KeyBindings.mouse(button)
		assert_true(KeyBindings.can_be_chosen(binding, FIRST), KeyBindings.name_of(binding))
	var left := KeyBindings.refusal(FIRST, KeyBindings.mouse(MOUSE_BUTTON_LEFT), Settings.keys)
	assert_true(left.begins_with("Left button cannot be used"), left)
	var right := KeyBindings.refusal(FIRST, KeyBindings.mouse(MOUSE_BUTTON_RIGHT), Settings.keys)
	assert_true(right.begins_with("Right button cannot be used"), right)
	assert_true("Give up a cast" in right, "it is kept for giving up a cast")
	assert_false(KeyBindings.can_be_chosen(KeyBindings.mouse(12), FIRST), "a button the game does not know")


func test_a_rune_is_not_put_on_the_mouse() -> void:
	assert_false(KeyBindings.can_be_chosen(_middle(), FLOW))
	assert_false(KeyBindings.can_be_chosen(_middle(), ABANDON))
	var why := KeyBindings.refusal(FLOW, _middle(), Settings.keys)
	assert_true(why.begins_with("Middle button cannot be used"), why)
	Settings.choose_key(FLOW, _middle())
	assert_eq(KeyBindings.key_of(FLOW), KEY_W)


func test_a_button_of_the_mouse_in_use_changes_places_too() -> void:
	Settings.choose_key(FIRST, _middle())
	Settings.choose_key(SECOND, _middle())
	assert_eq(KeyBindings.key_of(SECOND), _middle())
	assert_eq(KeyBindings.key_of(FIRST), KEY_2, "the first spell has the key the second had")


func test_a_button_of_the_mouse_has_a_name() -> void:
	assert_eq(KeyBindings.name_of(_middle()), "Middle button")
	assert_eq(KeyBindings.name_of(KeyBindings.mouse(MOUSE_BUTTON_WHEEL_DOWN)), "Wheel down")
	assert_eq(KeyBindings.name_of(KeyBindings.mouse(MOUSE_BUTTON_XBUTTON1)), "Back button")
	assert_eq(KeyBindings.name_of(KeyBindings.mouse(12)), "Button 12")
	Settings.choose_key(FIRST, _middle())
	assert_eq(KeyBindings.hint_of(FIRST), "Middle", "a slot says it shortly")
	assert_eq(KeyBindings.hint_of(SECOND), "2")


# Keeping them

func test_the_spell_keys_are_kept() -> void:
	var side := KeyBindings.mouse(MOUSE_BUTTON_XBUTTON1)
	Settings.choose_key(FIRST, KEY_Z)
	Settings.choose_key(SECOND, side)
	var written: Dictionary = _on_disk()["keys"]
	assert_eq(int(written["Spell-1"]), KEY_Z)
	assert_eq(int(written["Spell-2"]), side)
	Settings.reset()
	assert_eq(KeyBindings.key_of(FIRST), KEY_1, "the keys the game comes with")
	assert_eq(KeyBindings.key_of(SECOND), KEY_2)
	Settings.read()
	assert_eq(Settings.keys[FIRST], KEY_Z)
	assert_eq(KeyBindings.key_of(FIRST), KEY_Z)
	assert_eq(KeyBindings.key_of(SECOND), side, "and the button is the button again")


func test_a_file_from_before_the_spell_keys_gives_the_spells_their_number_keys() -> void:
	var file := FileAccess.open(Settings.path, FileAccess.WRITE)
	file.store_string('{"version": 1, "keys": {"Rune-Flow": %d, "Cast-Listen": %d}}' % [KEY_F, KEY_TAB])
	file.close()
	assert_true(Settings.read())
	assert_eq(Settings.keys[FLOW], KEY_F)
	assert_eq(Settings.keys[LISTEN], KEY_TAB)
	for i in KeyBindings.SPELLS.size():
		assert_eq(Settings.keys[KeyBindings.SPELLS[i]], KEY_1 + i)
		assert_eq(KeyBindings.key_of(KeyBindings.SPELLS[i]), KEY_1 + i)


func test_a_choice_is_not_lost_to_the_order_it_is_written_in() -> void:
	# The rune is read before the spell, and can only have 1 once the
	# spell has let it go.
	var fit := KeyBindings.tidy({"Rune-Flow": KEY_1, "Spell-1": KEY_Z})
	assert_eq(fit[FLOW], KEY_1)
	assert_eq(fit[FIRST], KEY_Z)


func test_a_refusal_that_frees_a_key_is_gone_over_again() -> void:
	# The first spell asks for W, which Flow keeps, so the spell is refused
	# and keeps its 1. Development asked for that 1, and is read before the
	# spell, when the spell still seemed to let it go: it is only refused
	# when the choices are gone over again.
	var fit := KeyBindings.tidy({"Rune-Dev": KEY_1, "Spell-1": KEY_W})
	assert_eq(fit[&"Rune-Dev"], KEY_A, "Development does not keep a 1 the spell kept")
	assert_eq(fit[FIRST], KEY_1, "and the spell is not handed a rune's key")
	assert_eq(fit[FLOW], KEY_W)


func test_a_rune_and_a_spell_that_took_each_others_keys_keep_them() -> void:
	# As the options allow: the first spell goes to Z, Flow to the 1 it let
	# go, and the spell to the W that Flow let go.
	Settings.choose_key(FIRST, KEY_Z)
	Settings.choose_key(FLOW, KEY_1)
	Settings.choose_key(FIRST, KEY_W)
	assert_eq(Settings.keys[FLOW], KEY_1)
	assert_eq(Settings.keys[FIRST], KEY_W)
	Settings.reset()
	Settings.read()
	assert_eq(Settings.keys[FLOW], KEY_1, "neither is refused for the key the other had")
	assert_eq(Settings.keys[FIRST], KEY_W)
	assert_eq(KeyBindings.key_of(FLOW), KEY_1)
	assert_eq(KeyBindings.key_of(FIRST), KEY_W)


func test_keys_that_are_fit_already_are_kept_as_they_are() -> void:
	var keys := KeyBindings.came_with()
	keys[FLOW] = KEY_2
	keys[SECOND] = KEY_Q
	keys[&"Rune-Decay"] = KEY_W
	keys[THIRD] = _middle()
	assert_eq(KeyBindings.tidy(keys), keys)


func test_spell_keys_that_make_no_sense_are_made_fit() -> void:
	var fit := KeyBindings.tidy({
		"Spell-1": KeyBindings.mouse(MOUSE_BUTTON_LEFT),
		"Spell-2": KeyBindings.mouse(MOUSE_BUTTON_RIGHT),
		"Spell-3": KEY_W,
		"Spell-4": -3.0,
		"Rune-Flow": -4,
	})
	assert_eq(fit[FIRST], KEY_1, "not the left button")
	assert_eq(fit[SECOND], KEY_2, "nor the right")
	assert_eq(fit[THIRD], KEY_3, "nor a rune's key")
	assert_eq(fit[&"Spell-4"], _middle(), "a button as JSON reads it")
	assert_eq(fit[FLOW], KEY_W, "a rune is not struck with the mouse")
	var seen := {}
	for action in fit:
		assert_false(seen.has(fit[action]), "no key does two things")
		seen[fit[action]] = true


func test_the_spell_keys_are_put_back_with_the_others() -> void:
	Settings.choose_key(FIRST, _middle())
	assert_false(KeyBindings.are_as_they_came(Settings.keys))
	Settings.reset_keys()
	assert_true(KeyBindings.are_as_they_came(Settings.keys))
	assert_eq(KeyBindings.key_of(FIRST), KEY_1)
	for event in InputMap.action_get_events(FIRST):
		assert_false(event is InputEventMouseButton)


# In the options

func test_the_options_have_a_page_of_spell_keys() -> void:
	var options := _open()
	assert_false(options.showing_spells, "the runes come first")
	assert_true(options.keys.visible)
	assert_false(options.spell_keys.visible)
	assert_eq(options.spell_keys.get_child_count(), KeyBindings.SPELLS.size() * 2, "a name and a button for each")
	assert_eq(options.key_button_of(FIRST).text, "1")
	assert_eq(options.key_button_of(&"Spell-9").text, "9")
	options.spell_page.pressed.emit()
	assert_true(options.showing_spells)
	assert_true(options.spell_keys.visible)
	assert_false(options.keys.visible)
	assert_true(options.spell_page.button_pressed)
	assert_false(options.rune_page.button_pressed)
	assert_eq(options.keys_note.text, options.SPELL_KEYS_NOTE)
	options.rune_page.pressed.emit()
	assert_false(options.spell_keys.visible)
	assert_true(options.keys.visible)
	assert_eq(options.keys_note.text, options.KEYS_NOTE)


func test_a_spell_key_is_chosen_in_the_options() -> void:
	var options := _open()
	options.spell_page.pressed.emit()
	options.key_button_of(FIRST).pressed.emit()
	assert_eq(options.choosing_for, FIRST)
	assert_eq(options.key_button_of(FIRST).text, "Press a key")
	await _press(KEY_Z)
	assert_eq(options.choosing_for, &"")
	assert_eq(options.key_button_of(FIRST).text, "Z")
	assert_eq(Settings.keys[FIRST], KEY_Z)
	assert_false(options.reset_keys.disabled)


func test_a_button_of_the_mouse_is_chosen_in_the_options() -> void:
	var options := _open()
	options.key_button_of(SECOND).pressed.emit()
	assert_true(options.showing_spells, "the page of the key is shown")
	await _click(MOUSE_BUTTON_MIDDLE)
	assert_eq(options.choosing_for, &"")
	assert_eq(Settings.keys[SECOND], _middle())
	assert_eq(options.key_button_of(SECOND).text, "Middle button")


func test_a_left_click_leaves_the_key_as_it_was() -> void:
	var options := _open()
	options.key_button_of(FIRST).pressed.emit()
	await _click(MOUSE_BUTTON_LEFT)
	assert_eq(options.choosing_for, &"")
	assert_eq(Settings.keys[FIRST], KEY_1)
	assert_eq(options.key_button_of(FIRST).text, "1")


func test_a_clash_is_refused_and_said_to_be_in_the_options() -> void:
	var options := _open()
	options.key_button_of(FIRST).pressed.emit()
	await _press(KEY_W)
	assert_eq(Settings.keys[FIRST], KEY_1)
	assert_eq(options.key_button_of(FIRST).text, "1")
	assert_true(options.keys_note.text.begins_with("W cannot be used"), options.keys_note.text)
	options.key_button_of(FIRST).pressed.emit()
	await _click(MOUSE_BUTTON_RIGHT)
	assert_eq(Settings.keys[FIRST], KEY_1)
	assert_true("Give up a cast" in options.keys_note.text, options.keys_note.text)


func test_the_key_card_is_on_the_screen_on_either_page() -> void:
	var options := _open()
	options.spell_page.pressed.emit()
	options.key_button_of(FIRST).pressed.emit()
	# Refused, so that the note says why, at more length than it usually does.
	await _press(KEY_SPACE)
	assert_true(options.keys_note.text.begins_with("Space cannot be used"), options.keys_note.text)
	await get_tree().process_frame
	await get_tree().process_frame
	var back_top: float = options.get_node("ButtonManager/Back").get_global_rect().position.y
	assert_lt(options.get_node("KeyCard").get_global_rect().end.y, back_top - 4.0, "the spell page is clear of the button under it")


func test_a_rune_is_not_put_on_the_mouse_in_the_options() -> void:
	var options := _open()
	options.key_button_of(FLOW).pressed.emit()
	assert_false(options.showing_spells)
	await _click(MOUSE_BUTTON_MIDDLE)
	assert_eq(options.choosing_for, &"")
	assert_eq(KeyBindings.key_of(FLOW), KEY_W)
	assert_true(options.keys_note.text.begins_with("Middle button cannot be used"), options.keys_note.text)


# Where a spell is chosen

func test_the_spell_bar_shows_and_answers_to_the_keys_that_were_chosen() -> void:
	Settings.choose_key(FIRST, KEY_Z)
	Settings.choose_key(SECOND, _middle())
	var bar := _bar_of([&"spark", &"ward", &"fire_bolt"])
	var chosen := []
	bar.spell_chosen.connect(func (spell): chosen.append(spell.id))
	var first := (bar.get_child(0) as Button).text
	assert_true(first.begins_with("Z  Spark"), first)
	var second := (bar.get_child(1) as Button).text
	assert_true(second.begins_with("Middle  Ward"), second)
	assert_true((bar.get_child(2) as Button).text.begins_with("3  Fire Bolt"))
	await _press(KEY_1)
	assert_eq(chosen, [], "1 no longer chooses a spell")
	await _press(KEY_Z)
	assert_eq(chosen, [&"spark"])
	# A click that nothing on the screen kept for itself is handed on to
	# the bar.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_MIDDLE
	click.pressed = true
	bar._unhandled_input(click)
	assert_eq(chosen, [&"spark", &"ward"])


func test_a_button_of_the_mouse_over_a_slot_still_chooses_a_spell() -> void:
	Settings.choose_key(SECOND, _middle())
	var bar := _bar_of([&"spark", &"ward"])
	var chosen := []
	bar.spell_chosen.connect(func (spell): chosen.append(spell.id))
	# A slot is a button, and keeps the clicks over it from the rest of the
	# game. It hands on those that choose a spell.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_MIDDLE
	click.pressed = true
	(bar.get_child(0) as Button).gui_input.emit(click)
	assert_eq(chosen, [&"ward"], "the slot under the cursor does not keep it")
	click.button_index = MOUSE_BUTTON_WHEEL_UP
	(bar.get_child(0) as Button).gui_input.emit(click)
	assert_eq(chosen, [&"ward"], "and a button that chooses nothing chooses nothing")


func test_the_slot_that_turns_the_page_shows_its_key() -> void:
	Settings.choose_key(&"Spell-9", KeyBindings.mouse(MOUSE_BUTTON_WHEEL_DOWN))
	var bar: SpellBar = add_managed(SpellBar.new())
	var book := Spellbook.new()
	for i in Spellbook.MAX_SLOTS + 3:
		var spell := Spell.new()
		spell.id = StringName("filler_%d" % [i])
		spell.display_name = "Filler %d" % [i]
		book.learn(spell)
	bar.spellbook = book
	var turn := bar.get_child(bar.get_child_count() - 1) as Button
	assert_true(turn.text.begins_with("Wheel down  More"), turn.text)


func test_the_spells_to_bring_show_the_keys_they_will_be_under() -> void:
	Settings.choose_key(FIRST, KEY_Z)
	var picker := LoadoutPicker.new()
	add_managed(picker)
	picker.offer(Spellbook.of([&"ward", &"spark", &"mend"]).spells, [&"ward", &"spark"])
	assert_true(picker.button_of(&"ward").text.begins_with("Z  Ward"), picker.button_of(&"ward").text)
	assert_true(picker.button_of(&"spark").text.begins_with("2  Spark"))
	# One that is left behind is under no key, and says so with the mark
	# the picker uses for it.
	var left_behind := picker.button_of(&"mend").text
	assert_true(left_behind.begins_with(LoadoutPicker.LEFT_BEHIND + "  Mend"), left_behind)
