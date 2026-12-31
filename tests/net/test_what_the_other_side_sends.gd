extends TestCase
## What arrives from the other machine and is not as it should be, or comes
## later than it should; and the versus screens once they are on their way
## out. A script error fails a test, so sending nonsense is a check in itself.

const MENU := preload("res://magiteknician/menus/versus_menu.tscn")
const ARENA := preload("res://magiteknician/levels/versus_arena.tscn")
const VersusMenu := preload("res://magiteknician/menus/versus_menu.gd")
const START := 5_000_000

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
	Session.versus_written_name = ""
	Session.versus_foe_name = ""
	Session.versus_spells = []
	Session.versus_foe_spells = []
	Session.versus_is_host = true


func _settle() -> void:
	for i in 3:
		guest_link.settle()
		host_link.settle()


func _menu(link: FakeLink, player_name: String) -> Node:
	var menu: Node = MENU.instantiate()
	menu.link = link
	add_managed(menu)
	menu.player_name.text = player_name
	return menu


## Two menus, one hosting and one joined to it, with greetings exchanged.
func _met() -> Array:
	var hosting := _menu(host_link, "Hana")
	var joining := _menu(guest_link, "Gil")
	hosting._on_host_pressed()
	joining._on_join_pressed()
	_settle()
	return [hosting, joining]


func _arena(link: FakeLink, mine: String, theirs: String, hosting: bool) -> Node:
	Session.versus_name = mine
	Session.versus_foe_name = theirs
	Session.versus_is_host = hosting
	var arena: Node = ARENA.instantiate()
	arena.link = link
	add_managed(arena)
	arena.set_process(false)
	return arena


func _join_links() -> void:
	host_link.host()
	guest_link.join("127.0.0.1")
	_settle()


## Two arenas joined to each other, with the duel begun.
func _begun() -> Array:
	_join_links()
	var hosting := _arena(host_link, "Hana", "Gil", true)
	var joining := _arena(guest_link, "Gil", "Hana", false)
	hosting._process(3.1)
	_settle()
	hosting.player_circle.accepts_input = false
	joining.player_circle.accepts_input = false
	return [hosting, joining]


func _mirror() -> DuelMirror:
	return DuelMirror.new(Duelist.new("Gil"), Duelist.new("Hana"))


func _snapshot() -> Dictionary:
	return DuelProtocol.snapshot(Duelist.new("Hana"), Duelist.new("Gil"), 4.0)


# A guest that comes late

func test_a_guest_that_missed_the_start_joins_the_duel_under_way() -> void:
	_join_links()
	var joining := _arena(guest_link, "Gil", "Hana", false)
	# GO went by while this arena was still opening.
	host_link.send(_snapshot())
	_settle()
	assert_true(joining._begun)
	assert_true(joining.player_circle.accepts_input, "and can cast")
	joining.player_circle.accepts_input = false
	assert_false(joining.hud.overlay.visible)
	assert_almost_eq(joining.elapsed_seconds(), 4.0)
	assert_null(joining.duel_stats(), "what was cast before is not known")
	host_link.send(DuelProtocol.finished(true, 0.5))
	_settle()
	assert_true(joining.is_over)
	assert_true(GuestRecorder.NOT_WHOLE_TEXT in joining.hud.overlay.body.text, "and its copy has a piece missing")
	assert_eq(DuelRecording.all_in(Session.replay_dir).size(), 0)


func test_a_snapshot_that_cannot_be_read_does_not_begin_the_duel() -> void:
	_join_links()
	var joining := _arena(guest_link, "Gil", "Hana", false)
	host_link.send({"type": "snapshot", "host": 1, "guest": 2, "elapsed": 3})
	_settle()
	assert_false(joining._begun)


func test_a_guest_that_heard_the_start_has_missed_nothing() -> void:
	var arenas := _begun()
	assert_true(arenas[1]._begun)
	assert_true(arenas[1].guest_recorder.is_whole)
	assert_not_null(arenas[1].duel_stats())


# On the way out

func test_nothing_is_hosted_or_joined_once_the_menu_is_leaving() -> void:
	var menu := _menu(host_link, "Hana")
	menu._on_back_pressed()
	menu._on_host_pressed()
	assert_eq(host_link.role, NetLink.Role.NONE)
	assert_false(menu.beacon.is_calling)
	menu.address.text = "127.0.0.1"
	menu._on_join_pressed()
	assert_eq(host_link.role, NetLink.Role.NONE)
	menu.join("127.0.0.1", NetLink.DEFAULT_PORT)
	assert_eq(host_link.role, NetLink.Role.NONE)


func test_back_does_not_part_two_who_are_on_their_way_to_the_arena() -> void:
	var menus := _met()
	menus[0]._on_begin_pressed()
	var sent := host_link.sent.size()
	menus[0]._on_back_pressed()
	menus[0]._on_begin_pressed()
	assert_true(host_link.is_joined())
	assert_eq(menus[0]._destination, Session.VERSUS_ARENA_SCENE)
	assert_eq(host_link.sent.size(), sent, "and the start is said once")


func test_leave_does_not_part_two_who_are_on_their_way_to_a_rematch() -> void:
	var arenas := _begun()
	arenas[0]._go_to(Session.VERSUS_ARENA_SCENE)
	arenas[0].leave()
	assert_true(host_link.is_joined())
	assert_eq(arenas[0]._destination, Session.VERSUS_ARENA_SCENE)


func test_the_port_hosts_call_out_on_is_not_hosted_on() -> void:
	var menu := _menu(host_link, "Hana")
	menu.port_box.value = HostBeacon.DISCOVERY_PORT
	menu._on_host_pressed()
	assert_eq(host_link.role, NetLink.Role.NONE)
	assert_eq(menu.status.text, VersusMenu.CALLING_PORT % [HostBeacon.DISCOVERY_PORT])
	assert_false(menu.host_button.disabled, "so another can be chosen")


# Casts that come to nothing

func test_word_of_a_lost_cast_does_not_give_up_another_spell() -> void:
	var circle: SpellCircle = add_managed(SpellCircle.new())
	var foe_circle: SpellCircle = add_managed(SpellCircle.new())
	var guest: DuelGuest = add_managed(DuelGuest.new())
	guest.setup(Duelist.new("Gil"), Duelist.new("Hana"), circle, foe_circle)
	guest.begin()
	circle.accepts_input = false
	var spark := SpellLibrary.find(&"spark")
	circle.prepare(spark)
	circle.strike(spark.strokes[0].rune, spark.strokes[0].position, START)
	assert_eq(circle.state, SpellCircle.State.CASTING)
	guest.receive(DuelProtocol.broken(SpellLibrary.find(&"lightning"), false))
	assert_eq(circle.state, SpellCircle.State.CASTING, "the Lightning was over already")
	guest.receive(DuelProtocol.broken(spark, false))
	assert_eq(circle.state, SpellCircle.State.READY)


func test_a_cast_whose_first_stroke_missed_is_said_to_be_lost() -> void:
	var circle: SpellCircle = add_managed(SpellCircle.new())
	circle.accepts_input = false
	var remote: RemoteCaster = add_managed(RemoteCaster.new())
	remote.circle = circle
	remote.begin()
	var lost := []
	remote.cast_lost.connect(func (spell, refused): lost.append([spell.id, refused]))
	var spark := SpellLibrary.find(&"spark")
	remote.receive(DuelProtocol.begin(spark), START)
	remote.receive(DuelProtocol.stroke(spark.strokes[0].rune, spark.strokes[0].position + Vector2(300, 0), 0), START)
	assert_eq(lost, [[&"spark", false]])
	assert_null(remote.spell)


func test_a_guest_is_told_why_the_host_refused_a_cast() -> void:
	var arenas := _begun()
	host_link.send(DuelProtocol.broken(SpellLibrary.find(&"spark"), true))
	_settle()
	assert_eq(arenas[1].hud.combat_log.lines[-1], "Not enough chi for Spark.")


func test_a_cast_lost_at_its_first_stroke_is_no_longer_named() -> void:
	var arenas := _begun()
	var spark := SpellLibrary.find(&"spark")
	var first := spark.strokes[0]
	# The host refuses the guest's for want of chi.
	guest_link.send(DuelProtocol.begin(spark))
	_settle()
	assert_eq(arenas[0].hud.opponent_spell.text, spark.display_name)
	arenas[0].foe.chi = 0.0
	guest_link.send(DuelProtocol.stroke(first.rune, first.position, 0))
	_settle()
	assert_eq(arenas[0].hud.opponent_spell.text, "")
	# The host's misses its rune on the guest's circle.
	host_link.send(DuelProtocol.begin(spark))
	_settle()
	assert_eq(arenas[1].hud.opponent_spell.text, spark.display_name)
	host_link.send(DuelProtocol.stroke(first.rune, first.position + Vector2(300, 0), 0))
	_settle()
	assert_eq(arenas[1].hud.opponent_spell.text, "")


# Nonsense

func test_a_type_that_is_not_text_is_no_type() -> void:
	assert_eq(DuelProtocol.type_of({"type": "go"}), "go")
	for nonsense: Variant in [null, 5, "go", [], {}, {"type": 7}, {"type": null}, {"type": [1]}]:
		assert_eq(DuelProtocol.type_of(nonsense), "", str(nonsense))
		assert_false(_mirror().receive(nonsense), str(nonsense))


func test_the_menu_and_the_arena_pass_over_a_type_that_is_not_text() -> void:
	var menus := _met()
	for type: Variant in [7, null, [1], {"a": 1}, true]:
		guest_link.send({"type": type})
		host_link.send({"type": type})
	_settle()
	assert_true(host_link.is_joined())
	assert_false(menus[0].begin_button.disabled)
	guest_link.close()
	host_link.close()
	var arenas := _begun()
	for type: Variant in [7, null, [1], {"a": 1}, true]:
		guest_link.send({"type": type})
		host_link.send({"type": type})
	_settle()
	for arena in arenas:
		assert_false(arena.is_over)


func test_a_call_whose_game_is_not_text_is_not_heard() -> void:
	for game: Variant in [5, null, [HostBeacon.GAME]]:
		var said := HostBeacon.announcement("Hana", 24653)
		said["game"] = game
		assert_true(HostBeacon.read(JSON.stringify(said)).is_empty(), str(game))


func test_a_snapshot_whose_figures_are_not_figures_is_refused() -> void:
	assert_eq(DuelProtocol.problems(DuelProtocol.through_json(_snapshot())), PackedStringArray())
	var mirror := _mirror()
	for side in ["host", "guest"]:
		for field in ["health", "max_health", "chi", "max_chi", "ward", "ward_seconds_left", "ward_reflect", "chill", "chill_seconds_left", "cadence_links"]:
			for written: Variant in ["lots", null, [1], {}, INF, NAN]:
				var spoiled := _snapshot()
				spoiled[side][field] = written
				assert_false(mirror.receive(spoiled), "%s of the %s as %s" % [field, side, written])
		for field in ["max_health", "max_chi"]:
			var none := _snapshot()
			none[side][field] = 0.0
			assert_false(mirror.receive(none), "%s of nothing" % [field])
		var odd_cast := _snapshot()
		odd_cast[side]["casting"] = 5
		assert_false(mirror.receive(odd_cast))
	for written: Variant in ["long", INF, -1.0]:
		var spoiled := _snapshot()
		spoiled["elapsed"] = written
		assert_false(mirror.receive(spoiled), "elapsed as %s" % [written])
	assert_almost_eq(mirror.me.health, 100.0)
	assert_almost_eq(mirror.elapsed_seconds, 0.0, 1e-6, "and nothing has changed")


func test_a_snapshot_with_parts_missing_is_still_one() -> void:
	var mirror := _mirror()
	assert_true(mirror.receive({"type": "snapshot", "host": {"health": 40.0}, "guest": {}, "elapsed": 2.0}))
	assert_almost_eq(mirror.foe.health, 40.0)


func test_a_stroke_at_no_time_there_is_is_refused() -> void:
	var good := DuelProtocol.stroke(Rune.Type.FLOW, Vector2.ZERO, 0, 5_000_000)
	assert_eq(DuelProtocol.problems(good), PackedStringArray())
	for field in ["t", "since"]:
		for written: Variant in [INF, NAN, 1e300, -1.0]:
			var spoiled := good.duplicate()
			spoiled[field] = written
			assert_gt(DuelProtocol.problems(spoiled).size(), 0, "%s as %s" % [field, written])


func test_a_stroke_nowhere_near_its_circle_is_refused() -> void:
	var good := DuelProtocol.stroke(Rune.Type.FLOW, Vector2(-4000, 4000), 0)
	assert_eq(DuelProtocol.problems(good), PackedStringArray(), "a stray can be anywhere on a screen")
	for field in ["x", "y"]:
		for written: Variant in [1e300, -1e300, DuelProtocol.MAX_DISTANCE * 2.0]:
			var spoiled := good.duplicate()
			spoiled[field] = written
			assert_gt(DuelProtocol.problems(spoiled).size(), 0, "%s as %s" % [field, written])


func test_a_stroke_nowhere_near_its_circle_does_not_spoil_the_recording() -> void:
	var arenas := _begun()
	var spark := SpellLibrary.find(&"spark")
	guest_link.send(DuelProtocol.begin(spark))
	var far_off := DuelProtocol.stroke(spark.strokes[0].rune, Vector2.ZERO, 0)
	far_off["x"] = 1e300
	guest_link.send(far_off)
	_settle()
	var recording: DuelRecording = arenas[0].recorder.recording
	var strokes := recording.events.filter(func (event): return int(event["kind"]) == DuelRecording.Kind.STRIKE)
	assert_eq(strokes.size(), 0, "it is not written down")
	assert_not_null(DuelRecording.from_dict(DuelProtocol.through_json(recording.to_dict())), "and the recording can be read again")
	assert_true(arenas[1].guest_recorder.is_whole)


# What is shown

func test_a_snapshot_does_not_rename_anybody() -> void:
	var mirror := _mirror()
	var renaming := _snapshot()
	renaming["host"]["name"] = "x".repeat(500)
	renaming["guest"]["name"] = "Somebody else"
	assert_true(mirror.receive(renaming))
	assert_eq(mirror.foe.display_name, "Hana")
	assert_eq(mirror.me.display_name, "Gil")


func test_a_line_for_the_log_is_one_line_and_not_a_long_one() -> void:
	var mirror := _mirror()
	var lines := []
	mirror.resolved.connect(func (line, _by_me): lines.append(line))
	assert_true(mirror.receive({"type": "resolved", "by_host": true, "line": "one\ntwo\r" + "x".repeat(2000)}))
	assert_eq(lines.size(), 1)
	assert_true(String(lines[0]).begins_with("one two "))
	assert_eq(String(lines[0]).length(), DuelProtocol.MAX_LINE_LENGTH)


func test_a_name_has_nothing_in_it_that_cannot_be_seen() -> void:
	assert_eq(DuelProtocol.tidy_name("Ha\tna\r"), "Ha na")
	assert_eq(DuelProtocol.tidy_name("Ha" + char(0x202E) + "na"), "Hana", "nor anything that turns the text round")
	assert_eq(DuelProtocol.tidy_name(char(0x2028), "Guest"), "Guest")
	assert_eq(DuelProtocol.tidy_name(char(0x200B) + char(0x2060) + char(0xFEFF), "Guest"), "Guest", "a name of no width is no name")
	assert_eq(DuelProtocol.tidy_name("Ha" + char(0x061C) + "na"), "Hana")


func test_two_long_names_that_end_alike_are_told_apart() -> void:
	var long_name := "Rizzle Dram o II"
	assert_eq(long_name.length(), DuelProtocol.MAX_NAME_LENGTH)
	var names := DuelProtocol.names_for_duel(long_name, long_name)
	assert_eq(names[0], long_name)
	assert_ne(names[1], names[0])
	assert_lt(names[1].length(), DuelProtocol.MAX_NAME_LENGTH + 1)
