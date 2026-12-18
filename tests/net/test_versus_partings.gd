extends TestCase
## What versus does when the other side goes, says nothing, or says what
## cannot be read; and the edges of finding a host nearby.

const MENU := preload("res://magiteknician/menus/versus_menu.tscn")
const ARENA := preload("res://magiteknician/levels/versus_arena.tscn")
const VersusMenu := preload("res://magiteknician/menus/versus_menu.gd")

var host_link: FakeLink
var guest_link: FakeLink


func before_each() -> void:
	FakeLink.forget_hosts()
	forget_settings()
	_forget_versus()
	host_link = add_managed(FakeLink.new())
	guest_link = add_managed(FakeLink.new())


func after_each() -> void:
	FakeLink.forget_hosts()
	forget_settings()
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


## A menu hosting, with `guest_link` joined to it and no menu behind it.
func _hosting_a_stranger() -> Node:
	var menu := _menu(host_link, "Hana")
	menu._on_host_pressed()
	guest_link.join("127.0.0.1")
	_settle()
	return menu


func _arena(link: FakeLink, mine: String, theirs: String, hosting: bool) -> Node:
	Session.versus_name = mine
	Session.versus_foe_name = theirs
	Session.versus_is_host = hosting
	var arena: Node = ARENA.instantiate()
	arena.link = link
	add_managed(arena)
	arena.set_process(false)
	return arena


## Two arenas joined to each other, with the duel begun.
func _begun() -> Array:
	host_link.host()
	guest_link.join("127.0.0.1")
	_settle()
	var hosting := _arena(host_link, "Hana", "Gil", true)
	var joining := _arena(guest_link, "Gil", "Hana", false)
	hosting._process(3.1)
	_settle()
	hosting.player_circle.accepts_input = false
	joining.player_circle.accepts_input = false
	return [hosting, joining]


# Greetings

func test_a_greeting_from_another_version_is_told_as_one_whatever_its_shape() -> void:
	var menu := _hosting_a_stranger()
	# A newer game may greet in another shape: here, with no name.
	guest_link.send({DuelProtocol.TYPE: DuelProtocol.HELLO, "version": DuelProtocol.VERSION + 1, "who": "Gil"})
	_settle()
	assert_eq(menu.status.text, VersusMenu.DIFFERENT_VERSION)
	assert_eq(host_link.role, NetLink.Role.NONE)
	assert_false(menu.host_button.disabled, "so the player may host again")


func test_a_greeting_that_cannot_be_read_parts_the_two() -> void:
	var menu := _hosting_a_stranger()
	guest_link.send({DuelProtocol.TYPE: DuelProtocol.HELLO, "version": DuelProtocol.VERSION, "name": 7})
	_settle()
	assert_eq(menu.status.text, VersusMenu.UNREADABLE_GREETING)
	assert_eq(host_link.role, NetLink.Role.NONE)
	assert_false(guest_link.is_joined())
	assert_true(menu.begin_button.disabled)
	assert_false(menu.beacon.is_calling, "there is no duel here to join any more")
	assert_false(menu.host_button.disabled)


func test_a_game_with_none_of_these_spells_cannot_duel() -> void:
	var menu := _hosting_a_stranger()
	var greeting := DuelProtocol.hello("Gil")
	greeting["library"] = ["no_such_spell"]
	guest_link.send(greeting)
	_settle()
	assert_eq(menu.status.text, VersusMenu.NO_SPELLS_IN_COMMON)
	assert_eq(host_link.role, NetLink.Role.NONE)
	assert_true(menu.begin_button.disabled, "there is nothing they could fight with")


func test_a_challenger_who_says_nothing_is_let_go() -> void:
	var menu := _hosting_a_stranger()
	assert_true(host_link.is_joined())
	menu.wait_for_greeting(VersusMenu.GREETING_SECONDS - 1.0)
	assert_eq(host_link.role, NetLink.Role.HOST, "they are given time")
	assert_true(host_link.is_joined())
	menu.wait_for_greeting(2.0)
	assert_eq(host_link.role, NetLink.Role.NONE)
	assert_false(guest_link.is_joined())
	assert_eq(menu.status.text, VersusMenu.NO_GREETING % [roundi(VersusMenu.GREETING_SECONDS)])
	assert_false(menu.host_button.disabled, "so the player may host again")


func test_a_host_who_says_nothing_is_let_go() -> void:
	host_link.host()
	var menu := _menu(guest_link, "Gil")
	menu._on_join_pressed()
	_settle()
	assert_true(guest_link.is_joined())
	menu.wait_for_greeting(VersusMenu.GREETING_SECONDS + 0.5)
	assert_false(guest_link.is_joined())
	assert_true("did not say who they are" in menu.status.text)
	assert_false(menu.join_button.disabled, "so the player may try again")


func test_time_is_counted_from_joining_and_not_once_they_have_said() -> void:
	var hosting := _menu(host_link, "Hana")
	hosting._on_host_pressed()
	hosting.wait_for_greeting(VersusMenu.GREETING_SECONDS * 2.0)
	assert_eq(host_link.role, NetLink.Role.HOST, "a host waits as long as it likes for somebody to come")
	var joining := _menu(guest_link, "Gil")
	joining._on_join_pressed()
	_settle()
	for menu in [hosting, joining]:
		menu.wait_for_greeting(VersusMenu.GREETING_SECONDS * 3.0)
	assert_true(host_link.is_joined(), "both said who they are")
	assert_false(hosting.begin_button.disabled)


# On the way to the arena

func test_the_menu_pays_no_heed_to_them_once_it_is_on_its_way_to_the_arena() -> void:
	var menus := _met()
	menus[0]._on_begin_pressed()
	var said: String = menus[0].status.text
	var bringing := Session.versus_spells.duplicate()
	assert_false(bringing.is_empty())
	guest_link.close()
	assert_eq(menus[0].status.text, said)
	assert_false(menus[0].beacon.is_calling, "nobody is told there is a duel here to join")
	assert_eq(Session.versus_spells, bringing, "and what the arena is to be given is left alone")
	assert_eq(menus[0]._destination, Session.VERSUS_ARENA_SCENE)
	assert_eq(host_link.role, NetLink.Role.NONE, "the host lets go of its place")
	var stranger: FakeLink = add_managed(FakeLink.new())
	stranger.join("127.0.0.1")
	stranger.settle()
	assert_false(stranger.is_joined(), "so nobody else comes in while the menu fades, to be taken for them")


func test_a_host_whose_challenger_left_on_the_way_does_not_count_down() -> void:
	host_link.host()
	guest_link.join("127.0.0.1")
	_settle()
	guest_link.close()
	var hosting := _arena(host_link, "Hana", "Gil", true)
	hosting._process(0.1)
	assert_true(hosting.is_over)
	assert_eq(hosting.hud.overlay.subheading.text, "has left the duel")
	assert_eq(hosting.hud.overlay.body.text, "There is nobody to fight.")
	assert_true(hosting.hud.overlay.decline.visible, "and the way back is shown")
	hosting._process(5.0)
	assert_false(hosting._begun, "the duel never begins")
	assert_eq(host_link.sent_types(), [])
	assert_eq(host_link.role, NetLink.Role.NONE, "and nobody else can come in to it")


func test_a_guest_whose_host_left_on_the_way_does_not_wait_for_ever() -> void:
	host_link.host()
	guest_link.join("127.0.0.1")
	_settle()
	host_link.close()
	var joining := _arena(guest_link, "Gil", "Hana", false)
	assert_true("Waiting for the host" in joining.hud.overlay.body.text)
	joining._process(0.1)
	assert_true(joining.is_over)
	assert_eq(joining.hud.overlay.subheading.text, "has left the duel")


func test_one_who_leaves_is_not_told_they_were_left() -> void:
	var arenas := _begun()
	arenas[1].leave()
	arenas[1]._process(0.1)
	assert_false(arenas[1].is_over)
	assert_ne(arenas[1].hud.overlay.subheading.text, "has left the duel")


func test_a_host_whose_challenger_has_left_takes_nobody_else() -> void:
	var arenas := _begun()
	guest_link.close()
	assert_true(arenas[0].is_over)
	assert_eq(host_link.role, NetLink.Role.NONE)
	var stranger: FakeLink = add_managed(FakeLink.new())
	stranger.join("127.0.0.1")
	stranger.settle()
	assert_false(stranger.is_joined(), "nobody can come in to wait on a duel that is over")
	assert_false(arenas[0].they_want_a_rematch)


# The name that was written

## A menu opened afresh, as after a duel, on a link of its own.
func _menu_again() -> Node:
	var link: FakeLink = add_managed(FakeLink.new())
	var menu: Node = MENU.instantiate()
	menu.link = link
	add_managed(menu)
	return menu


func test_the_menu_keeps_the_name_that_was_written_and_not_the_duels() -> void:
	var hosting := _menu(host_link, "Sam")
	var joining := _menu(guest_link, " Sam ")
	hosting._on_host_pressed()
	joining._on_join_pressed()
	_settle()
	hosting._on_begin_pressed()
	_settle()
	assert_eq(joining._destination, Session.VERSUS_ARENA_SCENE)
	assert_eq(Session.versus_name, "Sam II", "in the duel the guest is told apart")
	assert_eq(Session.versus_written_name, "Sam")
	assert_eq(_menu_again().player_name.text, "Sam", "and the menu offers what they wrote")


func test_a_name_left_unwritten_stays_unwritten() -> void:
	var hosting := _menu(host_link, "Hana")
	var joining := _menu(guest_link, "")
	hosting._on_host_pressed()
	joining._on_join_pressed()
	_settle()
	hosting._on_begin_pressed()
	_settle()
	assert_eq(Session.versus_name, "Guest", "the duel gives them a name")
	assert_eq(_menu_again().player_name.text, "", "which the menu does not take for theirs")


# Finding a host nearby

func test_a_host_that_calls_out_again_is_listed_once() -> void:
	var beacon: HostBeacon = add_managed(HostBeacon.new())
	beacon.set_process(false)
	assert_eq(beacon.call_out("Hana", 24653), OK)
	var first := JSON.stringify(beacon._said)
	# As a host does once its challenger has gone.
	beacon.call_out("Hana", 24653)
	var again := JSON.stringify(beacon._said)
	beacon.stop()
	var finder: HostFinder = add_managed(HostFinder.new())
	finder.set_process(false)
	finder.hear(first, "192.168.1.20")
	finder.hear(again, "192.168.1.20")
	assert_eq(finder.hosts.size(), 1)


func test_a_host_heard_while_the_list_was_full_is_listed_when_there_is_room() -> void:
	var finder: HostFinder = add_managed(HostFinder.new())
	finder.set_process(false)
	for i in HostFinder.MOST:
		finder.hear(JSON.stringify(HostBeacon.announcement("Host %d" % [i], 24653)), "192.168.1.%d" % [i + 1])
	var late := JSON.stringify(HostBeacon.announcement("Late", 24653))
	finder.hear(late, "192.168.1.100")
	assert_eq(finder.hosts.size(), HostFinder.MOST, "there is no room for it yet")
	finder.age(HostFinder.FORGET_SECONDS - 0.5)
	finder.hear(late, "192.168.1.100")
	finder.age(1.0)
	assert_eq(finder.hosts.size(), 0, "the others have gone quiet")
	finder.hear(late, "192.168.1.100")
	assert_eq(finder.hosts.size(), 1)
	if not finder.hosts.is_empty():
		assert_eq(finder.hosts[0]["name"], "Late")


func test_a_host_that_was_never_listed_going_quiet_changes_nothing() -> void:
	var finder: HostFinder = add_managed(HostFinder.new())
	finder.set_process(false)
	var listed: Array[String] = []
	for i in HostFinder.MOST:
		listed.append(JSON.stringify(HostBeacon.announcement("Host %d" % [i], 24653)))
		finder.hear(listed[i], "192.168.1.%d" % [i + 1])
	# Heard once while the list was full, and never again.
	finder.hear(JSON.stringify(HostBeacon.announcement("Late", 24653)), "192.168.1.100")
	var changes := [0]
	finder.changed.connect(func (): changes[0] += 1)
	for second in 5:
		for i in HostFinder.MOST:
			finder.hear(listed[i], "192.168.1.%d" % [i + 1])
		finder.age(1.0)
	assert_eq(changes[0], 0, "the list shown is as it was, and is not made afresh")
	assert_eq(finder.hosts.size(), HostFinder.MOST)


# What the host says of a cast that came to nothing

func test_a_cast_that_came_to_nothing_must_be_named_properly() -> void:
	var said := {DuelProtocol.TYPE: DuelProtocol.BROKEN, "refused": true, "spell": 5}
	assert_gt(DuelProtocol.problems(said).size(), 0)
	var mirror := DuelMirror.new(Duelist.new("Gil"), Duelist.new("Hana"))
	var lost := []
	mirror.cast_lost.connect(func (spell, refused): lost.append([spell, refused]))
	assert_false(mirror.receive(said), "and is not acted on")
	assert_true(mirror.receive({DuelProtocol.TYPE: DuelProtocol.BROKEN, "refused": false}), "one that names no spell is still heard")
	assert_eq(lost, [[null, false]])
	var spark := SpellLibrary.find(&"spark")
	assert_true(mirror.receive(DuelProtocol.through_json(DuelProtocol.broken(spark, true))))
	assert_eq(lost[-1], [spark, true])
