class_name NetLink
extends Node
## Carries messages between two machines over ENet.
##
## One side hosts and the other joins. After that the two are equals as
## far as the link is concerned: either can send(), and what the other
## sent comes out of `received`. What the messages mean is not the link's
## business; DuelProtocol says what they are, and DuelHost and DuelGuest
## act on them.
##
## The link uses whatever multiplayer API the node was given, so two of
## them can be joined inside one running game, each under a branch of the
## tree with an API of its own. That is how it is tested.

## A message arrived from the other side.
signal received(contents: Dictionary)
## Hosting: somebody joined.
signal peer_joined
## The other side has gone, whichever side this is.
signal peer_left
## Joining: the host was reached.
signal joined
## Joining: the host could not be reached.
signal join_failed
## Something arrived that was not a message, and was thrown away.
signal refused(reason: String)

enum Role { NONE, HOST, GUEST }

## Why a guest's last try to join came to nothing.
enum Failure {
	## It has not failed.
	NONE,
	## No machine could be found by the name the host was given by.
	NO_SUCH_NAME,
	## The host could not be reached, or would not have us.
	UNREACHABLE,
	## Nobody answered within `join_timeout_seconds`.
	NO_ANSWER,
}

const DEFAULT_PORT := 24653
## A duel is between two. The host takes one guest.
const MAX_GUESTS := 1
## Nothing in a duel needs a message anywhere near this long, in bytes.
const MAX_MESSAGE_BYTES := 8192

## How long a guest waits for a host to answer, in seconds. ENet's own
## patience runs to half a minute, which is a long time to look at a menu.
var join_timeout_seconds: float = 6.0

var role: Role = Role.NONE
## The id of the peer at the other end, or 0 while there is none.
var other_peer: int = 0
## Why the last try to join failed, once `join_failed` has said it did.
var failure: Failure = Failure.NONE

var _joining_for: float = 0.0
# The name of the host being looked up, as the resolver knows it, or
# IP.RESOLVER_INVALID_ID while no name is.
var _looking_up: int = IP.RESOLVER_INVALID_ID
# The port to join at once the name has been found.
var _port_to_join: int = DEFAULT_PORT

# Names that were let go of while the resolver was still looking them up.
# Each keeps its place with the resolver until it is done: the place would
# otherwise go to the next name, and be given the answer to this one. The
# resolver is the engine's, so every link shares the one list.
static var _let_go: Array[int] = []


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


## Waits for a guest on `port`.
func host(port: int = DEFAULT_PORT) -> Error:
	close()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, MAX_GUESTS)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	role = Role.HOST
	return OK


## Looks for a host at `address`, which is the number of its machine or
## the machine's name. A name is looked up while the game goes on, and the
## time that takes counts against `join_timeout_seconds`.
func join(address: String, port: int = DEFAULT_PORT) -> Error:
	close()
	failure = Failure.NONE
	_joining_for = 0.0
	if address.is_valid_ip_address():
		return _reach(address, port)
	# The engine remembers the names it has found. A machine at home can be
	# given a new address while the game is open, so it is asked afresh.
	IP.clear_cache(address)
	_clear_away()
	_looking_up = IP.resolve_hostname_queue_item(address, IP.TYPE_ANY)
	if _looking_up == IP.RESOLVER_INVALID_ID:
		return ERR_BUSY
	_port_to_join = port
	role = Role.GUEST
	return OK


# Sets out for the host at `address`, which is a number and not a name.
func _reach(address: String, port: int) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	role = Role.GUEST
	return OK


func _process(delta: float) -> void:
	if role != Role.GUEST or is_joined():
		return
	if _looking_up != IP.RESOLVER_INVALID_ID:
		_look_up()
		if role != Role.GUEST:
			return
	_joining_for += delta
	if _joining_for >= join_timeout_seconds:
		# A name still being looked up after all this time is as good as
		# not found: no host was ever tried.
		_fail(Failure.NO_SUCH_NAME if _looking_up != IP.RESOLVER_INVALID_ID else Failure.NO_ANSWER)


# Sees whether the name of the host has been found, and sets out for it
# if it has.
func _look_up() -> void:
	var status := IP.get_resolve_item_status(_looking_up)
	if status == IP.RESOLVER_STATUS_WAITING:
		return
	var found := ""
	if status == IP.RESOLVER_STATUS_DONE:
		found = address_to_try(IP.get_resolve_item_addresses(_looking_up))
	IP.erase_resolve_item(_looking_up)
	_looking_up = IP.RESOLVER_INVALID_ID
	if found.is_empty():
		_fail(Failure.NO_SUCH_NAME)
	elif _reach(found, _port_to_join) != OK:
		_fail(Failure.UNREACHABLE)


## Which of the addresses `found` for a name to set out for: the first of
## the short kind, which is the kind a home router forwards a port to, or
## the first there is. Empty if none was found.
static func address_to_try(found: Array) -> String:
	for address: String in found:
		if not (":" in address):
			return address
	return "" if found.is_empty() else str(found[0])


## Lets go of the other side and stops hosting or joining. This side is not
## told that the other has gone: `peer_left` is for the other side going,
## and it is the other side that is told.
func close() -> void:
	# Forgotten first, so that nothing said of the peer while it is let go
	# of reads as that peer leaving.
	role = Role.NONE
	other_peer = 0
	if _looking_up != IP.RESOLVER_INVALID_ID:
		_let_go.append(_looking_up)
		_looking_up = IP.RESOLVER_INVALID_ID
		_clear_away()
	if multiplayer.multiplayer_peer != null and multiplayer.multiplayer_peer is not OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


# Gives back the places of the names let go of that the resolver is done
# with. Those it is still looking up are left for the next time.
static func _clear_away() -> void:
	for id: int in _let_go.duplicate():
		if IP.get_resolve_item_status(id) != IP.RESOLVER_STATUS_WAITING:
			IP.erase_resolve_item(id)
			_let_go.erase(id)


func is_joined() -> bool:
	return other_peer != 0


## Sends a message to the other side. Returns false if there is nobody to
## send it to, or it is too long to send.
func send(contents: Dictionary) -> bool:
	if not is_joined():
		return false
	var text := JSON.stringify(contents)
	if text.to_utf8_buffer().size() > MAX_MESSAGE_BYTES:
		push_warning("A message of type '%s' is too long to send." % [contents.get(DuelProtocol.TYPE, "?")])
		return false
	_deliver.rpc_id(other_peer, text)
	return true


## Takes what the other side sent. Everything that arrives comes through
## here, and none of it is trusted to be a message until it has been read.
@rpc("any_peer", "call_remote", "reliable")
func _deliver(text: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender != other_peer:
		refused.emit("It came from somebody who is not in the duel.")
		return
	accept(text)


## Reads `text` as a message and passes it on, or refuses it.
func accept(text: String) -> void:
	if text.to_utf8_buffer().size() > MAX_MESSAGE_BYTES:
		refused.emit("It was too long.")
		return
	var json := JSON.new()
	if json.parse(text) != OK:
		refused.emit("It was not JSON.")
		return
	if json.data is not Dictionary:
		refused.emit("It was not a message.")
		return
	received.emit(json.data)


func _on_peer_connected(id: int) -> void:
	if role == Role.HOST:
		other_peer = id
		peer_joined.emit()


func _on_peer_disconnected(id: int) -> void:
	if id == other_peer:
		other_peer = 0
		if role == Role.GUEST:
			# The host has gone, and there is nothing left to be a guest of. The
			# engine says so of the server a moment later, and the rest is let go
			# of then. Whoever is told now has to find this link free already. A
			# host goes on hosting.
			role = Role.NONE
		peer_left.emit()


func _on_connected_to_server() -> void:
	# The host is always peer 1.
	other_peer = MultiplayerPeer.TARGET_PEER_SERVER
	joined.emit()


func _on_connection_failed() -> void:
	_fail(Failure.UNREACHABLE)


# Gives up joining, and says why.
func _fail(why: Failure) -> void:
	close()
	failure = why
	join_failed.emit()


func _on_server_disconnected() -> void:
	# The host going may already have been told, as the host's peer
	# leaving. It is told once.
	var was_joined := is_joined()
	close()
	if was_joined:
		peer_left.emit()
