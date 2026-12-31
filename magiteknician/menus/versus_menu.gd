extends Transitionable
## Where two players find each other before a duel. One hosts, the other
## joins by address, and when both are there the host begins.

const DEFAULT_ADDRESS := "127.0.0.1"
const NOBODY_NEARBY := "Nobody nearby is hosting. A host further off can be joined by address."
const NOT_LISTENING := "Hosts nearby cannot be listened for: %s. A host can still be joined by address."
## Said to a host while they wait, with the port they host on.
const FROM_FURTHER_OFF := "From another network, a challenger can join only if your router forwards UDP port %d to this machine, or if you are both on one VPN, such as Tailscale."
## Said to a host while their router is asked to open the port.
const ASKING_ROUTER := "Asking your router to open it for a challenger on another network."
## Said to a host once their router has, with where a challenger joins.
const ROUTER_OPENED := "Your router has opened it. A challenger on another network joins at %s."
## Said after why the router did not open the port, with the port.
const FORWARD_BY_HAND := "Forward UDP port %d by hand, or share a VPN."
## What the button beside the address says, before and after it copies.
const COPY := "Copy"
const COPIED := "Copied"
## Said when no machine could be found by the name that was written.
const NO_SUCH_NAME := "No machine called %s could be found. Check the name, or write the host's address."
const UNREACHABLE := "The host at %s could not be reached."
## Said when the port to host on is the one hosts call out on, with it.
const CALLING_PORT := "Port %d is the one hosts call out on, and a duel cannot be hosted on it. Choose another beside Host a duel."
## Said when nobody answered: where, after how many seconds, and the port.
const NO_ANSWER := "Nobody answered at %s within %d seconds. Check the address and the port. A host on another network has to forward UDP port %d to their machine, or be on one VPN with you."
## How long the other player has to say who they are once the two are
## joined, in seconds. One who says nothing is not a player of this game,
## and would keep a host's one place taken.
const GREETING_SECONDS := 10.0
const DIFFERENT_VERSION := "They have a different version of the game, and the two cannot duel."
const UNREADABLE_GREETING := "Their game said who they are in a way this one cannot read, and the two cannot duel."
const NO_SPELLS_IN_COMMON := "Their game has none of the spells this one has, and the two cannot duel."
## Said when they did not say who they are, with how many seconds they had.
const NO_GREETING := "They did not say who they are within %d seconds, and have been let go."

const MenuTones := preload("res://magiteknician/menus/menu_tones.gd")

@onready var player_name: LineEdit = %PlayerName
@onready var address: LineEdit = %Address
@onready var host_button: Button = %Host
@onready var join_button: Button = %Join
@onready var begin_button: Button = %Begin
@onready var status: Label = %Status
@onready var spells_button: Button = %Spells
@onready var port_box: SpinBox = %Port
@onready var open_port_box: CheckBox = %OpenPort
@onready var public_address: Label = %PublicAddress
@onready var copy_button: Button = %CopyAddress
@onready var nearby: VBoxContainer = %Nearby
@onready var nobody_nearby: Label = %NobodyNearby
@onready var beacon: HostBeacon = $Beacon
@onready var finder: HostFinder = $Finder
@onready var loadout: LoadoutPanel = $Loadout
@onready var fade: ColorRect = $FadeTransition

## What carries the messages. The game's own link unless a test says
## otherwise.
var link: Node
## What asks the router to open the port. The game's own unless a test
## says otherwise.
var router_port: RouterPort

var _their_name: String = ""
var _their_spells: Array[StringName] = []
# The spells both games have. Until the other has said, every spell.
var _in_common: Array[StringName] = Loadout.every_spell()
var _destination: String = ""
# Where the host being looked for is, or was last, as "address" and "port".
var _joining: Dictionary = {}
# The player of the menu's tones, which the hosts nearby are given theirs
# by as they are listed.
var _tones = null
# Seconds the other player has been joined without saying who they are.
var _unanswered_for: float = 0.0


func _ready() -> void:
	if link == null:
		link = Net
	if router_port == null:
		router_port = Router
	player_name.text = Session.versus_written_name
	# The address last written, or this machine's.
	address.text = Settings.versus_address if not Settings.versus_address.is_empty() else DEFAULT_ADDRESS
	begin_button.disabled = true
	status.text = "Host a duel, or join one."
	spells_button.text = LoadoutPanel.summary(Settings.versus_spells)
	loadout.changed.connect(_on_spells_chosen)
	port_box.min_value = 1024
	port_box.max_value = 65535
	port_box.value = Settings.versus_port
	port_box.value_changed.connect(func (value): Settings.choose_versus_port(int(value)))
	open_port_box.set_pressed_no_signal(Settings.versus_open_port)
	open_port_box.toggled.connect(Settings.choose_versus_open_port)
	finder.changed.connect(_list_hosts)
	# Before the hosts are listed, so that they are listed with their tone.
	_tones = MenuTones.give(self, [spells_button, host_button, join_button, begin_button, $Back])
	# Opening the port is part of hosting.
	MenuTones.give_like(_tones, [open_port_box, copy_button], host_button)
	listen_for_hosts()
	link.received.connect(_on_received)
	link.peer_joined.connect(_on_peer_joined)
	link.joined.connect(_on_joined)
	link.join_failed.connect(_on_join_failed)
	link.peer_left.connect(_on_peer_left)
	router_port.changed.connect(_on_router_changed)
	_show_public_address()
	fade.end_transition()


func _exit_tree() -> void:
	link.received.disconnect(_on_received)
	link.peer_joined.disconnect(_on_peer_joined)
	link.joined.disconnect(_on_joined)
	link.join_failed.disconnect(_on_join_failed)
	link.peer_left.disconnect(_on_peer_left)
	router_port.changed.disconnect(_on_router_changed)


func _process(delta: float) -> void:
	wait_for_greeting(delta)


## Lets `seconds` go by for the other player to say who they are. One who
## has not said within GREETING_SECONDS of the two being joined is let go.
func wait_for_greeting(seconds: float) -> void:
	if _is_leaving() or not link.is_joined() or not _their_name.is_empty():
		_unanswered_for = 0.0
		return
	_unanswered_for += seconds
	if _unanswered_for >= GREETING_SECONDS:
		_part_with_them(NO_GREETING % [roundi(GREETING_SECONDS)])


func my_name() -> String:
	return DuelProtocol.tidy_name(player_name.text, "Host" if link.role == NetLink.Role.HOST else "Guest")


## The port that is hosted on, and joined at unless the address says
## another.
func port() -> int:
	return Settings.tidy_port(int(port_box.value))


## Begins to listen for hosts calling out nearby.
func listen_for_hosts() -> void:
	beacon.stop()
	var error := finder.listen()
	nobody_nearby.text = NOBODY_NEARBY if error == OK else NOT_LISTENING % [error_string(error)]
	_list_hosts()


func _on_host_pressed() -> void:
	# The buttons can still be pressed while the menu fades out. A duel hosted
	# then would go on being hosted with no menu to say so.
	if _is_leaving():
		return
	if port() == HostBeacon.DISCOVERY_PORT:
		status.text = CALLING_PORT % [port()]
		return
	_forget_them()
	var error: Error = link.host(port())
	if error != OK:
		status.text = "Could not host on port %d: %s." % [port(), error_string(error)]
		return
	if Settings.versus_open_port:
		# Answered later. The port is closed again when hosting ends.
		router_port.open(port())
	status.text = waiting_for_a_challenger()
	# A host calls out, and has nobody to listen for.
	finder.stop()
	beacon.call_out(my_name(), port())
	_lock_choices(true)


func _on_join_pressed() -> void:
	if _is_leaving():
		return
	var where := HostAddress.read(address.text, port())
	if where.has("problem"):
		status.text = where["problem"]
		return
	# Kept for next time as it was written, so that a name stays a name.
	Settings.choose_versus_address(address.text)
	join(where["address"], where["port"])


func _on_address_submitted(_written: String) -> void:
	# Enter in the address is Join, while there is joining to be done.
	if not join_button.disabled:
		_on_join_pressed()


## Looks for a host at `at_address`, on `at_port`.
func join(at_address: String, at_port: int) -> void:
	if _is_leaving():
		return
	_forget_them()
	_joining = {"address": at_address, "port": at_port}
	var at := HostAddress.written(at_address, at_port)
	var error: Error = link.join(at_address, at_port)
	if error != OK:
		status.text = "Could not look for a host at %s: %s." % [at, error_string(error)]
		return
	status.text = "Looking for a host at %s." % [at]
	_lock_choices(true)


## What a host is told while they wait: the port they are on, and what a
## challenger on another network needs of it.
func waiting_for_a_challenger() -> String:
	return "Waiting for a challenger on port %d. %s" % [port(), how_to_reach_me()]


## What a challenger on another network needs to reach this host: what the
## router said, if it was asked to open the port, or what to forward.
func how_to_reach_me() -> String:
	match router_port.state:
		RouterPort.State.ASKING:
			return ASKING_ROUTER
		RouterPort.State.OPEN:
			var at := router_port.address_to_give()
			return router_port.problem if at.is_empty() else ROUTER_OPENED % [at]
		RouterPort.State.REFUSED:
			return "%s %s" % [router_port.problem, FORWARD_BY_HAND % [port()]]
	return FROM_FURTHER_OFF % [port()]


func _on_router_changed() -> void:
	_show_public_address()
	# Until a challenger comes, the host is told how one can.
	if link.role == NetLink.Role.HOST and not link.is_joined() and not _is_leaving():
		status.text = waiting_for_a_challenger()


# Shows where a challenger on another network joins, and the button that
# copies it, while there is such a place.
func _show_public_address() -> void:
	var at := router_port.address_to_give()
	public_address.text = at
	public_address.visible = not at.is_empty()
	copy_button.visible = not at.is_empty()
	copy_button.text = COPY


func _on_copy_address_pressed() -> void:
	var at := router_port.address_to_give()
	if at.is_empty() or not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		return
	DisplayServer.clipboard_set(at)
	copy_button.text = COPIED


## Why the host that was looked for could not be joined, as the link says.
func why_not_joined() -> String:
	var at_address := str(_joining.get("address", ""))
	var at_port := int(_joining.get("port", port()))
	var at := HostAddress.written(at_address, at_port)
	match link.failure:
		NetLink.Failure.NO_SUCH_NAME:
			return NO_SUCH_NAME % [at_address]
		NetLink.Failure.UNREACHABLE:
			return UNREACHABLE % [at]
	return NO_ANSWER % [at, roundi(link.join_timeout_seconds), at_port]


func _list_hosts() -> void:
	for child in nearby.get_children():
		nearby.remove_child(child)
		child.queue_free()
	nobody_nearby.visible = finder.hosts.is_empty()
	for host in finder.hosts:
		var button := Button.new()
		button.text = HostFinder.label_of(host)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 36)
		button.clip_text = true
		button.disabled = link.role != NetLink.Role.NONE
		button.pressed.connect(_on_nearby_pressed.bind(host))
		nearby.add_child(button)
		if _tones != null:
			# Pressing a host is joining it.
			MenuTones.give_like(_tones, [button], join_button)


func _on_nearby_pressed(host: Dictionary) -> void:
	var at_port := int(host["port"])
	# Written so that Join, or Enter in the address, finds the same host
	# again: with its port, if it is not on the one beside Host.
	var shown: String = host["address"] if at_port == port() else HostAddress.written(host["address"], at_port)
	address.text = shown
	join(host["address"], at_port)


func _on_spells_pressed() -> void:
	loadout.open(SpellLibrary.all(), Settings.versus_spells)


func _on_spells_chosen(chosen: Array[StringName]) -> void:
	Settings.choose_versus_spells(chosen)
	spells_button.text = LoadoutPanel.summary(Settings.versus_spells)


func _on_peer_joined() -> void:
	status.text = "Somebody has joined."
	link.send(DuelProtocol.hello(my_name(), Settings.versus_spells))


func _on_joined() -> void:
	status.text = "Joined. Waiting for the host."
	link.send(DuelProtocol.hello(my_name(), Settings.versus_spells))


func _on_join_failed() -> void:
	status.text = why_not_joined()
	_lock_choices(false)
	_list_hosts()


func _on_peer_left() -> void:
	if _is_leaving():
		# On the way to the arena, which finds out for itself that they
		# have gone. What it was to be given is not undone here, and there
		# is no duel here to call out. A host lets go of its place now: it
		# would otherwise be free while the menu fades, and whoever took it
		# would be taken in the arena for the one who left.
		link.close()
		return
	_forget_them()
	if link.role == NetLink.Role.HOST:
		status.text = "They have left. %s" % [waiting_for_a_challenger()]
		beacon.call_out(my_name(), port())
	else:
		status.text = "The host has gone."
		_lock_choices(false)
		_list_hosts()


func _on_received(contents: Dictionary) -> void:
	if _is_leaving():
		return
	if DuelProtocol.type_of(contents) == DuelProtocol.HELLO:
		_on_greeted(contents)
		return
	if not DuelProtocol.problems(contents).is_empty():
		return
	match contents[DuelProtocol.TYPE]:
		DuelProtocol.START:
			if link.role == NetLink.Role.GUEST:
				# The host says what each of us brings. What it says of
				# me is what it will let me cast.
				var mine := DuelProtocol.spells_in(contents, "guest_spells")
				if not mine.is_empty():
					Session.versus_spells = mine
				_their_spells = DuelProtocol.spells_in(contents, "host_spells")
				_enter_arena(contents["guest"], contents["host"], false)


# Takes the other player's greeting: who they are, which version of the
# game they have, and what they bring.
func _on_greeted(greeting: Dictionary) -> void:
	# The version is looked at first. A greeting from another version may
	# have another shape, and is to be told as another version, not as
	# something that cannot be read.
	var version: Variant = greeting.get("version")
	if (version is int or version is float) and int(version) != DuelProtocol.VERSION:
		_part_with_them(DIFFERENT_VERSION)
		return
	if not DuelProtocol.problems(greeting).is_empty():
		_part_with_them(UNREADABLE_GREETING)
		return
	var in_common := DuelProtocol.spells_in_common(greeting)
	if in_common.is_empty():
		# Neither could cast a spell the other's game has heard of.
		_part_with_them(NO_SPELLS_IN_COMMON)
		return
	_their_name = DuelProtocol.tidy_name(greeting["name"], "Guest" if link.role == NetLink.Role.HOST else "Host")
	_in_common = in_common
	_their_spells = Loadout.in_common(DuelProtocol.spells_in(greeting), _in_common)
	if _their_spells.is_empty() and greeting.has("spells"):
		# They brought nothing this game has, and bring what it has.
		_their_spells = Loadout.tidy([], _in_common)
	if link.role == NetLink.Role.HOST:
		status.text = "%s has joined. Begin when you are ready." % [_their_name]
		begin_button.disabled = false
		# There is room for one, and they have come.
		beacon.stop()
	else:
		status.text = "Joined %s. Waiting for them to begin." % [_their_name]


func _on_begin_pressed() -> void:
	if _is_leaving() or link.role != NetLink.Role.HOST or _their_name.is_empty():
		return
	var names := DuelProtocol.names_for_duel(my_name(), _their_name)
	link.send(DuelProtocol.start(names[0], names[1], what_i_bring(), _their_spells))
	_enter_arena(names[0], names[1], true)


## The spells I chose, of those both games have.
func what_i_bring() -> Array[StringName]:
	return Loadout.tidy(Loadout.in_common(Settings.versus_spells, _in_common), _in_common)


func _on_back_pressed() -> void:
	if _is_leaving():
		# On the way to the arena, which would say that the other player had
		# left if they were let go of now.
		return
	link.close()
	router_port.close()
	beacon.stop()
	finder.stop()
	# Keep the name for next time.
	Session.versus_written_name = player_name.text.strip_edges()
	_go_to(Session.MAIN_MENU_SCENE)


func _enter_arena(mine: String, theirs: String, hosting: bool) -> void:
	# What was written is kept for next time, and not the name the duel
	# gives: that may be told apart from theirs, or made up for nobody.
	Session.versus_written_name = player_name.text.strip_edges()
	Session.versus_name = mine
	Session.versus_foe_name = theirs
	Session.versus_foe_spells = _their_spells
	Session.versus_is_host = hosting
	if hosting or Session.versus_spells.is_empty():
		Session.versus_spells = what_i_bring()
	_go_to(Session.VERSUS_ARENA_SCENE)


func _forget_them() -> void:
	_their_name = ""
	_their_spells = []
	_in_common = Loadout.every_spell()
	Session.versus_spells = []
	begin_button.disabled = true


# Lets go of the other player, says `why`, and leaves the menu as it was
# before hosting or joining.
func _part_with_them(why: String) -> void:
	link.close()
	_forget_them()
	status.text = why
	_lock_choices(false)
	if not finder.is_listening:
		# This was the host, and there is no duel here to call out any
		# more. A guest has been listening all along.
		listen_for_hosts()


# True once the menu is on its way out, to the arena or back.
func _is_leaving() -> bool:
	return not _destination.is_empty()


func _lock_choices(locked: bool) -> void:
	host_button.disabled = locked
	join_button.disabled = locked
	# What is brought has been said, once there is somebody to say it to.
	spells_button.disabled = locked
	port_box.editable = not locked
	open_port_box.disabled = locked
	for button: Button in nearby.get_children():
		button.disabled = locked
	player_name.editable = not locked
	address.editable = not locked


func _go_to(scene_path: String) -> void:
	if not _destination.is_empty():
		return
	_destination = scene_path
	fade.start_transition()


func _on_fade_transition_timeout() -> void:
	# The same signal fires when the fade that opens the scene ends.
	if not _destination.is_empty():
		get_tree().change_scene_to_file(_destination)
