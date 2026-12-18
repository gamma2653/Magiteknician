extends TestCase
## The spell bar's tones: a spell chosen by hand, or a page turned by hand,
## sounds as a button of a menu does. What the bar does by itself, a press
## that changes nothing and the cursor coming to a slot are silent.

const PRACTICE := preload("res://magiteknician/levels/practice_range.tscn")
const ARENA := preload("res://magiteknician/levels/duel_arena.tscn")


func before_each() -> void:
	Session.clear()
	forget_progress()
	forget_settings()


func after_each() -> void:
	Session.clear()
	forget_progress()
	forget_settings()


func _sounds() -> Dictionary:
	return Loader.RESOURCES["sound"]["common_menu_map"]


func _bar_of(ids: Array) -> SpellBar:
	var bar: SpellBar = add_managed(SpellBar.new())
	bar.spellbook = Spellbook.of(ids)
	return bar


# A bar of more spells than there are keys, so that it has a second page.
func _bar_of_two_pages() -> SpellBar:
	var bar: SpellBar = add_managed(SpellBar.new())
	var book := Spellbook.new()
	for i in Spellbook.MAX_SLOTS + 3:
		var spell := Spell.new()
		spell.id = StringName("filler_%d" % [i])
		spell.display_name = "Filler %d" % [i]
		book.learn(spell)
	bar.spellbook = book
	return bar


# What `bar` plays its tones on. It has no sound until one is played.
func _primary(bar: SpellBar) -> AudioStreamPlayer2D:
	return bar.tones.get_node("PrimaryPlayer") as AudioStreamPlayer2D


# What `bar` plays its tones on, made to have played nothing.
func _hush(bar: SpellBar) -> AudioStreamPlayer2D:
	var primary := _primary(bar)
	primary.stream = null
	return primary


func _turn_of(bar: SpellBar) -> Button:
	return bar.get_child(bar.get_child_count() - 1) as Button


func _press(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame


func _middle_click() -> InputEventMouseButton:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_MIDDLE
	click.pressed = true
	return click


# What sounds

func test_a_slot_clicked_plays_the_highest_tone() -> void:
	var bar := _bar_of([&"spark", &"ward", &"fire_bolt"])
	var primary := _hush(bar)
	(bar.get_child(1) as Button).pressed.emit()
	assert_eq(bar.chosen, SpellLibrary.find(&"ward"))
	assert_eq(primary.stream, _sounds()["opt1"])
	assert_almost_eq(primary.pitch_scale, 1.0)


func test_every_slot_shares_the_tone() -> void:
	var bar := _bar_of([&"spark", &"ward", &"fire_bolt"])
	for i in bar.slot_count():
		var primary := _hush(bar)
		(bar.get_child(i) as Button).pressed.emit()
		assert_eq(primary.stream, _sounds()["opt1"], "slot %d" % [i + 1])
		assert_almost_eq(primary.pitch_scale, 1.0)


func test_a_slot_key_plays_the_tone() -> void:
	var bar := _bar_of([&"spark", &"ward", &"fire_bolt"])
	var primary := _hush(bar)
	await _press(&"Spell-3")
	assert_eq(bar.chosen, SpellLibrary.find(&"fire_bolt"))
	assert_eq(primary.stream, _sounds()["opt1"])


func test_a_button_of_the_mouse_plays_the_tone_wherever_it_is_pressed() -> void:
	Settings.choose_key(&"Spell-2", KeyBindings.mouse(MOUSE_BUTTON_MIDDLE))
	var bar := _bar_of([&"spark", &"ward", &"fire_bolt"])
	var primary := _hush(bar)
	bar._unhandled_input(_middle_click())
	assert_eq(bar.chosen, SpellLibrary.find(&"ward"), "away from the bar")
	assert_eq(primary.stream, _sounds()["opt1"])

	bar.choose(0)
	primary = _hush(bar)
	(bar.get_child(0) as Button).gui_input.emit(_middle_click())
	assert_eq(bar.chosen, SpellLibrary.find(&"ward"), "over a slot")
	assert_eq(primary.stream, _sounds()["opt1"])


func test_turning_the_page_plays_the_tone_under_the_spells() -> void:
	var bar := _bar_of_two_pages()
	var primary := _hush(bar)
	_turn_of(bar).pressed.emit()
	assert_eq(bar.page, 1)
	assert_eq(primary.stream, _sounds()["opt2"], "by a click on More")
	assert_almost_eq(primary.pitch_scale, 1.0)

	primary = _hush(bar)
	await _press(StringName(SpellBar.SLOT_ACTION_PATTERN % [Spellbook.MAX_SLOTS]))
	assert_eq(bar.page, 0)
	assert_eq(primary.stream, _sounds()["opt2"], "and by its key")

	primary = _hush(bar)
	(bar.get_child(0) as Button).pressed.emit()
	assert_eq(primary.stream, _sounds()["opt1"], "a spell on the page is a spell")


# What is silent

func test_what_the_bar_does_by_itself_is_silent() -> void:
	var bar := _bar_of([&"spark", &"ward", &"fire_bolt"])
	var primary := _hush(bar)
	bar.choose(1)
	bar.choose_spell(SpellLibrary.find(&"fire_bolt"))
	bar.spellbook = Spellbook.of([&"mend", &"spark"])
	bar.choose(0)
	assert_null(primary.stream)

	var paged := _bar_of_two_pages()
	var on_paged := _hush(paged)
	paged.turn_page()
	paged.choose(Spellbook.MAX_SLOTS)
	assert_eq(paged.page, 1)
	assert_null(on_paged.stream)


func test_choosing_the_spell_already_chosen_is_silent() -> void:
	var bar := _bar_of([&"spark", &"ward", &"fire_bolt"])
	var chosen := []
	bar.spell_chosen.connect(func (spell): chosen.append(spell.id))
	bar.choose(1)
	var primary := _hush(bar)
	(bar.get_child(1) as Button).pressed.emit()
	await _press(&"Spell-2")
	assert_eq(chosen, [&"ward", &"ward", &"ward"], "it is still said to be chosen")
	assert_null(primary.stream, "but nothing changed, and nothing sounds")

	(bar.get_child(0) as Button).pressed.emit()
	assert_eq(primary.stream, _sounds()["opt1"], "another spell sounds")


func test_a_key_with_no_slot_is_silent() -> void:
	var bar := _bar_of([&"spark", &"ward", &"fire_bolt"])
	var primary := _hush(bar)
	await _press(&"Spell-7")
	assert_null(bar.chosen)
	assert_null(primary.stream)


func test_turning_a_book_of_one_page_is_silent() -> void:
	var bar := _bar_of([&"spark", &"ward", &"fire_bolt"])
	var primary := _hush(bar)
	bar._turn_by_hand()
	assert_eq(bar.page, 0)
	assert_null(primary.stream)


func test_the_cursor_coming_to_a_slot_is_silent() -> void:
	var bar := _bar_of_two_pages()
	var primary := _hush(bar)
	(bar.get_child(0) as Button).mouse_entered.emit()
	_turn_of(bar).mouse_entered.emit()
	assert_null(primary.stream, "the bar is passed over while the runes are aimed at")


# Where it is heard

func test_the_bar_is_heard_at_the_volume_of_the_menus() -> void:
	var bar := _bar_of([&"spark"])
	var primary := _primary(bar)
	assert_eq(primary.bus, Settings.SOUND_BUSES[Settings.Sound.MENUS])
	assert_ne(primary.bus, Settings.SOUND_BUSES[Settings.Sound.RUNES], "and not of the runes")


func test_the_player_is_not_one_of_the_slots() -> void:
	var bar := _bar_of([&"spark", &"ward"])
	assert_eq(bar.get_child_count(), 2)
	for child in bar.get_children():
		assert_true(child is Button)
	assert_eq(bar.tones.get_parent(), bar)


func test_the_practice_ranges_bar_sounds_a_choice_and_not_its_own() -> void:
	var practice: Node = add_managed(PRACTICE.instantiate())
	var bar: SpellBar = practice.spell_bar
	assert_eq(bar.chosen, practice.spellbook.spells[0])
	var primary := _primary(bar)
	assert_null(primary.stream, "the range chose the first spell as it opened, and said nothing")

	(bar.get_child(1) as Button).pressed.emit()
	assert_eq(practice.circle.spell, practice.spellbook.spells[1])
	assert_eq(primary.stream, _sounds()["opt1"])

	primary = _hush(bar)
	await _press(StringName(SpellBar.SLOT_ACTION_PATTERN % [Spellbook.MAX_SLOTS]))
	assert_eq(bar.page, 1)
	assert_eq(primary.stream, _sounds()["opt2"], "there are more spells than keys, and the page turns")


func test_the_duel_arenas_bar_sounds_a_choice_and_not_its_own() -> void:
	var arena: Node = ARENA.instantiate()
	arena.opponent_seed = 9
	add_managed(arena)
	arena.duel.set_process(false)
	var bar: SpellBar = arena.spell_bar
	var primary := _primary(bar)
	assert_null(primary.stream, "the arena chose the first spell as it opened, and said nothing")

	(bar.get_child(2) as Button).pressed.emit()
	assert_eq(arena.player_circle.spell, bar.spellbook.spells[2])
	assert_eq(primary.stream, _sounds()["opt1"])
