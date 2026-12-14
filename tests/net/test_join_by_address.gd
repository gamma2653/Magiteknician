extends TestCase
## Joining a host by its address: what can be written, what is said when
## it cannot be joined, and the address that is remembered.

const MENU := preload("res://magiteknician/menus/versus_menu.tscn")
const VersusMenu := preload("res://magiteknician/menus/versus_menu.gd")
const USUAL := NetLink.DEFAULT_PORT

var host_link: FakeLink
var guest_link: FakeLink


func before_each() -> void:
	FakeLink.forget_hosts()
	forget_settings()
	host_link = add_managed(FakeLink.new())
	guest_link = add_managed(FakeLink.new())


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
	add_managed(menu)
	menu.player_name.text = player_name
	return menu


func _where(address: String, port: int) -> Dictionary:
	return {"address": address, "port": port}


# What can be written

func test_an_address_of_the_short_kind() -> void:
	assert_eq(HostAddress.read("192.168.1.20", USUAL), _where("192.168.1.20", USUAL))
	assert_eq(HostAddress.read("  192.168.1.20:24700 ", USUAL), _where("192.168.1.20", 24700))
	assert_eq(HostAddress.read("100.101.102.103:24653", 24700), _where("100.101.102.103", 24653), "an address on a VPN is an address")


func test_a_name() -> void:
	assert_eq(HostAddress.read("duel.example.net", USUAL), _where("duel.example.net", USUAL))
	assert_eq(HostAddress.read("hanas-machine:24700", USUAL), _where("hanas-machine", 24700))
	assert_eq(HostAddress.read("hanas-machine.local.", USUAL), _where("hanas-machine.local.", USUAL), "a name can end with a dot")
	assert_eq(HostAddress.read("localhost", USUAL), _where("localhost", USUAL))
	assert_eq(HostAddress.read("HANA.Example.NET", USUAL), _where("HANA.Example.NET", USUAL))
	assert_eq(HostAddress.read("HANA_PC:24700", USUAL), _where("HANA_PC", 24700), "Windows lets a machine be called this")


func test_an_address_of_the_long_kind() -> void:
	assert_eq(HostAddress.read("fe80::1", USUAL), _where("fe80::1", USUAL), "its colons are its own")
	assert_eq(HostAddress.read("::1", USUAL), _where("::1", USUAL))
	assert_eq(HostAddress.read("[2001:db8::1]", USUAL), _where("2001:db8::1", USUAL))
	assert_eq(HostAddress.read("[2001:db8::1]:24700", USUAL), _where("2001:db8::1", 24700), "with a port, it is in brackets")
	assert_eq(HostAddress.read(" [::1]:24700 ", USUAL), _where("::1", 24700))
	for whole in ["2001:db8:0:0:0:0:0:1", "2001:DB8::", "1:2:3:4:5:6:7::", "::ffff:192.168.1.20"]:
		assert_eq(HostAddress.read(whole, USUAL), _where(whole, USUAL), whole)


func test_any_port_can_be_joined() -> void:
	assert_eq(HostAddress.read("192.168.1.20:80", USUAL), _where("192.168.1.20", 80), "a router can send any port on to the host's")
	assert_eq(HostAddress.read("192.168.1.20:1", USUAL), _where("192.168.1.20", 1))
	assert_eq(HostAddress.read("192.168.1.20:65535", USUAL), _where("192.168.1.20", 65535))


func test_what_is_not_an_address_is_not_joined() -> void:
	for wrong in [
		"300.1.1.1", "192.168.1", "192.168.1.20.5", "192.168.1.+20", "::ffff:192.168.1.+20",
		"hana's machine", "hana machine", "-hana.example", "hana-.example", "hana..example", ".",
		"a".repeat(64) + ".example", "a.".repeat(130) + "example",
		"fe80::1:24653x", "fe80::g", "[hana.example]:24653", "[]",
		"http://hana.example", "192.168.1.20:24653:1", "192.168.1.20:80:1",
		"1:2:3", "a:b:c", "[1:2:3]:24700", ":::", "::1::2", "1:2:3:4:5:6:7:",
		"1:2:3:4:5:6:7:8:9", "1:2:3:4:5:6:7:8::", "::ffff:192.168.1", "192.168.1.20::1",
	]:
		var read := HostAddress.read(wrong, USUAL)
		assert_true(read.has("problem"), wrong.left(60))
		assert_false(read.has("address"), wrong.left(60))


func test_what_is_wrong_is_said() -> void:
	assert_eq(HostAddress.read("", USUAL)["problem"], HostAddress.NOTHING_WRITTEN)
	assert_eq(HostAddress.read("   ", USUAL)["problem"], HostAddress.NOTHING_WRITTEN)
	assert_eq(HostAddress.read(":24700", USUAL)["problem"], HostAddress.NOTHING_WRITTEN)
	assert_eq(HostAddress.read("192.168.1.20:", USUAL)["problem"], HostAddress.NO_PORT % [USUAL])
	assert_eq(HostAddress.read("192.168.1.20:abc", USUAL)["problem"], HostAddress.NOT_A_PORT % ["abc"])
	assert_eq(HostAddress.read("192.168.1.20:0", USUAL)["problem"], HostAddress.NOT_A_PORT % ["0"])
	assert_eq(HostAddress.read("192.168.1.20:65536", USUAL)["problem"], HostAddress.NOT_A_PORT % ["65536"])
	assert_eq(HostAddress.read("192.168.1.20:123456", USUAL)["problem"], HostAddress.NOT_A_PORT % ["123456"])
	assert_eq(HostAddress.read("192.168.1.20:+24700", USUAL)["problem"], HostAddress.NOT_A_PORT % ["+24700"])
	assert_eq(HostAddress.read("[::1", USUAL)["problem"], HostAddress.UNCLOSED)
	assert_eq(HostAddress.read("[::1]24700", USUAL)["problem"], HostAddress.AFTER_BRACKETS)
	assert_eq(HostAddress.read("[::1]:", USUAL)["problem"], HostAddress.NO_PORT % [USUAL])
	assert_eq(HostAddress.read("300.1.1.1", USUAL)["problem"], HostAddress.NOT_AN_ADDRESS % ["300.1.1.1"])
	assert_eq(HostAddress.read("300.1.1.1:24700", USUAL)["problem"], HostAddress.NOT_AN_ADDRESS % ["300.1.1.1"])
	var long_one: String = HostAddress.read("x".repeat(500) + "!", USUAL)["problem"]
	assert_lt(long_one.length(), HostAddress.NOT_AN_ADDRESS.length() + HostAddress.LONGEST_SHOWN, "what was written is said back short")


func test_where_is_written_as_it_is_read() -> void:
	for where in [_where("192.168.1.20", 24653), _where("hana.example", 80), _where("2001:db8::1", 24700)]:
		var text := HostAddress.written(where["address"], where["port"])
		assert_eq(HostAddress.read(text, 1), where, text)
	assert_eq(HostAddress.written("::1", 24653), "[::1]:24653")
	assert_eq(HostAddress.written("192.168.1.20", 24653), "192.168.1.20:24653")


# In the menu

func test_what_is_wrong_is_said_and_nothing_is_joined() -> void:
	var menu := _menu(guest_link, "Gil")
	menu.address.text = "192.168.1.20:"
	menu._on_join_pressed()
	assert_eq(guest_link.role, NetLink.Role.NONE)
	assert_eq(menu.status.text, HostAddress.NO_PORT % [USUAL])
	assert_false(menu.join_button.disabled, "so it can be put right")
	assert_true(menu.address.editable)


func test_the_usual_port_is_the_one_beside_host() -> void:
	assert_eq(USUAL, Settings.versus_port, "the port a host nearby is on")
	host_link.host(24700)
	var menu := _menu(guest_link, "Gil")
	menu.port_box.value = 24700
	menu.address.text = "127.0.0.1"
	menu._on_join_pressed()
	_settle()
	assert_eq(guest_link.other, host_link)


func test_an_address_of_the_long_kind_is_looked_for() -> void:
	var menu := _menu(guest_link, "Gil")
	menu.address.text = "[::1]:24700"
	menu._on_join_pressed()
	assert_eq(guest_link.role, NetLink.Role.GUEST)
	assert_eq(menu.status.text, "Looking for a host at [::1]:24700.")
	assert_true(menu.join_button.disabled, "one host at a time")


func test_a_name_nobody_has_is_said() -> void:
	var menu := _menu(guest_link, "Gil")
	menu.address.text = "hanas-machine"
	menu._on_join_pressed()
	_settle()
	assert_eq(guest_link.failure, NetLink.Failure.NO_SUCH_NAME)
	assert_eq(menu.status.text, VersusMenu.NO_SUCH_NAME % ["hanas-machine"])
	assert_false(menu.join_button.disabled)


func test_nobody_answering_is_said_with_what_to_look_at() -> void:
	var menu := _menu(guest_link, "Gil")
	menu.address.text = "127.0.0.1:24700"
	menu._on_join_pressed()
	_settle()
	assert_eq(guest_link.failure, NetLink.Failure.NO_ANSWER)
	assert_eq(menu.status.text, VersusMenu.NO_ANSWER % ["127.0.0.1:24700", 6, 24700])
	assert_true("UDP port 24700" in menu.status.text, "the port to forward is the one that was joined at")
	assert_false(menu.join_button.disabled)


func test_a_host_that_cannot_be_reached_is_said() -> void:
	host_link.host()
	guest_link.fails_with = NetLink.Failure.UNREACHABLE
	var menu := _menu(guest_link, "Gil")
	menu.address.text = "127.0.0.1"
	menu._on_join_pressed()
	_settle()
	assert_null(guest_link.other)
	assert_eq(menu.status.text, VersusMenu.UNREACHABLE % ["127.0.0.1:%d" % [USUAL]])
	assert_false(menu.join_button.disabled)


func test_a_host_is_told_what_to_forward() -> void:
	var hosting := _menu(host_link, "Hana")
	hosting.port_box.value = 24700
	hosting._on_host_pressed()
	assert_true("Waiting for a challenger on port 24700" in hosting.status.text)
	assert_true("UDP port 24700" in hosting.status.text)
	assert_true("VPN" in hosting.status.text)
	var joining := _menu(guest_link, "Gil")
	joining.address.text = "127.0.0.1:24700"
	joining._on_join_pressed()
	_settle()
	guest_link.close()
	assert_true("They have left" in hosting.status.text)
	assert_true("UDP port 24700" in hosting.status.text, "and again when they have gone")


func test_a_host_nearby_is_written_so_it_can_be_joined_again() -> void:
	var menu := _menu(guest_link, "Gil")
	menu.finder.hear(JSON.stringify(HostBeacon.announcement("Hana", 24700)), "127.0.0.1")
	(menu.nearby.get_child(0) as Button).pressed.emit()
	_settle()
	assert_eq(guest_link.failure, NetLink.Failure.NO_ANSWER, "nobody is there yet")
	assert_eq(menu.address.text, "127.0.0.1:24700")
	host_link.host(24700)
	menu.address.text_submitted.emit(menu.address.text)
	_settle()
	assert_eq(guest_link.other, host_link, "and Enter finds it at its own port")


func test_enter_in_the_address_joins() -> void:
	host_link.host(24700)
	var menu := _menu(guest_link, "Gil")
	menu.address.text = "127.0.0.1:24700"
	menu.address.text_submitted.emit(menu.address.text)
	_settle()
	assert_eq(guest_link.other, host_link)
	menu.address.text_submitted.emit(menu.address.text)
	_settle()
	assert_eq(guest_link.other, host_link, "and does nothing while there is no joining to be done")


# What is remembered

func test_with_nothing_remembered_the_address_is_this_machine() -> void:
	assert_eq(Settings.versus_address, "")
	var menu := _menu(guest_link, "Gil")
	assert_eq(menu.address.text, VersusMenu.DEFAULT_ADDRESS)


func test_the_last_address_is_remembered() -> void:
	var menu := _menu(guest_link, "Gil")
	menu.address.text = "  hana.example:24700 "
	menu._on_join_pressed()
	assert_eq(Settings.versus_address, "hana.example:24700", "as it was written, and not as it was found")
	Settings.reset()
	assert_eq(Settings.versus_address, "")
	assert_true(Settings.read())
	assert_eq(Settings.versus_address, "hana.example:24700")
	var again := _menu(host_link, "Gil")
	assert_eq(again.address.text, "hana.example:24700")


func test_an_address_that_is_wrong_is_not_remembered() -> void:
	var menu := _menu(guest_link, "Gil")
	menu.address.text = "192.168.1.20:"
	menu._on_join_pressed()
	assert_eq(Settings.versus_address, "")
	assert_false(FileAccess.file_exists(Settings.path))


func test_a_remembered_address_that_is_not_text_is_ignored() -> void:
	var file := FileAccess.open(Settings.path, FileAccess.WRITE)
	file.store_string('{"version": 1, "versus_address": 7}')
	file.close()
	assert_true(Settings.read())
	assert_eq(Settings.versus_address, "")
	file = FileAccess.open(Settings.path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "versus_address": "x".repeat(1000)}))
	file.close()
	assert_true(Settings.read())
	assert_eq(Settings.versus_address.length(), Settings.LONGEST_ADDRESS, "and one too long is cut short")
