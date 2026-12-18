extends TestCase
## Asking the router to open the port a duel is hosted on. A router that
## stands in for the real one answers: nothing is asked of a real router.

const MENU := preload("res://magiteknician/menus/versus_menu.tscn")
const VersusMenu := preload("res://magiteknician/menus/versus_menu.gd")
const PORT := NetLink.DEFAULT_PORT
const OUTSIDE := "203.0.113.7"

var host_link: FakeLink
var guest_link: FakeLink
var router: FakeRouter
var router_port: RouterPort


func before_each() -> void:
	FakeLink.forget_hosts()
	forget_settings()
	host_link = add_managed(FakeLink.new())
	guest_link = add_managed(FakeLink.new())
	router = FakeRouter.new()
	router_port = RouterPort.new()
	router_port.router = router
	router_port.link = host_link
	add_managed(router_port)


func after_each() -> void:
	FakeLink.forget_hosts()
	forget_settings()
	Session.versus_name = ""
	Session.versus_spells = []


func _settle() -> void:
	for i in 3:
		guest_link.settle()
		host_link.settle()


func _menu(link: FakeLink, player_name: String) -> Node:
	var menu: Node = MENU.instantiate()
	menu.link = link
	menu.router_port = router_port
	add_managed(menu)
	menu.player_name.text = player_name
	return menu


# A menu that hosts, with the router asked to open the port.
func _hosting() -> Node:
	Settings.choose_versus_open_port(true)
	var menu := _menu(host_link, "Hana")
	menu._on_host_pressed()
	return menu


# The choice

func test_the_router_is_not_asked_unless_it_is_chosen() -> void:
	assert_false(Settings.versus_open_port, "off until the player turns it on")
	var menu := _menu(host_link, "Hana")
	assert_false(menu.open_port_box.button_pressed)
	menu._on_host_pressed()
	router_port.finish()
	assert_eq(router.asked, [])
	assert_eq(router_port.state, RouterPort.State.CLOSED)
	assert_true(VersusMenu.FROM_FURTHER_OFF % [PORT] in menu.status.text, "and the host is told what to forward, as before")
	assert_false(menu.copy_button.visible)


func test_the_choice_is_kept() -> void:
	var menu := _menu(host_link, "Hana")
	menu.open_port_box.button_pressed = true
	assert_true(Settings.versus_open_port)
	Settings.reset()
	assert_false(Settings.versus_open_port)
	assert_true(Settings.read())
	assert_true(Settings.versus_open_port)
	var again := _menu(guest_link, "Hana")
	assert_true(again.open_port_box.button_pressed)


func test_a_kept_choice_that_is_not_yes_or_no_is_no() -> void:
	var file := FileAccess.open(Settings.path, FileAccess.WRITE)
	file.store_string('{"version": 1, "versus_open_port": "yes"}')
	file.close()
	assert_true(Settings.read())
	assert_false(Settings.versus_open_port)


func test_a_host_that_could_not_host_does_not_ask() -> void:
	Settings.choose_versus_open_port(true)
	host_link.answer = ERR_CANT_CREATE
	var menu := _menu(host_link, "Hana")
	menu._on_host_pressed()
	router_port.finish()
	assert_eq(router.asked, [])
	assert_eq(router_port.state, RouterPort.State.CLOSED)


func test_a_guest_does_not_ask() -> void:
	Settings.choose_versus_open_port(true)
	host_link.host()
	router_port.link = guest_link
	var menu := _menu(guest_link, "Gil")
	menu.address.text = "127.0.0.1"
	menu._on_join_pressed()
	_settle()
	router_port.finish()
	assert_eq(guest_link.other, host_link)
	assert_eq(router.asked, [])
	assert_true(menu.open_port_box.disabled, "and the choice cannot be changed while it is joined")


# Asking

func test_hosting_does_not_wait_for_the_router() -> void:
	var menu := _hosting()
	assert_eq(host_link.role, NetLink.Role.HOST, "the duel is hosted at once")
	assert_eq(router_port.state, RouterPort.State.ASKING)
	assert_true(VersusMenu.ASKING_ROUTER in menu.status.text)
	assert_false(menu.copy_button.visible, "there is nothing to copy yet")
	assert_true(menu.open_port_box.disabled, "the choice is made for as long as it hosts")


func test_the_router_opens_the_port_and_the_address_is_shown() -> void:
	var menu := _hosting()
	router_port.finish()
	assert_eq(router.asked, ["open %d" % [PORT]])
	assert_eq(router.description, RouterPort.DESCRIPTION)
	assert_eq(router_port.state, RouterPort.State.OPEN)
	assert_eq(router_port.address_to_give(), "%s:%d" % [OUTSIDE, PORT])
	assert_true(VersusMenu.ROUTER_OPENED % ["%s:%d" % [OUTSIDE, PORT]] in menu.status.text)
	assert_true("Waiting for a challenger on port %d" % [PORT] in menu.status.text)
	assert_true(menu.public_address.visible)
	assert_eq(menu.public_address.text, "%s:%d" % [OUTSIDE, PORT])
	assert_true(menu.copy_button.visible)


func test_the_port_that_is_asked_for_is_the_one_beside_host() -> void:
	Settings.choose_versus_open_port(true)
	var menu := _menu(host_link, "Hana")
	menu.port_box.value = 24700
	menu._on_host_pressed()
	router_port.finish()
	assert_eq(router.asked, ["open 24700"])
	assert_eq(router_port.address_to_give(), "%s:24700" % [OUTSIDE])


func test_a_router_that_refuses_is_said() -> void:
	router.refuses_with = UpnpRouter.NO_ROUTER
	var menu := _hosting()
	router_port.finish()
	assert_eq(router_port.state, RouterPort.State.REFUSED)
	assert_true(UpnpRouter.NO_ROUTER in menu.status.text)
	assert_true(VersusMenu.FORWARD_BY_HAND % [PORT] in menu.status.text, "with what can be done instead")
	assert_false(menu.copy_button.visible)
	assert_eq(host_link.role, NetLink.Role.HOST, "and it still hosts")


func test_what_the_router_answers_is_said_plainly() -> void:
	assert_eq(UpnpRouter.why(UPNP.UPNP_RESULT_NO_DEVICES), UpnpRouter.NO_ROUTER)
	assert_eq(UpnpRouter.why(UPNP.UPNP_RESULT_NO_GATEWAY), UpnpRouter.NO_ROUTER)
	assert_eq(UpnpRouter.why(UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MAPPING), UpnpRouter.TAKEN)
	assert_eq(UpnpRouter.why(UPNP.UPNP_RESULT_NOT_AUTHORIZED), UpnpRouter.REFUSED % [UPNP.UPNP_RESULT_NOT_AUTHORIZED])


func test_an_address_the_internet_cannot_reach_is_said() -> void:
	router.address = "100.72.1.2"
	var menu := _hosting()
	router_port.finish()
	assert_eq(router_port.state, RouterPort.State.OPEN)
	assert_eq(router_port.problem, RouterPort.BEHIND_ANOTHER % ["100.72.1.2"])
	assert_eq(router_port.address_to_give(), "", "it is no use to a challenger")
	assert_true(router_port.problem in menu.status.text)
	assert_false(menu.copy_button.visible)


func test_a_router_that_does_not_say_its_address_is_said() -> void:
	router.address = ""
	var menu := _hosting()
	router_port.finish()
	assert_eq(router_port.state, RouterPort.State.OPEN)
	assert_eq(router_port.problem, RouterPort.NO_ADDRESS)
	assert_true(RouterPort.NO_ADDRESS in menu.status.text)
	assert_false(menu.copy_button.visible)


func test_a_router_that_says_its_address_is_nothing_is_said() -> void:
	router.address = "0.0.0.0"
	var menu := _hosting()
	router_port.finish()
	assert_eq(router_port.state, RouterPort.State.OPEN)
	assert_eq(router_port.problem, RouterPort.NO_ADDRESS)
	assert_eq(router_port.address_to_give(), "", "it is no use to a challenger")
	assert_false(menu.copy_button.visible)


func test_which_addresses_the_internet_cannot_reach() -> void:
	for shared in ["10.0.0.1", "172.16.0.1", "172.31.255.255", "192.168.1.1", "100.64.0.1", "100.127.255.255", "127.0.0.1", "169.254.1.1"]:
		assert_true(RouterPort.is_shared(shared), shared)
	for reachable in ["172.32.0.1", "100.128.0.1", "203.0.113.7", "8.8.8.8", "2001:db8::1", ""]:
		assert_false(RouterPort.is_shared(reachable), reachable)


func test_the_address_can_be_copied() -> void:
	var menu := _hosting()
	router_port.finish()
	menu.copy_button.pressed.emit()
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		assert_eq(DisplayServer.clipboard_get(), "%s:%d" % [OUTSIDE, PORT])
		assert_eq(menu.copy_button.text, VersusMenu.COPIED)
	else:
		assert_eq(menu.copy_button.text, VersusMenu.COPY, "there is no clipboard, and it does not say it copied")


func test_the_port_stays_open_while_a_challenger_comes_and_goes() -> void:
	var hosting := _hosting()
	router_port.finish()
	guest_link.join("127.0.0.1", PORT)
	_settle()
	assert_eq(guest_link.other, host_link)
	guest_link.close()
	router_port.poll()
	assert_eq(router_port.state, RouterPort.State.OPEN)
	assert_true("They have left" in hosting.status.text)
	assert_true("%s:%d" % [OUTSIDE, PORT] in hosting.status.text, "and where to join is said again")


# Closing

func test_back_closes_the_port() -> void:
	var menu := _hosting()
	router_port.finish()
	menu._on_back_pressed()
	assert_eq(router_port.state, RouterPort.State.CLOSED)
	router_port.finish()
	assert_eq(router.open_ports, [])
	assert_eq(router.asked, ["open %d" % [PORT], "close %d" % [PORT]])


func test_the_port_is_closed_when_hosting_ends() -> void:
	var menu := _hosting()
	router_port.finish()
	# As the versus arena does when the duel is left.
	host_link.close()
	router_port.poll()
	assert_eq(router_port.state, RouterPort.State.CLOSED)
	router_port.finish()
	assert_eq(router.open_ports, [])
	assert_false(menu.copy_button.visible)
	assert_false(menu.public_address.visible)


func test_hosting_that_ends_while_the_router_is_asked_closes_the_port() -> void:
	var seen := []
	router_port.changed.connect(func () -> void: seen.append(router_port.state))
	host_link.host()
	router_port.open(PORT)
	host_link.close()
	router_port.poll()
	assert_eq(router_port.state, RouterPort.State.CLOSED)
	router_port.finish()
	assert_eq(router.asked, ["open %d" % [PORT], "close %d" % [PORT]], "closed as soon as it was opened")
	assert_eq(router.open_ports, [])
	assert_false(RouterPort.State.OPEN in seen, "and never said to be open")


func test_hosting_again_before_the_router_answered_asks_once() -> void:
	host_link.host()
	router_port.open(PORT)
	router_port.close()
	router_port.open(PORT)
	router_port.finish()
	assert_eq(router.asked, ["open %d" % [PORT]])
	assert_eq(router_port.state, RouterPort.State.OPEN)


func test_the_same_port_is_asked_for_once() -> void:
	host_link.host()
	router_port.open(PORT)
	router_port.open(PORT)
	router_port.finish()
	router_port.open(PORT)
	router_port.finish()
	assert_eq(router.asked, ["open %d" % [PORT]])


func test_another_port_closes_the_first() -> void:
	host_link.host()
	router_port.open(PORT)
	router_port.finish()
	router_port.open(24700)
	router_port.finish()
	assert_eq(router.asked, ["open %d" % [PORT], "close %d" % [PORT], "open 24700"])
	assert_eq(router.open_ports, [24700])
	assert_eq(router_port.address_to_give(), "%s:24700" % [OUTSIDE])


func test_another_port_while_the_router_is_asked_closes_the_first() -> void:
	host_link.host()
	router_port.open(PORT)
	router_port.open(24700)
	router_port.finish()
	assert_eq(router.asked, ["open %d" % [PORT], "open 24700", "close %d" % [PORT]], "the first is closed once it has been opened")
	assert_eq(router.open_ports, [24700])
	assert_eq(router_port.state, RouterPort.State.OPEN)
	assert_eq(router_port.address_to_give(), "%s:24700" % [OUTSIDE])


func test_hosting_again_while_the_port_is_closed_opens_it_again() -> void:
	host_link.host()
	router_port.open(PORT)
	router_port.finish()
	router_port.close()
	router_port.open(PORT)
	router_port.finish()
	assert_eq(router.asked, ["open %d" % [PORT], "close %d" % [PORT], "open %d" % [PORT]], "opened after it was closed, not before")
	assert_eq(router.open_ports, [PORT])
	assert_eq(router_port.state, RouterPort.State.OPEN)


func test_stopping_again_while_the_port_is_closed_leaves_it_closed() -> void:
	host_link.host()
	router_port.open(PORT)
	router_port.finish()
	router_port.close()
	router_port.open(PORT)
	router_port.close()
	router_port.finish()
	assert_eq(router.asked, ["open %d" % [PORT], "close %d" % [PORT]], "the open that was waiting is not asked")
	assert_eq(router.open_ports, [])
	assert_eq(router_port.state, RouterPort.State.CLOSED)


func test_the_port_is_closed_when_the_game_closes() -> void:
	host_link.host()
	router_port.open(PORT)
	router_port.finish()
	remove_child(router_port)
	assert_eq(router.open_ports, [], "it waits for the router before it goes")
	assert_eq(router.asked, ["open %d" % [PORT], "close %d" % [PORT]])
	router_port.free()


func test_the_port_is_closed_when_the_game_closes_while_the_router_is_asked() -> void:
	host_link.host()
	router_port.open(PORT)
	remove_child(router_port)
	assert_eq(router.open_ports, [])
	assert_eq(router.asked, ["open %d" % [PORT], "close %d" % [PORT]])
	router_port.free()
