extends TestCase
## The host of a versus duel sends the guest the spells that were brought,
## as it had them, and the guest's copy of the recording keeps them and is
## played with them.

const ARENA := preload("res://magiteknician/levels/versus_arena.tscn")

var host_link: FakeLink
var guest_link: FakeLink


func before_each() -> void:
	FakeLink.forget_hosts()
	forget_settings()
	forget_replays()
	_forget_versus()
	host_link = add_managed(FakeLink.new())
	guest_link = add_managed(FakeLink.new())


func after_each() -> void:
	FakeLink.forget_hosts()
	forget_settings()
	forget_replays()
	_forget_versus()


func _forget_versus() -> void:
	Session.versus_name = ""
	Session.versus_foe_name = ""
	Session.versus_spells = []
	Session.versus_foe_spells = []
	Session.versus_is_host = true


func _settle() -> void:
	for i in 3:
		guest_link.settle()
		host_link.settle()


func _arena(link: FakeLink, mine: String, theirs: String, hosting: bool) -> Node:
	Session.versus_name = mine
	Session.versus_foe_name = theirs
	Session.versus_is_host = hosting
	var arena: Node = ARENA.instantiate()
	arena.link = link
	add_managed(arena)
	arena.set_process(false)
	return arena


## Two arenas joined to each other: Hana hosting, Gil joined.
func _joined() -> Array:
	host_link.host()
	guest_link.join("127.0.0.1")
	_settle()
	return [_arena(host_link, "Hana", "Gil", true), _arena(guest_link, "Gil", "Hana", false)]


func _copy() -> GuestRecorder:
	return GuestRecorder.new(Duelist.new("Gil"), Duelist.new("Hana"))


func _mirror() -> DuelMirror:
	return DuelMirror.new(Duelist.new("Gil"), Duelist.new("Hana"))


## Spark as a host whose game has it costing 9 more had it.
func _hosts_spark() -> Spell:
	var written := DuelRecording.definition_of(SpellLibrary.find(&"spark"))
	written["chi_cost"] = float(written["chi_cost"]) + 9.0
	return DuelRecording.spell_from("spark", written)


## The host's Spark as it is sent, with `field` of it made `value`.
func _hosts_spark_with(field: String, value: Variant) -> Dictionary:
	var written := DuelRecording.definition_of(_hosts_spark())
	written[field] = value
	return written


func _sent(id: String, written: Dictionary) -> Variant:
	return DuelProtocol.through_json(DuelProtocol.definition(id, written))


# In the arena

func test_the_host_sends_each_spell_after_its_rules_and_before_its_notes() -> void:
	var arenas := _joined()
	var hosting: Node = arenas[0]
	hosting._process(3.1)
	var types := host_link.sent_types()
	var kept: Dictionary = hosting.recorder.recording.definitions
	assert_gt(kept.size(), 0, "the host's recording keeps the spells brought")
	assert_eq(types.count("definition"), kept.size(), "each in a message of its own")
	assert_gt(types.find("definition"), types.find("rules"), "after the rules they are checked against")
	assert_lt(types.rfind("definition"), types.find("noted"), "and before what was written down")
	_settle()
	var mine: DuelRecording = arenas[1].guest_recorder.recording
	var ids := mine.definitions.keys()
	ids.sort()
	var hosts := kept.keys()
	hosts.sort()
	assert_eq(ids, hosts, "the guest's copy keeps every one")
	for id: String in kept:
		var spell := mine.spell_named(id)
		assert_not_null(spell, id)
		if spell != null:
			assert_eq(spell.fingerprint(), hosting.recorder.recording.spell_named(id).fingerprint(), "%s as the host had it" % [id])
	assert_true(arenas[1].guest_recorder.is_whole)


# The guest's copy

func test_a_spell_the_guests_game_has_otherwise_is_kept_as_the_host_had_it() -> void:
	var mirror := _mirror()
	var copy := _copy()
	copy.watch(mirror)
	var spark := _hosts_spark()
	assert_true(mirror.receive(DuelProtocol.through_json(DuelProtocol.rules({"spark": spark.fingerprint()}))))
	assert_false(copy.recording.definitions.has("spark"), "this game has it otherwise, and has not been told how the host had it")
	assert_true(mirror.receive(_sent("spark", DuelRecording.definition_of(spark))))
	var kept := copy.recording.spell_named("spark")
	assert_not_null(kept)
	if kept == null:
		return
	assert_almost_eq(kept.chi_cost, spark.chi_cost, 1e-6, "it costs what it cost the host")
	assert_eq(kept.fingerprint(), spark.fingerprint())
	assert_ne(kept, SpellLibrary.find(&"spark"), "and is not this game's")
	assert_eq(copy.recording.spell_changes(), "%s has changed since this duel was fought, and is played as it was then." % [SpellLibrary.find(&"spark").display_name])
	assert_true(copy.is_whole)
	var read := DuelRecording.from_dict(DuelProtocol.through_json(copy.recording.to_dict()))
	assert_not_null(read)
	if read != null:
		assert_almost_eq(read.spell_named("spark").chi_cost, spark.chi_cost, 1e-6, "written and read again, it is still the host's")


func test_a_spell_that_is_not_the_one_the_rules_named_is_not_kept() -> void:
	var copy := _copy()
	var ours := SpellLibrary.find(&"spark")
	var theirs := DuelRecording.definition_of(_hosts_spark())
	assert_false(copy.take_definition("spark", DuelRecording.definition_of(ours)), "before the rules, nothing is known to check it by")
	assert_eq(copy.recording.definitions, {})
	assert_true(copy.take_fingerprints({"spark": ours.fingerprint()}))
	assert_false(copy.take_definition("spark", theirs), "its rules are not the ones the host noted")
	assert_eq(copy.recording.spell_named("spark").chi_cost, ours.chi_cost, "the spell as the rules named it is still kept")
	assert_false(copy.take_definition("ward", DuelRecording.definition_of(SpellLibrary.find(&"ward"))), "a spell the rules did not name")
	assert_false(copy.recording.definitions.has("ward"))
	assert_false(copy.take_definition("spark", "Spark"), "one that is not a spell")
	assert_true(copy.take_definition("spark", DuelRecording.definition_of(ours)))
	copy.finish(true, 12.0)
	assert_false(copy.take_definition("spark", DuelRecording.definition_of(ours)), "nor once the duel is over")
	assert_true(copy.is_whole, "nothing that was done is missing for any of it")


# The message

func test_a_spell_sent_that_is_not_written_properly_is_refused() -> void:
	var mirror := _mirror()
	var copy := _copy()
	copy.watch(mirror)
	var spark := _hosts_spark()
	assert_true(mirror.receive(DuelProtocol.through_json(DuelProtocol.rules({"spark": spark.fingerprint()}))))
	var sound := DuelRecording.definition_of(spark)
	var stroke: Dictionary = sound["strokes"][0]
	var too_many_strokes := []
	for i in DuelProtocol.MAX_SPELL_STROKES + 1:
		too_many_strokes.append(stroke)
	var too_many_effects := []
	for i in DuelProtocol.MAX_SPELL_EFFECTS + 1:
		too_many_effects.append({"kind": int(SpellEffect.Kind.DAMAGE), "amount": 1.0, "duration": 0.0})
	for spoiled in [
		{"type": "definition"},
		{"type": "definition", "spell": sound},
		{"type": "definition", "id": 5, "spell": sound},
		{"type": "definition", "id": "no_such_spell", "spell": sound},
		{"type": "definition", "id": "spark"},
		{"type": "definition", "id": "spark", "spell": "Spark"},
		{"type": "definition", "id": "spark", "spell": _hosts_spark_with("name", "a".repeat(DuelProtocol.MAX_SPELL_NAME_LENGTH + 1))},
		{"type": "definition", "id": "spark", "spell": _hosts_spark_with("name", 5)},
		{"type": "definition", "id": "spark", "spell": _hosts_spark_with("strokes", [])},
		{"type": "definition", "id": "spark", "spell": _hosts_spark_with("strokes", "all of them")},
		{"type": "definition", "id": "spark", "spell": _hosts_spark_with("strokes", too_many_strokes)},
		{"type": "definition", "id": "spark", "spell": _hosts_spark_with("effects", null)},
		{"type": "definition", "id": "spark", "spell": _hosts_spark_with("effects", too_many_effects)},
	]:
		assert_gt(DuelProtocol.problems(spoiled).size(), 0, str(spoiled))
		assert_false(mirror.receive(spoiled), "the guest refuses %s" % [str(spoiled)])
	# The right shape, and still not a spell that can be cast.
	var backwards: Array = sound["strokes"].duplicate(true)
	backwards.reverse()
	for spoiled in [
		_hosts_spark_with("strokes", [{"rune": 40, "tick": 0, "x": 0.0, "y": 0.0}]),
		_hosts_spark_with("strokes", backwards),
		_hosts_spark_with("chi_cost", -1.0),
		_hosts_spark_with("effects", [{"kind": 99, "amount": 1.0, "duration": 0.0}]),
	]:
		var message: Variant = _sent("spark", spoiled)
		assert_eq(DuelProtocol.problems(message), PackedStringArray(), "its shape is the protocol's to check: %s" % [str(spoiled)])
		assert_false(mirror.receive(message), "and whether it can be cast the recording's: %s" % [str(spoiled)])
	assert_false(copy.recording.definitions.has("spark"), "nothing spoiled is kept")
	assert_true(copy.is_whole, "and nothing that was done is missing")
	assert_true(mirror.receive(_sent("spark", sound)))
	assert_true(copy.recording.definitions.has("spark"), "the sound one is")


func test_the_host_cuts_a_long_name() -> void:
	var written := _hosts_spark_with("name", "A Spark of Quite Unreasonable Length, Really")
	var message: Variant = _sent("spark", written)
	assert_eq(DuelProtocol.problems(message), PackedStringArray())
	assert_eq(String(message["spell"]["name"]).length(), DuelProtocol.MAX_SPELL_NAME_LENGTH)
	assert_eq(written["name"], "A Spark of Quite Unreasonable Length, Really", "what it was given is left as it was")


func test_every_spell_fits_in_a_message_of_its_own() -> void:
	for spell in SpellLibrary.all():
		var id := String(spell.id)
		var message := DuelProtocol.definition(id, DuelRecording.definition_of(spell))
		var arrived: Variant = DuelProtocol.through_json(message)
		assert_eq(DuelProtocol.problems(arrived), PackedStringArray(), id)
		assert_eq(arrived["spell"]["name"], spell.display_name, "%s: no spell of the game has its name cut" % [id])
		assert_lt(JSON.stringify(message).to_utf8_buffer().size(), NetLink.MAX_MESSAGE_BYTES / 4, "%s is well under the largest message" % [id])
		var kept := DuelRecording.spell_from(id, arrived["spell"])
		assert_not_null(kept, id)
		if kept != null:
			assert_eq(kept.fingerprint(), spell.fingerprint(), "%s arrives with the same rules" % [id])
	assert_eq(DuelProtocol.VERSION, 1, "a guest that does not know the message passes it over, so the versions can still duel")
