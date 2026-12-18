extends TestCase
## A recording notes the rules of the spells that were brought, and says
## which of them have changed since.

const REPLAYS_MENU := preload("res://magiteknician/menus/replays_menu.tscn")
const REPLAY_ARENA := preload("res://magiteknician/levels/replay_arena.tscn")
## A fingerprint that no spell has.
const NOT_NOW := "0000000000000000"


func before_each() -> void:
	forget_settings()
	forget_replays()


func after_each() -> void:
	forget_settings()
	forget_replays()
	Session.replay = null


## A spell made here, so that it can be changed without changing the game's.
func _spell() -> Spell:
	var spell := Spell.new()
	spell.id = &"test_bolt"
	spell.display_name = "Test Bolt"
	spell.chi_cost = 12.0
	for i in 3:
		spell.strokes.append(RuneStroke.make(Rune.Type.FLOW, i * 2, Vector2(40.0 * i, -20.0)))
	spell.effects.append(SpellEffect.make(SpellEffect.Kind.DAMAGE, 10.0))
	spell.effects.append(SpellEffect.make(SpellEffect.Kind.CHILL, 0.2, 6.0))
	return spell


## A recording in which the player brought Spark and Fire Bolt, and the
## opponent Spark and Ward, with their rules noted as they are now.
func _recording(at: String = "2026-09-28T21:30:05") -> DuelRecording:
	var recording := DuelRecording.new()
	recording.recorded_at = at
	recording.sides[DuelRecording.PLAYER] = {"name": "You", "spells": ["spark", "fire_bolt"]}
	recording.sides[DuelRecording.OPPONENT] = {"name": "Rizzle Dram", "spells": ["spark", "ward"]}
	recording.events.append({"t": 0.0, "side": 0, "kind": int(DuelRecording.Kind.PREPARE), "spell": "spark"})
	recording.winner = DuelRecording.PLAYER
	recording.seconds = 10.0
	recording.note_spells()
	return recording


func _name(id: StringName) -> String:
	return SpellLibrary.find(id).display_name


func _ids(spells: Array[Spell]) -> Array:
	return spells.map(func (spell): return spell.id)


# The fingerprint of a spell

func test_a_fingerprint_is_short_and_plain() -> void:
	var seen := {}
	for spell in SpellLibrary.all():
		var print_ := spell.fingerprint()
		assert_eq(print_.length(), Spell.FINGERPRINT_LENGTH, String(spell.id))
		assert_true(print_.is_valid_hex_number(false), "%s: %s" % [spell.id, print_])
		assert_false(seen.has(print_), "%s has rules of its own" % [spell.id])
		seen[print_] = true


func test_the_same_rules_make_the_same_fingerprint() -> void:
	assert_eq(_spell().fingerprint(), _spell().fingerprint())
	var spark: Spell = ResourceLoader.load("res://magiteknician/spells/spark.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	assert_eq(spark.fingerprint(), SpellLibrary.find(&"spark").fingerprint(), "read from its file again, it is the same")


func test_what_changes_nothing_in_a_duel_does_not_change_it() -> void:
	var renamed := _spell()
	renamed.id = &"another_bolt"
	renamed.display_name = "Another Bolt"
	renamed.description = "Said differently."
	renamed.school = Spell.School.ILLUSION
	renamed.rank = Spell.Rank.MASTER
	assert_eq(renamed.fingerprint(), _spell().fingerprint())


func test_anything_that_shapes_a_cast_changes_it() -> void:
	var changes := {
		"its cost": func (spell: Spell): spell.chi_cost = 13.0,
		"a tick": func (spell: Spell): spell.strokes[1].tick = 3,
		"a rune": func (spell: Spell): spell.strokes[2].rune = Rune.Type.DECAY,
		"where a rune sits": func (spell: Spell): spell.strokes[0].position = Vector2(1.0, -20.0),
		"a stroke fewer": func (spell: Spell): spell.strokes.remove_at(2),
		"an amount": func (spell: Spell): spell.effects[0].amount = 11.0,
		"a duration": func (spell: Spell): spell.effects[1].duration = 8.0,
		"a kind of effect": func (spell: Spell): spell.effects[0].kind = SpellEffect.Kind.HEAL,
		"an effect more": func (spell: Spell): spell.effects.append(SpellEffect.make(SpellEffect.Kind.BATTER, 4.0)),
	}
	var before := _spell().fingerprint()
	for what in changes:
		var changed := _spell()
		changes[what].call(changed)
		assert_ne(changed.fingerprint(), before, what)


# The recording

func test_a_recording_notes_each_spell_brought_once() -> void:
	var recording := _recording()
	assert_true(recording.knows_its_spells)
	assert_eq(recording.brought(), PackedStringArray(["spark", "fire_bolt", "ward"]), "the player's first")
	var ids: Array = recording.fingerprints.keys()
	ids.sort()
	assert_eq(ids, ["fire_bolt", "spark", "ward"])
	for id in ids:
		assert_eq(recording.fingerprints[id], SpellLibrary.find(StringName(id)).fingerprint())
	assert_eq(_ids(recording.changed_spells()), [])
	assert_eq(recording.spell_changes(), "", "nothing has changed, and nothing is said")


func test_the_fingerprints_are_kept_when_written_and_read() -> void:
	var recording := _recording()
	var read := DuelRecording.from_dict(JSON.parse_string(JSON.stringify(recording.to_dict())))
	assert_not_null(read)
	assert_true(read.knows_its_spells)
	assert_eq(read.fingerprints, recording.fingerprints)
	assert_eq(read.spell_changes(), "")


func test_a_recording_from_before_still_loads_and_does_not_know() -> void:
	var written := _recording().to_dict()
	written.erase("fingerprints")
	var older := DuelRecording.from_dict(written)
	assert_not_null(older, "it is still a recording")
	assert_false(older.knows_its_spells)
	assert_eq(older.problems(), PackedStringArray(), "and not a broken one")
	assert_eq(_ids(older.changed_spells()), [])
	assert_eq(older.spell_changes(), DuelRecording.UNKNOWN_CHANGES)
	assert_false(older.to_dict().has("fingerprints"), "written again, it does not pretend to know")


func test_fingerprints_that_are_not_written_properly_are_not_known() -> void:
	for spoiled: Variant in ["abc", 5, ["spark"], {"spark": 5}, {"": "abc"}, {"spark": ""}]:
		var written := _recording().to_dict()
		written["fingerprints"] = spoiled
		var read := DuelRecording.from_dict(written)
		assert_not_null(read, str(spoiled))
		if read == null:
			continue
		assert_false(read.knows_its_spells, str(spoiled))
		assert_eq(read.spell_changes(), DuelRecording.FINGERPRINTS_NOT_WRITTEN, "%s: it does not say it was recorded before they were noted" % [str(spoiled)])
		assert_eq(read.problems(), PackedStringArray(), "%s: it can still be watched" % [str(spoiled)])
		assert_eq(read.to_dict()["fingerprints"], spoiled, "%s: written again, it is as it was" % [str(spoiled)])


func test_a_spell_that_has_changed_is_named() -> void:
	var recording := _recording()
	recording.fingerprints["fire_bolt"] = NOT_NOW
	assert_eq(_ids(recording.changed_spells()), [&"fire_bolt"])
	assert_eq(recording.spell_changes(), "%s has changed since this duel was fought, and is played as it was then." % [_name(&"fire_bolt")])


func test_a_spell_that_has_changed_and_was_not_kept_is_played_as_it_is_now() -> void:
	var recording := _recording()
	recording.fingerprints["fire_bolt"] = NOT_NOW
	recording.definitions.erase("fire_bolt")
	assert_eq(recording.spell_changes(), "%s has changed since this duel was fought, and is played as it is now." % [_name(&"fire_bolt")])
	recording.fingerprints["ward"] = NOT_NOW
	assert_eq(recording.spell_changes(), "%s has changed since this duel was fought, and is played as it was then. %s has changed since this duel was fought, and is played as it is now." % [_name(&"ward"), _name(&"fire_bolt")])


func test_spells_that_have_changed_are_named_in_the_order_they_were_brought() -> void:
	var recording := _recording()
	recording.fingerprints["ward"] = NOT_NOW
	recording.fingerprints["fire_bolt"] = NOT_NOW
	assert_eq(_ids(recording.changed_spells()), [&"fire_bolt", &"ward"])
	assert_eq(recording.spell_changes(), "%s and %s have changed since this duel was fought, and are played as they were then." % [_name(&"fire_bolt"), _name(&"ward")])
	recording.fingerprints["spark"] = NOT_NOW
	assert_eq(recording.spell_changes(), "%s, %s and %s have changed since this duel was fought, and are played as they were then." % [_name(&"spark"), _name(&"fire_bolt"), _name(&"ward")])
	for id in ["spark", "fire_bolt", "ward"]:
		recording.definitions.erase(id)
	assert_eq(recording.spell_changes(), "%s, %s and %s have changed since this duel was fought, and are played as they are now." % [_name(&"spark"), _name(&"fire_bolt"), _name(&"ward")])


func test_a_spell_the_game_no_longer_has_is_not_said_to_have_changed() -> void:
	var recording := _recording()
	recording.fingerprints["no_such_spell"] = NOT_NOW
	assert_eq(_ids(recording.changed_spells()), [])
	assert_eq(recording.spell_changes(), "")


# In the game

func test_the_replays_menu_names_the_spells_that_have_changed() -> void:
	var changed := _recording("2026-09-28T21:30:05")
	changed.fingerprints["fire_bolt"] = NOT_NOW
	changed.keep_in(Session.replay_dir)
	_recording("2026-09-28T10:00:00").keep_in(Session.replay_dir)
	var older := _recording("2026-09-27T10:00:00")
	older.knows_its_spells = false
	older.keep_in(Session.replay_dir)
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	assert_eq(menu.list.get_child_count(), 3)
	menu.select(0)
	assert_true(menu.changes.visible)
	assert_eq(menu.changes.text, "%s has changed since this duel was fought, and is played as it was then." % [_name(&"fire_bolt")])
	assert_false(menu.watch_button.disabled, "it can still be watched")
	menu.select(1)
	assert_false(menu.changes.visible, "a recording whose spells are as they were says nothing of them")
	assert_eq(menu.changes.text, "")
	menu.select(2)
	assert_true(menu.changes.visible)
	assert_eq(menu.changes.text, DuelRecording.UNKNOWN_CHANGES)
	assert_false(menu.watch_button.disabled, "a recording from before can still be watched")


func test_the_replay_arena_says_which_spells_have_changed() -> void:
	var changed := _recording()
	changed.fingerprints["spark"] = NOT_NOW
	Session.replay = changed
	var arena: Node = add_managed(REPLAY_ARENA.instantiate())
	arena.player.set_process(false)
	assert_true(arena.changes.visible)
	assert_eq(arena.changes.text, "%s has changed since this duel was fought, and is played as it was then." % [_name(&"spark")])
	arena._on_again_pressed()
	assert_true(arena.changes.visible, "for as long as it plays")


func test_the_replay_arena_says_nothing_when_nothing_has_changed() -> void:
	Session.replay = _recording()
	var arena: Node = add_managed(REPLAY_ARENA.instantiate())
	arena.player.set_process(false)
	assert_false(arena.changes.visible)
	var older := _recording()
	older.knows_its_spells = false
	Session.replay = older
	var another: Node = add_managed(REPLAY_ARENA.instantiate())
	another.player.set_process(false)
	assert_false(another.changes.visible, "nor when it is not known")


func test_the_protocol_knows_nothing_of_recordings() -> void:
	# The duel is reached from the autoloads and uses the protocol, and the
	# recording depends on the autoloads. A protocol that named a recording
	# would make a cycle, which only the export check would find.
	var source := FileAccess.get_file_as_string("res://magiteknician/engine/net/duel_protocol.gd")
	assert_false(source.is_empty())
	for name in ["DuelRecord", "GuestRecorder", "ReplayPlayer"]:
		assert_false(name in source, name)
