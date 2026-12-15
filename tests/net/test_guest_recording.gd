extends TestCase
## The guest of a versus duel keeps a recording of it: the host's, sent a
## thing at a time as it is written down, and turned round.

const ARENA := preload("res://magiteknician/levels/versus_arena.tscn")
const REPLAYS_MENU := preload("res://magiteknician/menus/replays_menu.tscn")
const REPLAY_ARENA := preload("res://magiteknician/levels/replay_arena.tscn")
# Casts here are made in no time at all, and the host will not believe a
# cast that claims to have taken longer than it has been since it began.
const BEAT := 100_000

var host_link: FakeLink
var guest_link: FakeLink
var clock: int


func before_each() -> void:
	FakeLink.forget_hosts()
	forget_settings()
	forget_replays()
	_forget_versus()
	host_link = add_managed(FakeLink.new())
	guest_link = add_managed(FakeLink.new())
	clock = 1_000_000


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


## The same, with the countdown over.
func _duelling() -> Array:
	var arenas := _joined()
	arenas[0]._process(3.1)
	_settle()
	for arena in arenas:
		arena.player_circle.accepts_input = false
	return arenas


## Casts Spark on `arena`'s circle. Unless `lay_out` is false the spell is
## laid out first; if it is not, the circle has to have it already.
func _spark(arena: Node, lay_out: bool = true) -> void:
	var spark := SpellLibrary.find(&"spark")
	if lay_out:
		arena.player_circle.prepare(spark)
	for stroke in spark.strokes:
		arena.player_circle.strike(stroke.rune, stroke.position, clock + stroke.tick * BEAT)
		_settle()
	clock += 10_000_000


## A duel fought to its end. Gil casts Spark, and Hana casts it twice, the
## second time without laying it out again, and wins.
func _fought() -> Array:
	return _fight_out(_duelling())


## Fights the duel between `arenas`, its countdown over, to its end, as
## _fought() does.
func _fight_out(arenas: Array) -> Array:
	var hosting: Node = arenas[0]
	_spark(arenas[1])
	hosting._process(0.5)
	_settle()
	_spark(hosting)
	hosting._process(0.5)
	_settle()
	# Set by hand, which no recording knows of. What the two recordings
	# are held to is each other, and the casts as they were judged.
	hosting.foe.health = 1.0
	_spark(hosting, false)
	_settle()
	return arenas


## The recordings that were kept, under "host" and "guest".
func _kept() -> Dictionary:
	var kept := {}
	for recording in DuelRecording.all_in(Session.replay_dir):
		kept["guest" if recording.as_guest else "host"] = recording
	return kept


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
	while not player.is_over() and turns < 10_000:
		player.advance(1.0 / 60.0)
		turns += 1
	return player


func _lines(duel: Duel) -> Array:
	return duel.outcomes.map(func (outcome): return outcome.describe())


# In the arena

func test_the_guest_keeps_a_recording_of_the_duel() -> void:
	var arenas := _fought()
	var live: Duel = arenas[0].host.duel
	assert_true(live.is_over(), "the duel was fought to its end")
	assert_true(arenas[1].is_over)
	assert_eq(DuelRecording.all_in(Session.replay_dir).size(), 2, "one on each side")
	var kept := _kept()
	if not (kept.has("host") and kept.has("guest")):
		fail("both sides should have kept a recording")
		return
	var mine: DuelRecording = kept["guest"]
	assert_eq(mine.occasion, "versus")
	assert_eq(mine.name_of(DuelRecording.PLAYER), "Gil", "the guest is the player of its own recording")
	assert_eq(mine.name_of(DuelRecording.OPPONENT), "Hana")
	assert_eq(mine.winner, DuelRecording.OPPONENT)
	assert_eq(mine.title(), "Defeat against Hana, as the guest")
	assert_eq(kept["host"].title(), "Victory against Gil, as the host")
	assert_eq(mine.game_version, SelfCheck.version())
	assert_eq(mine.problems(), PackedStringArray())
	assert_almost_eq(mine.seconds, kept["host"].seconds, 1e-4, "it lasted as long on both sides")
	assert_gt(mine.mean_quality, 0.0)
	assert_almost_eq(mine.mean_quality, live.opponent_mean_quality(), 1e-4, "and Gil cast as well as the host judged")


func test_the_guests_recording_is_the_hosts_turned_round() -> void:
	_fought()
	var kept := _kept()
	if not (kept.has("host") and kept.has("guest")):
		fail("both sides should have kept a recording")
		return
	var hosts: DuelRecording = kept["host"]
	var mine: DuelRecording = kept["guest"]
	assert_eq(mine.events.size(), hosts.events.size())
	for i in mini(mine.events.size(), hosts.events.size()):
		assert_eq(int(mine.events[i]["side"]), 1 - int(hosts.events[i]["side"]))
		assert_eq(int(mine.events[i]["kind"]), int(hosts.events[i]["kind"]))
		assert_almost_eq(float(mine.events[i]["t"]), float(hosts.events[i]["t"]), 1e-6)
		if int(hosts.events[i]["kind"]) == DuelRecording.Kind.STRIKE:
			assert_eq(int(mine.events[i]["usec"]), int(hosts.events[i]["usec"]))


func test_the_guests_recording_plays_out_as_the_hosts() -> void:
	var arenas := _fought()
	var live: Duel = arenas[0].host.duel
	assert_eq(live.outcomes.size(), 3)
	var kept := _kept()
	if not (kept.has("host") and kept.has("guest")):
		fail("both sides should have kept a recording")
		return
	var hosts := _play(kept["host"])
	var guests := _play(kept["guest"])
	assert_true(guests.is_over())
	assert_eq(_lines(guests.duel), _lines(hosts.duel), "cast for cast")
	assert_eq(guests.duel.outcomes.size(), 3, "Hana's second Spark too, which she cast without laying it out again")
	for i in mini(live.outcomes.size(), guests.duel.outcomes.size()):
		# The recording is played with the spells it kept, which are copies.
		assert_eq(guests.duel.outcomes[i].spell.id, live.outcomes[i].spell.id)
		assert_eq(guests.duel.outcomes[i].spell.fingerprint(), live.outcomes[i].spell.fingerprint())
		assert_eq(guests.duel.outcomes[i].result.grade, live.outcomes[i].result.grade)
		assert_almost_eq(guests.duel.outcomes[i].result.quality, live.outcomes[i].result.quality, 1e-6)
	assert_eq(guests.duel.player.display_name, "Gil", "with the guest on the player's side")
	assert_almost_eq(guests.duel.player.health, hosts.duel.opponent.health, 0.001)
	assert_almost_eq(guests.duel.opponent.health, hosts.duel.player.health, 0.001)
	assert_almost_eq(guests.duel.player.chi, hosts.duel.opponent.chi, 0.01)
	assert_almost_eq(guests.duel.elapsed_seconds, hosts.duel.elapsed_seconds, 0.001)


func test_watching_it_names_each_cast_of_the_host() -> void:
	_fought()
	var kept := _kept()
	if not kept.has("guest"):
		fail("the guest should have kept a recording")
		return
	Session.replay = kept["guest"]
	var arena: Node = add_managed(REPLAY_ARENA.instantiate())
	arena.player.set_process(false)
	var named := []
	arena.opponent_circle.cast_started.connect(func (_spell): named.append(arena.hud.opponent_spell.text))
	var turns := 0
	while not arena.player.is_over() and turns < 10_000:
		arena.player.advance(1.0 / 30.0)
		turns += 1
	var spark := SpellLibrary.find(&"spark").display_name
	assert_eq(named, [spark, spark], "Hana's second Spark too, which she cast without laying it out again")


func test_the_host_sends_what_it_writes_down_once_the_duel_has_begun() -> void:
	var arenas := _joined()
	var hosting: Node = arenas[0]
	var joining: Node = arenas[1]
	hosting._process(1.0)
	assert_eq(host_link.sent_types(), [], "nothing in the countdown, when the guest may not be listening")
	hosting._process(2.1)
	var types := host_link.sent_types()
	assert_eq(types.slice(0, 2), ["go", "snapshot"])
	assert_gt(hosting.recorder.recording.events.size(), 0, "the spell laid out in the countdown was written down")
	assert_eq(types.count("noted"), hosting.recorder.recording.events.size(), "and goes once the duel has begun")
	_settle()
	assert_eq(joining.guest_recorder.recording.events.size(), hosting.recorder.recording.events.size())
	joining.player_circle.accepts_input = false
	_spark(joining)
	assert_eq(joining.guest_recorder.recording.events.size(), hosting.recorder.recording.events.size(), "and the rest as it is written")
	assert_true(joining.guest_recorder.is_whole)


func test_a_duel_the_host_leaves_is_recorded_on_neither_side() -> void:
	var arenas := _duelling()
	_spark(arenas[1])
	assert_gt(arenas[1].guest_recorder.recording.events.size(), 0, "the guest had been told of it")
	arenas[0].leave()
	_settle()
	assert_true(arenas[1].is_over)
	assert_eq(DuelRecording.all_in(Session.replay_dir).size(), 0, "a duel that is left is not recorded, as one against an NPC is not")


func test_a_duel_the_guest_leaves_is_recorded_on_neither_side() -> void:
	var arenas := _duelling()
	_spark(arenas[1])
	arenas[1].leave()
	_settle()
	assert_true(arenas[0].is_over)
	assert_eq(DuelRecording.all_in(Session.replay_dir).size(), 0)


func test_the_guests_recording_is_kept_before_a_rematch_is_asked_for() -> void:
	var arenas := _fought()
	assert_true(_kept().has("guest"), "kept as the duel ended")
	for arena in arenas:
		arena.ask_for_a_rematch()
		_settle()
	for arena in arenas:
		assert_eq(arena._destination, Session.VERSUS_ARENA_SCENE)
	assert_eq(DuelRecording.all_in(Session.replay_dir).size(), 2, "and going to fight again loses nothing")


func test_a_duel_that_could_not_be_recorded_says_so_on_both_sides() -> void:
	allow_errors = true
	var kept_dir := Session.replay_dir
	var blocker := "user://test_not_a_folder_versus"
	var file := FileAccess.open(blocker, FileAccess.WRITE)
	file.store_string("in the way")
	file.close()
	Session.replay_dir = blocker.path_join("replays")
	var arenas := _fought()
	Session.replay_dir = kept_dir
	DirAccess.remove_absolute(blocker)
	for arena in arenas:
		assert_true(arena.is_over)
		var body: String = arena.hud.overlay.body.text
		assert_true("This duel could not be recorded" in body, body)
	assert_eq(DuelRecording.all_in(Session.replay_dir).size(), 0)


func test_a_guest_whose_copy_was_not_whole_is_told() -> void:
	var arenas := _duelling()
	arenas[1].guest_recorder.is_whole = false
	_fight_out(arenas)
	assert_true(arenas[1].is_over)
	assert_true(GuestRecorder.NOT_WHOLE_TEXT in arenas[1].hud.overlay.body.text, arenas[1].hud.overlay.body.text)
	assert_false(GuestRecorder.NOT_WHOLE_TEXT in arenas[0].hud.overlay.body.text, "the host's was kept")
	assert_false("could not be recorded" in arenas[0].hud.overlay.body.text)
	assert_eq(DuelRecording.all_in(Session.replay_dir).size(), 1, "only the host's")


func test_the_replays_menu_says_which_side_you_were_on() -> void:
	_fought()
	var menu: Node = add_managed(REPLAYS_MENU.instantiate())
	assert_eq(menu.list.get_child_count(), 2)
	var headings := []
	for i in menu.list.get_child_count():
		menu.select(i)
		headings.append(menu.heading.text)
	headings.sort()
	assert_eq(headings, ["Defeat against Hana, as the guest", "Victory against Gil, as the host"])


# The copy

func _copy() -> GuestRecorder:
	return GuestRecorder.new(Duelist.new("Gil"), Duelist.new("Hana"))


func _prepare(t: float, side: int) -> Dictionary:
	return {"t": t, "side": side, "kind": int(DuelRecording.Kind.PREPARE), "spell": "spark"}


func test_the_host_is_the_opponent_of_the_copy() -> void:
	var copy := _copy()
	var given := []
	copy.finished.connect(func (recording): given.append(recording))
	assert_true(copy.take(_prepare(0.0, DuelRecording.PLAYER)))
	assert_true(copy.take(_prepare(1.5, DuelRecording.OPPONENT)))
	assert_eq(int(copy.recording.events[0]["side"]), DuelRecording.OPPONENT)
	assert_eq(int(copy.recording.events[1]["side"]), DuelRecording.PLAYER)
	copy.finish(false, 9.5, 0.8)
	copy.finish(true, 12.0)
	assert_eq(given.size(), 1, "once")
	var recording: DuelRecording = given[0]
	assert_eq(recording.winner, DuelRecording.OPPONENT)
	assert_almost_eq(recording.seconds, 9.5)
	assert_almost_eq(recording.mean_quality, 0.8)
	assert_true(recording.as_guest)
	assert_eq(recording.occasion, "versus")
	assert_eq(recording.name_of(DuelRecording.PLAYER), "Gil")


func test_a_guest_whose_host_sent_nothing_keeps_nothing() -> void:
	var copy := _copy()
	var given := []
	copy.finished.connect(func (recording): given.append(recording))
	copy.finish(true, 12.0)
	assert_eq(given.size(), 0, "a host from before there were copies sends none")


func test_a_copy_with_something_missing_is_not_kept() -> void:
	var copy := _copy()
	var given := []
	copy.finished.connect(func (recording): given.append(recording))
	assert_true(copy.take(_prepare(0.0, DuelRecording.PLAYER)))
	assert_false(copy.take({"t": 0.5, "side": 5, "kind": 0}))
	assert_false(copy.is_whole)
	copy.finish(true, 12.0)
	assert_eq(given.size(), 0)


func test_what_is_out_of_order_is_not_taken() -> void:
	var copy := _copy()
	assert_true(copy.take(_prepare(2.0, DuelRecording.PLAYER)))
	assert_false(copy.take(_prepare(1.0, DuelRecording.PLAYER)))
	assert_false(copy.is_whole)
	assert_eq(copy.recording.events.size(), 1)


func test_a_note_the_guest_refuses_leaves_its_copy_unkept() -> void:
	var mirror := DuelMirror.new(Duelist.new("Gil"), Duelist.new("Hana"))
	var copy := _copy()
	copy.watch(mirror)
	var given := []
	copy.finished.connect(func (recording): given.append(recording))
	assert_true(mirror.receive(DuelProtocol.noted(_prepare(0.0, DuelRecording.PLAYER))))
	assert_true(copy.is_whole)
	assert_false(mirror.receive({"type": "noted", "event": {"t": 0.5, "side": 0, "kind": 9}}), "a kind this version does not know")
	assert_false(copy.is_whole, "the copy now has a piece missing")
	assert_eq(copy.recording.events.size(), 1)
	assert_true(mirror.receive(DuelProtocol.finished(true, 0.5)))
	assert_eq(given.size(), 0, "and it is not kept")
	var other := _copy()
	var elsewhere := DuelMirror.new(Duelist.new("Gil"), Duelist.new("Hana"))
	other.watch(elsewhere)
	assert_false(elsewhere.receive({"type": "noted", "event": "a stroke"}))
	assert_false(other.is_whole, "nor one whose note was not even the shape of one")


# The messages

func test_a_note_survives_json() -> void:
	var event := {"t": 1.25, "side": 0, "kind": int(DuelRecording.Kind.STRIKE), "rune": int(Rune.Type.FLOW), "x": 3.5, "y": -2.0, "usec": 1_250_000}
	var arrived: Variant = DuelProtocol.through_json(DuelProtocol.noted(event))
	assert_eq(DuelProtocol.problems(arrived), PackedStringArray())
	assert_eq(arrived[DuelProtocol.TYPE], DuelProtocol.NOTED)
	assert_eq(DuelRecording.event_problems(arrived["event"]), PackedStringArray())
	assert_eq(DuelRecording.event_from(arrived["event"]), event)
	assert_eq(DuelProtocol.VERSION, 1, "a guest that does not know the message passes it over, so the versions can still duel")


func test_a_note_that_is_not_of_anything_is_refused() -> void:
	assert_eq(DuelProtocol.problems(DuelProtocol.noted(_prepare(0.5, 1))), PackedStringArray())
	assert_eq(DuelRecording.event_problems(_prepare(0.5, 1)), PackedStringArray())
	var mirror := DuelMirror.new(Duelist.new("Gil"), Duelist.new("Hana"))
	var heard := []
	mirror.noted.connect(func (event): heard.append(event))
	var refused := [0]
	mirror.note_refused.connect(func (): refused[0] += 1)
	assert_true(mirror.receive(DuelProtocol.noted(_prepare(0.5, 1))))
	assert_eq(heard.size(), 1, "a sound note is passed on")
	for spoiled in [
		{},
		{"t": 0.5, "side": 2, "kind": 0, "spell": "spark"},
		{"t": 0.5, "side": 1, "kind": 7},
		{"t": -1.0, "side": 1, "kind": 0, "spell": "spark"},
		{"t": "soon", "side": 1, "kind": 0, "spell": "spark"},
		{"t": 0.5, "side": 1, "kind": 0, "spell": "no_such_spell"},
		{"t": 0.5, "side": 1, "kind": 1, "rune": 40, "x": 0.0, "y": 0.0, "usec": 0},
		{"t": 0.5, "side": 1, "kind": 1, "rune": 0, "x": 0.0, "y": 0.0},
		{"t": 0.5, "side": 0.5, "kind": 0, "spell": "spark"},
		{"t": 0.5, "side": 1, "kind": 1, "rune": 0.5, "x": 0.0, "y": 0.0, "usec": 0},
		{"t": 0.5, "side": 1, "kind": 1, "rune": 0, "x": 0.0, "y": 0.0, "usec": -5},
	]:
		assert_gt(DuelRecording.event_problems(spoiled).size(), 0, str(spoiled))
		assert_false(mirror.receive({"type": "noted", "event": spoiled}), "the guest refuses %s" % [str(spoiled)])
	assert_eq(heard.size(), 1, "and nothing spoiled is passed on")
	assert_eq(refused[0], 11, "and each one refused is said to be")
	assert_gt(DuelProtocol.problems({"type": "noted"}).size(), 0)
	assert_gt(DuelProtocol.problems({"type": "noted", "event": "a stroke"}).size(), 0)


func test_every_note_is_well_under_the_largest_message() -> void:
	var notes := [DuelProtocol.noted({
		"t": 1234.56789012, "side": 1, "kind": int(DuelRecording.Kind.STRIKE), "rune": int(Rune.Type.FLOW),
		"x": -123.456789012345, "y": 987.654321098765, "usec": 9_007_199_254_740_991,
	})]
	for id in Loadout.every_spell():
		notes.append(DuelProtocol.noted({"t": 1234.56789012, "side": 1, "kind": int(DuelRecording.Kind.PREPARE), "spell": String(id)}))
	for note in notes:
		assert_lt(JSON.stringify(note).to_utf8_buffer().size(), NetLink.MAX_MESSAGE_BYTES / 16, "a note goes alone, and is small: %s" % [str(note)])


func test_the_rules_of_every_spell_fit_in_a_message() -> void:
	var every := {}
	for spell in SpellLibrary.all():
		every[String(spell.id)] = spell.fingerprint()
	var message := DuelProtocol.rules(every)
	assert_eq(DuelProtocol.problems(DuelProtocol.through_json(message)), PackedStringArray())
	assert_lt(JSON.stringify(message).to_utf8_buffer().size(), NetLink.MAX_MESSAGE_BYTES / 4, "a host that brings every spell sends their rules in one message")
	assert_lt(every.size(), DuelProtocol.MAX_RULES)


func test_the_end_of_a_duel_tells_the_guest_how_well_it_cast() -> void:
	var arrived: Variant = DuelProtocol.through_json(DuelProtocol.finished(true, 0.75))
	assert_eq(DuelProtocol.problems(arrived), PackedStringArray())
	var mirror := DuelMirror.new(Duelist.new("Gil"), Duelist.new("Hana"))
	assert_true(mirror.receive(arrived))
	assert_almost_eq(mirror.my_mean_quality, 0.75)
	var older := DuelMirror.new(Duelist.new("Gil"), Duelist.new("Hana"))
	assert_true(older.receive(DuelProtocol.through_json(DuelProtocol.finished(true))))
	assert_almost_eq(older.my_mean_quality, 0.0, 1e-6, "a host from before says nothing of it")
	assert_gt(DuelProtocol.problems({"type": "finished", "host_won": true, "guest_quality": "good"}).size(), 0)


# The recording

func test_a_recording_says_which_side_the_player_was_on() -> void:
	var recording := DuelRecording.new()
	recording.sides[DuelRecording.OPPONENT] = {"name": "Hana"}
	recording.winner = DuelRecording.PLAYER
	assert_eq(recording.title(), "Victory against Hana", "a duel against an NPC has no sides to speak of")
	recording.occasion = "versus"
	assert_eq(recording.title(), "Victory against Hana, as the host")
	recording.as_guest = true
	assert_eq(recording.title(), "Victory against Hana, as the guest")
	assert_true(DuelRecording.from_dict(recording.to_dict()).as_guest)
	var older := recording.to_dict()
	older.erase("as_guest")
	assert_false(DuelRecording.from_dict(older).as_guest, "a versus recording from before guests had them is the host's")


# The rules of the spells

func test_the_guests_copy_has_the_rules_of_the_hosts_spells() -> void:
	_fought()
	var kept := _kept()
	if not (kept.has("host") and kept.has("guest")):
		fail("both sides should have kept a recording")
		return
	var hosts: DuelRecording = kept["host"]
	var mine: DuelRecording = kept["guest"]
	assert_true(hosts.knows_its_spells)
	assert_true(hosts.fingerprints.has("spark"), "the host's recording notes what was brought")
	assert_true(mine.knows_its_spells, "and so does the guest's copy")
	assert_eq(mine.fingerprints, hosts.fingerprints, "as the host had them")
	assert_eq(mine.changed_spells().size(), 0)
	assert_eq(mine.spell_changes(), "")


func test_the_host_sends_the_rules_before_its_notes() -> void:
	var arenas := _joined()
	var hosting: Node = arenas[0]
	hosting._process(3.1)
	var types := host_link.sent_types()
	assert_eq(types.count("rules"), 1)
	assert_gt(types.find("rules"), types.find("go"), "once the guest is listening")
	assert_lt(types.find("rules"), types.find("noted"), "and before what was written down")
	_settle()
	assert_true(arenas[1].guest_recorder.recording.knows_its_spells)
	assert_eq(arenas[1].guest_recorder.recording.fingerprints, hosting.recorder.recording.fingerprints)


func test_a_copy_whose_host_sent_no_rules_does_not_know_them() -> void:
	var copy := _copy()
	var given := []
	copy.finished.connect(func (recording): given.append(recording))
	assert_true(copy.take(_prepare(0.0, DuelRecording.PLAYER)))
	copy.finish(true, 12.0)
	assert_eq(given.size(), 1, "it is kept all the same")
	assert_false(given[0].knows_its_spells)
	assert_eq(given[0].spell_changes(), DuelRecording.UNKNOWN_CHANGES)


func test_rules_that_are_not_written_properly_are_refused() -> void:
	var mirror := DuelMirror.new(Duelist.new("Gil"), Duelist.new("Hana"))
	var copy := _copy()
	copy.watch(mirror)
	var long_print := "a".repeat(DuelProtocol.MAX_FINGERPRINT_LENGTH + 1)
	var too_many := {}
	for i in DuelProtocol.MAX_RULES + 1:
		too_many["spell_%d" % [i]] = "abc"
	for spoiled in [
		{"type": "rules"},
		{"type": "rules", "spells": "all of them"},
		{"type": "rules", "spells": {"spark": 5}},
		{"type": "rules", "spells": {"spark": ""}},
		{"type": "rules", "spells": {"spark": long_print}},
		{"type": "rules", "spells": {"": "abc"}},
		{"type": "rules", "spells": {5: "abc"}},
		{"type": "rules", "spells": too_many},
	]:
		assert_gt(DuelProtocol.problems(spoiled).size(), 0, str(spoiled))
		assert_false(mirror.receive(spoiled), str(spoiled))
	assert_false(copy.recording.knows_its_spells)
	assert_true(copy.is_whole, "nothing that was done is missing")
	var spark := SpellLibrary.find(&"spark").fingerprint()
	assert_true(mirror.receive(DuelProtocol.through_json(DuelProtocol.rules({"spark": spark}))))
	assert_true(copy.recording.knows_its_spells)
	assert_eq(copy.recording.fingerprints, {"spark": spark})
