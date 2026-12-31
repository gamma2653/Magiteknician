extends TestCase
## Runes and trains built from spell data.

const FIRE_BOLT := preload("res://magiteknician/spells/fire_bolt.tres")
const SPARK := preload("res://magiteknician/spells/spark.tres")
const INPUT_LEGEND := preload("res://magiteknician/menus/components/InputLegend.tscn")
const SAVED_PATH := "user://test_saved_spell.tres"
const RESAVED_PATH := "user://test_resaved_spell.tres"


func before_each() -> void:
	_forget()


func after_each() -> void:
	_forget()


# Even when a test stopped before its end.
func _forget() -> void:
	DirAccess.remove_absolute(SAVED_PATH)
	DirAccess.remove_absolute(RESAVED_PATH)


func test_a_rune_of_every_type_can_be_created() -> void:
	for type in Rune.Type.values():
		var rune := Rune.create(type)
		assert_not_null(rune, Rune.RuneToName[type])
		assert_eq(rune.rune_type, type, "knows its type before entering the tree")
		add_managed(rune)
		assert_eq(rune.rune_type, type)
		assert_eq(rune.action_id, Rune.RuneToActionID[type])
		assert_false(rune.is_bound(), "a new rune is not on any tick")


func test_every_rune_type_has_a_name_a_symbol_a_key_and_a_scene() -> void:
	for type in Rune.Type.values():
		assert_true(Rune.RuneToName.has(type))
		assert_true(Rune.RuneToID.has(type))
		assert_true(Rune.RuneToScene.has(type))
		assert_true(InputMap.has_action(Rune.RuneToActionID[type]))
		assert_true(ResourceLoader.exists(Rune.RuneToScene[type]))
		assert_eq(Rune.ActionIDToRune[Rune.RuneToActionID[type]], type)
		assert_eq(Rune.IDToRune[Rune.RuneToID[type]], type)


func test_a_train_takes_its_runes_from_a_spell() -> void:
	var train: ExpectedTrain = add_managed(ExpectedTrain.new())
	train.load_spell(FIRE_BOLT)
	assert_eq(train.spell, FIRE_BOLT)
	assert_eq(train.ticks, FIRE_BOLT.ticks())
	var runes := train.bound_runes
	assert_eq(runes.size(), FIRE_BOLT.strokes.size())
	for i in runes.size():
		assert_eq(runes[i].rune_type, FIRE_BOLT.strokes[i].rune)
		assert_eq(runes[i].position, FIRE_BOLT.strokes[i].position)
	assert_true(runes[0].active, "the first rune is the one to strike")
	assert_false(runes[1].active)


func test_loading_another_spell_replaces_the_runes() -> void:
	var train: ExpectedTrain = add_managed(ExpectedTrain.new())
	train.load_spell(FIRE_BOLT)
	train.load_spell(SPARK)
	assert_eq(train.ticks, SPARK.ticks())
	assert_eq(train.bound_runes.size(), SPARK.strokes.size())
	assert_true(train.bound_runes[0].active)


func test_a_train_is_followed_one_rune_at_a_time() -> void:
	var train: ExpectedTrain = add_managed(ExpectedTrain.new())
	train.load_spell(SPARK)
	var struck := []
	var finished := []
	train.progress.connect(func (rune, _time, _location): struck.append(rune))
	train.completed.connect(func (): finished.append(true))
	var runes := train.bound_runes
	for i in runes.size():
		assert_eq(train.current_rune, runes[i])
		assert_false(train.is_complete())
		train.advance(1_000_000 + i * 250_000, runes[i].position)
	assert_eq(struck, runes)
	assert_eq(finished.size(), 1)
	assert_true(train.is_complete())
	assert_null(train.current_rune, "nothing is left to strike")
	train.rearm()
	assert_eq(train.current_rune, runes[0])


func test_the_input_legend_needs_no_runes_in_the_scene() -> void:
	var legend: Label = add_managed(INPUT_LEGEND.instantiate())
	for type in Rune.Type.values():
		assert_true(Rune.RuneToID[type] in legend.text, Rune.RuneToName[type])


func test_runes_placed_by_hand_can_be_saved_as_a_spell() -> void:
	var path := SAVED_PATH
	var train: ExpectedTrain = add_managed(ExpectedTrain.new())
	train.load_spell(FIRE_BOLT)
	train.spell_path = path
	assert_eq(train.save_as_spell(), OK)

	var saved := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Spell
	assert_not_null(saved)
	assert_eq(String(saved.id), "test_saved_spell", "a new spell is named after its file")
	assert_eq(saved.ticks(), FIRE_BOLT.ticks())
	assert_eq(saved.formula(), FIRE_BOLT.formula())


func test_saving_over_a_spell_keeps_its_details() -> void:
	var path := RESAVED_PATH
	var existing := Spell.new()
	existing.id = &"kept"
	existing.display_name = "Kept"
	existing.description = "Should survive."
	existing.strokes = SPARK.strokes.duplicate()
	assert_eq(ResourceSaver.save(existing, path), OK)

	var train: ExpectedTrain = add_managed(ExpectedTrain.new())
	train.load_spell(FIRE_BOLT)
	assert_eq(train.save_as_spell(path), OK)

	var saved := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Spell
	assert_eq(saved.display_name, "Kept")
	assert_eq(saved.description, "Should survive.")
	assert_eq(String(saved.id), "kept")
	assert_eq(saved.ticks(), FIRE_BOLT.ticks(), "only the strokes were replaced")


func test_a_train_with_no_runes_is_not_saved_over_a_spell() -> void:
	var existing := Spell.new()
	existing.id = &"kept"
	existing.strokes = SPARK.strokes.duplicate()
	assert_eq(ResourceSaver.save(existing, RESAVED_PATH), OK)

	var train: ExpectedTrain = add_managed(ExpectedTrain.new())
	assert_eq(train.save_as_spell(RESAVED_PATH), ERR_INVALID_DATA)
	# Nor is one whose only rune is on no tick.
	train.add_child(Rune.create(Rune.Type.DECAY))
	assert_eq(train.save_as_spell(RESAVED_PATH), ERR_INVALID_DATA)

	var saved := ResourceLoader.load(RESAVED_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as Spell
	assert_eq(saved.ticks(), SPARK.ticks(), "the spell has its strokes still")
	assert_eq(train.save_as_spell(SAVED_PATH), ERR_INVALID_DATA)
	assert_false(FileAccess.file_exists(SAVED_PATH), "and no empty spell is made")


func test_runes_are_not_saved_over_what_is_not_a_spell() -> void:
	assert_eq(ResourceSaver.save(CastTuning.new(), RESAVED_PATH), OK)
	var train: ExpectedTrain = add_managed(ExpectedTrain.new())
	train.load_spell(FIRE_BOLT)
	assert_eq(train.save_as_spell(RESAVED_PATH), ERR_ALREADY_EXISTS)
	var there := ResourceLoader.load(RESAVED_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	assert_true(there is CastTuning, "it is left as it was")


func test_runes_can_be_saved_to_a_file_known_by_its_uid() -> void:
	# As the inspector can keep the file it was given.
	var uid := ResourceUID.create_id()
	var written := ResourceUID.id_to_text(uid)
	var train: ExpectedTrain = add_managed(ExpectedTrain.new())
	train.load_spell(FIRE_BOLT)
	assert_eq(train.save_as_spell(written), ERR_FILE_BAD_PATH, "a uid that is no file's")

	ResourceUID.add_id(uid, SAVED_PATH)
	var outcome := train.save_as_spell(written)
	ResourceUID.remove_id(uid)
	assert_eq(outcome, OK)
	assert_true(FileAccess.file_exists(SAVED_PATH))
	if not FileAccess.file_exists(SAVED_PATH):
		return
	var saved := ResourceLoader.load(SAVED_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as Spell
	assert_eq(String(saved.id), "test_saved_spell", "it is named after the file and not after the uid")
	assert_eq(saved.ticks(), FIRE_BOLT.ticks())


func test_a_train_can_load_the_spell_it_points_at() -> void:
	var train: ExpectedTrain = add_managed(ExpectedTrain.new())
	train.spell_path = "res://magiteknician/spells/spark.tres"
	assert_eq(train.load_from_spell_path(), OK)
	assert_eq(train.ticks, SPARK.ticks())


func test_an_empty_stroke_is_left_off_the_train() -> void:
	# The inspector adds a stroke to a spell as an empty slot. The spell says
	# so among its problems, and is laid out without it.
	var spell := Spell.new()
	spell.id = &"gappy"
	spell.strokes.append(RuneStroke.make(Rune.Type.FLOW, 0, Vector2(-50, 0)))
	spell.strokes.append(null)
	spell.strokes.append(RuneStroke.make(Rune.Type.DECAY, 1, Vector2(50, 0)))
	assert_true("Stroke 2 is empty." in spell.problems())
	# What is read off the spell passes over it too, as the spell's panel and
	# the raster of a cast read it.
	assert_eq(spell.ticks(), [0, 1])
	assert_eq(spell.gaps(), [1])
	assert_eq(spell.span_ticks(), 1)
	assert_eq(spell.formula(), "ρ + λ")
	assert_true("2 strokes over 1 ticks" in SpellInfo.formula_text(spell), SpellInfo.formula_text(spell))
	var train: ExpectedTrain = add_managed(ExpectedTrain.new())
	train.load_spell(spell)
	assert_eq(train.ticks, [0, 1])
	assert_eq(train.bound_runes[1].rune_type, Rune.Type.DECAY)
	var circle := SpellCircle.new()
	circle.accepts_input = false
	add_managed(circle)
	circle.prepare(spell)
	assert_eq(circle.state, SpellCircle.State.READY)
	assert_eq(circle.expected.bound_runes.size(), 2)


func test_the_editor_warns_of_a_rune_on_no_tick() -> void:
	var train: ExpectedTrain = add_managed(ExpectedTrain.new())
	train.load_spell(SPARK)
	assert_eq(train._get_configuration_warnings(), PackedStringArray(), "a spell laid out whole has nothing to warn of")
	var forgotten := Rune.create(Rune.Type.DECAY)
	forgotten.name = "Forgotten"
	train.add_child(forgotten)
	var warnings := train._get_configuration_warnings()
	assert_eq(warnings.size(), 1, str(warnings))
	assert_true("Forgotten" in warnings[0], warnings[0])
	assert_eq(Spell.from_train(train).strokes.size(), SPARK.strokes.size(), "it is not part of the spell, which is why")


func test_the_editor_warns_of_a_spell_that_does_not_start_on_tick_0() -> void:
	var train: ExpectedTrain = add_managed(ExpectedTrain.new())
	train.load_spell(SPARK)
	for rune in train.bound_runes:
		rune.unscaled_ticks += 2
	var warnings := train._get_configuration_warnings()
	assert_eq(warnings.size(), 1, str(warnings))
	assert_true("tick 0" in warnings[0], warnings[0])
