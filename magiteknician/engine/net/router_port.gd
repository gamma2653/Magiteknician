class_name RouterPort
extends Node
## Asks the router this machine is behind to send the duel's port on to
## it, while a duel is hosted here, so that a challenger on another network
## can join without the port being forwarded by hand.
##
## The router is asked by UPnP (see UpnpRouter), which many home routers
## answer and some have turned off. Asking takes a second or two, and
## longer when nothing answers, so it is done on a thread of its own and
## the game goes on: what the router said is taken up in poll(), on the
## game's own thread, and `changed` says so.
##
## What was asked is taken back when hosting ends, however it ends: this
## follows the link, and closes the port as soon as the link is no longer
## hosting. It is taken back too when the game closes. A game that crashes
## cannot take it back, and the router then sends the port on until it is
## told otherwise in its settings, or restarted.
##
## One thing is asked of the router at a time, in the order it was asked.
## Hosting that ends while the router is still being asked has the port
## closed again as soon as the router has opened it.

## The state, the port or the address has changed.
signal changed

enum State {
	## The router has not been asked, or what was asked has been taken back.
	CLOSED,
	## The router is being asked to open the port.
	ASKING,
	## The router sends the port on to this machine.
	OPEN,
	## The router could not be found, or would not open the port.
	## `problem` says which.
	REFUSED,
}

## What the router is told the port is for. A router shows it in its list
## of the ports it sends on.
const DESCRIPTION := "Magiteknician duel"
## Said when a router did not open the port and did not say why.
const NOT_OPENED := "Your router did not open the port."
## Said when the router opened the port but did not say its address on
## the internet.
const NO_ADDRESS := "Your router has opened it, but did not say its address on the internet. Searching for \"what is my IP\" on this machine shows the address to give."
## Said when the address the router has is not one the internet can reach,
## with that address.
const BEHIND_ANOTHER := "Your router has opened it, but its own address, %s, cannot be reached from the internet: it is behind another router, or your provider shares one address among many. Forward the port on that one too, or share a VPN."

## What is asked: an object with open(port, description), which answers
## {"opened": true, "address": String} or {"opened": false, "problem":
## String}, and close(port), which answers "" or what went wrong. Both are
## called on another thread. A UpnpRouter unless a test gives another.
var router: Object
## The link whose hosting this follows. The game's own unless a test says
## otherwise.
var link: Node
var state: State = State.CLOSED
## The port that was asked for, while it is not CLOSED.
var port: int = 0
## The router's address on the internet, as it said, once it is OPEN.
var public_address: String = ""
## Why it is REFUSED, or why a port that is OPEN may still not be reached
## from the internet. Empty otherwise.
var problem: String = ""

# What is being asked of the router on `_thread`, as "open" and "port".
var _doing: Dictionary = {}
var _thread: Thread = null
# What is still to be asked, in order.
var _to_do: Array[Dictionary] = []
# The ports the router has opened and has not yet been told to close.
var _open_ports: Array[int] = []


func _ready() -> void:
	if router == null:
		router = UpnpRouter.new()
	if link == null:
		link = Net


func _process(_delta: float) -> void:
	poll()


func _exit_tree() -> void:
	# The game is closing, or this is let go of: nothing is left open.
	close()
	finish()


## Asks the router to send `on_port` on to this machine. What it answers
## comes later, as `changed`.
func open(on_port: int) -> void:
	if port == on_port and (state == State.ASKING or state == State.OPEN):
		return
	close()
	port = on_port
	state = State.ASKING
	# Already on its way, from before hosting ended and began again: its
	# answer is this one's.
	if not _is_asking(true, on_port):
		_to_do.append({"open": true, "port": on_port})
	_next()
	changed.emit()


## Takes back what was asked of the router: the port is closed again, now,
## or as soon as the router has finished opening it.
func close() -> void:
	if state == State.CLOSED:
		return
	state = State.CLOSED
	public_address = ""
	problem = ""
	# What has not been asked yet need not be.
	_to_do = _to_do.filter(func (job: Dictionary) -> bool: return not job["open"])
	for open_port in _open_ports:
		_ask_to_close(open_port)
	changed.emit()


## Closes the port once the link is no longer hosting, and takes up what
## the router has answered. Called every frame.
func poll() -> void:
	if state != State.CLOSED and not _is_hosting():
		close()
	if _thread != null and not _thread.is_alive():
		_take()


## Waits for the router to answer everything that has been asked of it,
## and takes the answers up. The game waits so only as it closes. Tests
## wait so to know what was asked.
func finish() -> void:
	while _thread != null:
		_take()


## Where a challenger on another network joins, as they would write it, or
## "" while there is no such address.
func address_to_give() -> String:
	if state != State.OPEN or not problem.is_empty():
		return ""
	return HostAddress.written(public_address, port)


## What is wrong with `address` as the address a router has on the
## internet, or "" if nothing is.
static func problem_with(address: String) -> String:
	# A router that has no address on the internet, as when it is not
	# connected to it, may say 0.0.0.0.
	if not address.is_valid_ip_address() or address.begins_with("0."):
		return NO_ADDRESS
	if is_shared(address):
		return BEHIND_ANOTHER % [address]
	return ""


## True if `address` is not one the internet can reach: one of a private
## network, of a provider that shares one address among many customers, or
## of the machine itself.
static func is_shared(address: String) -> bool:
	if not address.is_valid_ip_address() or ":" in address:
		return false
	var parts := address.split(".")
	var first := int(parts[0])
	var second := int(parts[1])
	return first == 10 \
		or first == 127 \
		or (first == 172 and second >= 16 and second <= 31) \
		or (first == 192 and second == 168) \
		or (first == 100 and second >= 64 and second <= 127) \
		or (first == 169 and second == 254)


func _is_hosting() -> bool:
	return link != null and link.role == NetLink.Role.HOST


# True if the router is being asked, or is still to be asked, to open
# (`opening`) or to close `at_port`.
func _is_asking(opening: bool, at_port: int) -> bool:
	if not _doing.is_empty() and _doing["open"] == opening and _doing["port"] == at_port:
		return true
	return _to_do.any(func (job: Dictionary) -> bool: return job["open"] == opening and job["port"] == at_port)


func _ask_to_close(at_port: int) -> void:
	if _is_asking(false, at_port):
		return
	_to_do.append({"open": false, "port": at_port})
	_next()


# Asks the router the next thing, if it is not being asked something now.
func _next() -> void:
	if _thread != null or _to_do.is_empty():
		return
	_doing = _to_do.pop_front()
	var thread := Thread.new()
	if thread.start(_ask.bind(router, _doing.duplicate())) == OK:
		_thread = thread
		return
	# There is no thread to be had, and the router is asked on this one.
	var job := _doing
	_doing = {}
	_answered(job, _ask(router, job))


# Waits for the thread to finish, and takes up what the router answered.
func _take() -> void:
	var answer: Variant = _thread.wait_to_finish()
	_thread = null
	var job := _doing
	_doing = {}
	_answered(job, answer)


func _answered(job: Dictionary, answer: Variant) -> void:
	if job["open"]:
		_on_opened(job["port"], answer if answer is Dictionary else {})
	else:
		_on_closed(job["port"], answer if answer is String else "")
	_next()


# Asks `on` to do `job`. On a thread of its own: it touches nothing else.
static func _ask(on: Object, job: Dictionary) -> Variant:
	if job["open"]:
		return on.open(job["port"], DESCRIPTION)
	return on.close(job["port"])


func _on_opened(at_port: int, answer: Dictionary) -> void:
	var opened: bool = answer.get("opened") is bool and answer["opened"]
	if opened and at_port not in _open_ports:
		_open_ports.append(at_port)
	if state != State.ASKING or port != at_port:
		# Hosting ended, or moved to another port, while the router was
		# asked. What it opened is not wanted.
		if opened and not (state == State.OPEN and port == at_port):
			_ask_to_close(at_port)
		return
	if opened:
		state = State.OPEN
		var said: Variant = answer.get("address", "")
		public_address = said.strip_edges() if said is String else ""
		problem = problem_with(public_address)
	else:
		state = State.REFUSED
		var why: Variant = answer.get("problem", "")
		problem = why if why is String and not why.is_empty() else NOT_OPENED
	changed.emit()


func _on_closed(at_port: int, went_wrong: String) -> void:
	# Whether or not the router did, there is no more to be done about it
	# from here.
	_open_ports.erase(at_port)
	if not went_wrong.is_empty():
		push_warning("The router could not be told to close port %d: %s" % [at_port, went_wrong])
