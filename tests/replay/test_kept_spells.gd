extends TestCase
## A recording keeps the spells that were brought, as they were, and is
## played with them: a spell tuned since does not change how it plays.

const REPLAY_ARENA := preload("res://magiteknician/levels/replay_arena.tscn")
const PATH := "user://test_kept_spells.json"
## More turns than any recording here takes to play, so that one that
## never ends fails its test instead of holding up the suite.
const MOST_TURNS := 200_000
## A fingerprint that no spell has.
const NOT_NOW := "0000000000000000"

# Each effect of the game's spells that has been tuned here, and the
# amount it had, to be put back.
var _tuned: Dictionary = {}


func before_each() -> void:
	forget_settings()
	forget_replays()


func after_each() -> void:
	_untune()
	forget_settings()
	forget_replays()
	Session.replay = null
	DirAccess.remove_absolute(PATH)


## Makes every blow of every spell in the game three times as hard, as
## tuning the game might.
func _tune() -> void:
	for spell in SpellLibrary.all():
		for effect in spell.effects:
			if effect != null and effect.kind == SpellEffect.Kind.DAMAGE and not _tuned.has(effect):
				_tuned[effect] = effect.amount
				effect.amount *= 3.0


func _untune() -> void:
	for effect: SpellEffect in _tuned:
		effect.amount = _tuned[effect]
	_tuned.clear()


## A spell made here, which the game does not have.
func _test_bolt() -> Spell:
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
## opponent Spark and Ward, with them kept as they are now.
func _recording() -> DuelRecording:
	var recording := DuelRecording.new()
	recording.recorded_at = "2026-09-28T21:30:05"
	recording.sides[DuelRecording.PLAYER] = {"name": "You", "spells": ["spark", "fire_bolt"]}
	recording.sides[DuelRecording.OPPONENT] = {"name": "Rizzle Dram", "spells": ["spark", "ward"]}
	recording.events.append({"t": 0.0, "side": 0, "kind": int(DuelRecording.Kind.PREPARE), "spell": "spark"})
	recording.winner = DuelRecording.PLAYER
	recording.seconds = 10.0
	recording.note_spells()
	return recording


func _through_json(recording: DuelRecording) -> DuelRecording:
	return DuelRecording.from_dict(JSON.parse_string(JSON.stringify(recording.to_dict())))


func _name(id: StringName) -> String:
	return SpellLibrary.find(id).display_name


## A duel between two NPCs, played out with nobody watching but a
## recorder. Returns the recording and what was said of each cast.
func _fight(rng_seed: int) -> Array:
	var duel: Duel = add_managed(Duel.new())
	duel.set_process(false)
	var circles: Array[SpellCircle] = []
	var casters: Array[NpcCaster] = []
	var sides: Array[Opponent] = [
		load("res://magiteknician/opponents/mary_farwell.tres"),
		load("res://magiteknician/opponents/morellis_kingston.tres"),
	]
	for side in sides:
		var circle := SpellCircle.new()
		duel.add_child(circle)
		circle.set_process(false)
		circle.hide()
		circles.append(circle)
		var caster := NpcCaster.new()
		duel.add_child(caster)
		caster.profile = side.profile
		caster.rng.seed = hash([rng_seed, casters.size()])
		casters.append(caster)
	duel.setup(sides[0].make_duelist(), sides[1].make_duelist(), circles[0], circles[1], casters[1], casters[0])
	var recorder := DuelRecorder.new()
	recorder.watch(duel, "duel", sides[1].title)
	duel.begin()
	for step in ceili(240.0 * 30.0):
		if duel.is_over():
			break
		duel.advance(1.0 / 30.0)
		if step % 300 == 299:
			await get_tree().process_frame
	# What was said is taken now, before any spell is tuned.
	return [recorder.so_far(), _lines(duel)]


## Plays `recording` to its end and returns the player that played it.
func _play(recording: DuelRecording) -> ReplayPlayer:
	var player: ReplayPlayer = add_managed(ReplayPlayer.new())
	player.set_process(false)
	var circles: Array[SpellCircle] = []
	for i in 2:
		var circle := SpellCircle.new()
		player.add_child(circle)
		circle.set_process(false)
		circle.hide()
		circles.append(circle)
	player.setup(recording, circles[0], circles[1])
	player.begin()
	var turns := 0
	while not player.is_over() and turns < MOST_TURNS:
		player.advance(1.0 / 60.0)
		turns += 1
		if turns % 600 == 0:
			await get_tree().process_frame
	return player


func _lines(duel: Duel) -> Array:
	return duel.outcomes.map(func (outcome): return outcome.describe())


# What is kept

func test_every_spell_is_kept_as_it_is() -> void:
	for spell in SpellLibrary.all():
		var written: Variant = JSON.parse_string(JSON.stringify(DuelRecording.definition_of(spell)))
		var kept := DuelRecording.spell_from(String(spell.id), written)
		assert_not_null(kept, String(spell.id))
		if kept == null:
			continue
		assert_eq(kept.fingerprint(), spell.fingerprint(), "%s has the same rules, read back" % [spell.id])
		assert_eq(kept.display_name, spell.display_name)
		assert_eq(kept.id, spell.id)
		assert_ne(kept, spell, "it is a spell of its own")


func test_a_recording_keeps_every_spell_brought() -> void:
	var recording := _recording()
	var ids: Array = recording.definitions.keys()
	ids.sort()
	assert_eq(ids, ["fire_bolt", "spark", "ward"])
	for id in ids:
		assert_eq(recording.spell_named(id).fingerprint(), SpellLibrary.find(StringName(id)).fingerprint())
		assert_ne(recording.spell_named(id), SpellLibrary.find(StringName(id)), "a copy, which tuning the game does not reach")
	assert_eq(recording.spell_named("fire_bolt"), recording.spell_named("fire_bolt"), "the same spell each time")
	assert_eq(recording.duelist(DuelRecording.PLAYER).spellbook.spells[1], recording.spell_named("fire_bolt"))
	assert_eq(recording.problems(), PackedStringArray())
	var read := _through_json(recording)
	assert_not_null(read)
	assert_eq(read.definitions.keys().size(), 3, "and they are written and read")
	assert_eq(read.spell_named("ward").fingerprint(), SpellLibrary.find(&"ward").fingerprint())
	assert_eq(int(recording.to_dict()["version"]), DuelRecording.VERSION)


func test_a_tuned_spell_does_not_change_a_replay() -> void:
	var fought: Array = await _fight(3)
	var recording: DuelRecording = fought[0]
	var lines: Array = fought[1]
	assert_gt(lines.size(), 10)
	assert_eq(recording.write(PATH), OK)
	_tune()
	var player: ReplayPlayer = await _play(recording)
	assert_eq(_lines(player.duel), lines, "cast for cast, as it was fought")
	var read := DuelRecording.read(PATH)
	assert_not_null(read)
	var again: ReplayPlayer = await _play(read)
	assert_eq(_lines(again.duel), lines, "and so when it has been written and read")
	# Every blow was tuned, so more than one spell has changed, and they are
	# spoken of together.
	assert_true("as it was then" in read.spell_changes() or "as they were then" in read.spell_changes(), read.spell_changes())
	assert_false("as it is now" in read.spell_changes() or "as they are now" in read.spell_changes(), read.spell_changes())


func test_a_recording_from_before_plays_its_spells_as_they_are_now() -> void:
	var fought: Array = await _fight(3)
	var lines: Array = fought[1]
	var written: Dictionary = fought[0].to_dict()
	written["version"] = 1
	written.erase("definitions")
	var older := DuelRecording.from_dict(written)
	assert_not_null(older, "a recording of the first shape is still read")
	assert_eq(older.definitions, {})
	assert_eq(older.problems(), PackedStringArray())
	_tune()
	var player: ReplayPlayer = await _play(older)
	assert_ne(_lines(player.duel), lines, "its spells are as they are now")
	assert_true("as it is now" in older.spell_changes() or "as they are now" in older.spell_changes(), older.spell_changes())
	assert_false("as it was then" in older.spell_changes() or "as they were then" in older.spell_changes(), older.spell_changes())


func test_a_recording_of_the_first_shape_can_be_read_or_says_what_is_wrong() -> void:
	var written := _recording().to_dict()
	written["version"] = 1
	written.erase("definitions")
	DirAccess.make_dir_recursive_absolute(Session.replay_dir)
	var path := Session.replay_dir.path_join("first_shape.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(written))
	file.close()
	assert_not_null(DuelRecording.read(path))
	assert_eq(DuelRecording.why_unreadable(path), "")
	written.erase("sides")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(written))
	file.close()
	assert_null(DuelRecording.read(path))
	assert_eq(DuelRecording.why_unreadable(path), DuelRecording.DAMAGED_IN_PART, "it is damaged, and not of a shape this one no longer reads")
	assert_null(DuelRecording.from_dict({"version": 0, "sides": [{}, {}], "events": []}))


func test_a_recording_written_again_keeps_the_shape_it_plays_by() -> void:
	var written := _recording().to_dict()
	written["version"] = 1
	written.erase("definitions")
	var older := DuelRecording.from_dict(written)
	var again := DuelRecording.from_dict(older.to_dict())
	assert_not_null(again)
	assert_eq(again.definitions, {}, "one that kept no spells is still played with them as they are now")


func test_a_spell_the_game_no_longer_has_is_played_as_it_was_kept() -> void:
	var recording := _recording()
	var bolt := _test_bolt()
	recording.sides[DuelRecording.PLAYER]["spells"].append("test_bolt")
	recording.fingerprints["test_bolt"] = bolt.fingerprint()
	recording.keep_definition(bolt)
	recording.events.append({"t": 1.0, "side": 0, "kind": int(DuelRecording.Kind.PREPARE), "spell": "test_bolt"})
	var read := _through_json(recording)
	assert_not_null(read)
	assert_eq(read.problems(), PackedStringArray(), "it can be played")
	var kept := read.spell_named("test_bolt")
	assert_not_null(kept)
	if kept != null:
		assert_eq(kept.fingerprint(), bolt.fingerprint())
		assert_eq(kept.display_name, "Test Bolt")
	assert_true(read.duelist(DuelRecording.PLAYER).spellbook.knows(&"test_bolt"))
	assert_eq(read.spell_changes(), "Test Bolt is no longer in the game, and is played as it was then.")
	var unkept := _recording()
	unkept.events.append({"t": 1.0, "side": 0, "kind": int(DuelRecording.Kind.PREPARE), "spell": "test_bolt"})
	assert_true("There is no spell with the id 'test_bolt'." in unkept.problems(), "one that was not kept cannot be played")


func test_a_spell_laid_out_that_was_not_brought_is_kept_too() -> void:
	var duel: Duel = add_managed(Duel.new())
	duel.set_process(false)
	var circles: Array[SpellCircle] = []
	for i in 2:
		var circle := SpellCircle.new()
		duel.add_child(circle)
		circle.set_process(false)
		circle.hide()
		circles.append(circle)
	var casters: Array[ReplayCaster] = [ReplayCaster.new(), ReplayCaster.new()]
	for caster in casters:
		duel.add_child(caster)
	var me := Duelist.new("You")
	me.spellbook = Spellbook.of([&"spark"])
	duel.setup(me, Duelist.new("Rizzle Dram"), circles[0], circles[1], casters[1], casters[0])
	var recorder := DuelRecorder.new()
	recorder.watch(duel)
	duel.begin()
	circles[0].prepare(SpellLibrary.find(&"ward"))
	assert_true(recorder.recording.definitions.has("ward"))
	assert_eq(recorder.recording.fingerprints.get("ward"), SpellLibrary.find(&"ward").fingerprint())


# What is not written properly

func test_a_kept_spell_that_is_not_written_properly_is_not_played() -> void:
	var base: Dictionary = _recording().definitions["fire_bolt"]
	var spoilings := {
		"not a spell": func (_kept: Dictionary): return "a bolt of fire",
		"no strokes": func (kept: Dictionary): kept["strokes"] = []; return kept,
		"strokes that are not a list": func (kept: Dictionary): kept["strokes"] = "many"; return kept,
		"a stroke that is not one": func (kept: Dictionary): kept["strokes"][0] = 5; return kept,
		"a rune there is none of": func (kept: Dictionary): kept["strokes"][0]["rune"] = 40; return kept,
		"a tick below 0": func (kept: Dictionary): kept["strokes"][0]["tick"] = -1; return kept,
		"a tick that is not whole": func (kept: Dictionary): kept["strokes"][0]["tick"] = 0.5; return kept,
		"a place that is not a number": func (kept: Dictionary): kept["strokes"][0]["x"] = "left"; return kept,
		"a first tick that is not 0": func (kept: Dictionary): kept["strokes"] = [{"rune": 0, "tick": 3, "x": 0.0, "y": 0.0}]; return kept,
		"no cost": func (kept: Dictionary): kept.erase("chi_cost"); return kept,
		"a cost below 0": func (kept: Dictionary): kept["chi_cost"] = -1.0; return kept,
		"no effects": func (kept: Dictionary): kept.erase("effects"); return kept,
		"effects that are not a list": func (kept: Dictionary): kept["effects"] = "boom"; return kept,
		"an effect with no duration": func (kept: Dictionary): kept["effects"] = [{"kind": 0, "amount": 5.0}]; return kept,
		"an effect of no kind": func (kept: Dictionary): kept["effects"] = [{"kind": 99, "amount": 5.0, "duration": 0.0}]; return kept,
		"an amount below 0": func (kept: Dictionary): kept["effects"] = [{"kind": 0, "amount": -5.0, "duration": 0.0}]; return kept,
		"a duration that is not a number": func (kept: Dictionary): kept["effects"] = [{"kind": 0, "amount": 5.0, "duration": "long"}]; return kept,
	}
	for what in spoilings:
		var spoiled: Variant = spoilings[what].call(base.duplicate(true))
		var written := _recording().to_dict()
		written["definitions"]["fire_bolt"] = spoiled
		var read := DuelRecording.from_dict(written)
		assert_not_null(read, "%s: it is still a recording" % [what])
		if read == null:
			continue
		assert_true(DuelRecording.SPELL_NOT_WRITTEN % ["fire_bolt"] in read.problems(), "%s: %s" % [what, " ".join(read.problems())])
		assert_null(read.spell_named("fire_bolt"), "%s: and it is not played as it is now in its place" % [what])
		assert_eq(read.to_dict()["definitions"]["fire_bolt"], spoiled, "%s: written again, it is as it was" % [what])


func test_spells_not_kept_as_spells_at_all_are_not_played() -> void:
	for spoiled: Variant in ["all of them", [1, 2], {5: {}}, {"": {}}]:
		var written := _recording().to_dict()
		written["definitions"] = spoiled
		var read := DuelRecording.from_dict(written)
		assert_not_null(read, str(spoiled))
		if read == null:
			continue
		assert_true(DuelRecording.SPELLS_NOT_WRITTEN in read.problems(), "%s: %s" % [str(spoiled), " ".join(read.problems())])
		assert_eq(read.to_dict()["definitions"], spoiled, "%s: written again, it is as it was" % [str(spoiled)])


func test_a_name_that_is_not_text_is_the_id() -> void:
	var written: Dictionary = DuelRecording.definition_of(SpellLibrary.find(&"spark"))
	written["name"] = 5
	var kept := DuelRecording.spell_from("spark", written)
	assert_not_null(kept, "its name changes nothing in a duel")
	if kept != null:
		assert_eq(kept.display_name, "spark")


# The guest's copy

func test_the_guests_copy_keeps_the_spells_its_game_has_as_the_host_had_them() -> void:
	var copy := GuestRecorder.new(Duelist.new("Gil"), Duelist.new("Hana"))
	var spark := SpellLibrary.find(&"spark")
	assert_true(copy.take_fingerprints({"spark": spark.fingerprint(), "ward": NOT_NOW}))
	assert_true(copy.recording.definitions.has("spark"), "as the host had it")
	assert_eq(copy.recording.spell_named("spark").fingerprint(), spark.fingerprint())
	assert_false(copy.recording.definitions.has("ward"), "the host had it otherwise, and how is not known here")
	assert_eq(copy.recording.spell_named("ward"), SpellLibrary.find(&"ward"), "so it is played as it is now")
	assert_eq(copy.recording.spell_changes(), "%s has changed since this duel was fought, and is played as it is now." % [_name(&"ward")])


# In the game

func test_the_replay_arena_says_a_spell_the_game_no_longer_has_is_played_as_it_was() -> void:
	var recording := _recording()
	var bolt := _test_bolt()
	recording.fingerprints["test_bolt"] = bolt.fingerprint()
	recording.keep_definition(bolt)
	Session.replay = recording
	var arena: Node = add_managed(REPLAY_ARENA.instantiate())
	arena.player.set_process(false)
	assert_true(arena.changes.visible)
	assert_eq(arena.changes.text, "Test Bolt is no longer in the game, and is played as it was then.")
