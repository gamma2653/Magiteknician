class_name UpnpRouter
extends RefCounted
## The router this machine is behind, asked by UPnP to send a port on to
## this machine, and to stop. RouterPort asks it on a thread of its own:
## each call here waits for the router.
##
## The port is the duel's, and ENet is UDP, so only UDP is opened. It is
## opened for the same port inside as outside, with no time limit, since
## some routers take no other. RouterPort closes it again.

## How long the router is looked for, in milliseconds.
const LOOK_FOR_MS := 2000
const PROTOCOL := "UDP"

## Said when no router answered.
const NO_ROUTER := "No router answered when asked to open the port. It may have UPnP turned off, or this machine may not be behind a router that has it."
## Said when the router already sends the port to something else.
const TAKEN := "Your router already sends that port to another machine. Choose another port beside Host a duel, or free that one in the router's settings."
## Said when the router would not, with its answer as a number.
const REFUSED := "Your router would not open the port (UPnP answer %d). It may let UPnP only be read, or not be used at all."

# The router as it was last found, kept to close the port on.
var _upnp: UPNP = null


## Asks the router to send `port` on to this machine, calling it
## `description`. Answers {"opened": true, "address": the router's address
## on the internet, or ""} or {"opened": false, "problem": why not}.
func open(port: int, description: String) -> Dictionary:
	var upnp := UPNP.new()
	var found := upnp.discover(LOOK_FOR_MS)
	if found != UPNP.UPNP_RESULT_SUCCESS:
		return {"opened": false, "problem": why(found)}
	var gateway := upnp.get_gateway()
	if gateway == null or not gateway.is_valid_gateway():
		return {"opened": false, "problem": why(UPNP.UPNP_RESULT_NO_GATEWAY)}
	var added := upnp.add_port_mapping(port, port, description, PROTOCOL, 0)
	if added != UPNP.UPNP_RESULT_SUCCESS:
		return {"opened": false, "problem": why(added)}
	_upnp = upnp
	return {"opened": true, "address": upnp.query_external_address()}


## Asks the router to stop sending `port` on. Answers "" if it has, or had
## nothing to stop, and what went wrong if not.
func close(port: int) -> String:
	if _upnp == null:
		return "the router has not been found"
	var deleted := _upnp.delete_port_mapping(port, PROTOCOL)
	if deleted == UPNP.UPNP_RESULT_SUCCESS \
			or deleted == UPNP.UPNP_RESULT_PORT_MAPPING_NOT_FOUND \
			or deleted == UPNP.UPNP_RESULT_NO_SUCH_ENTRY_IN_ARRAY:
		return ""
	return "UPnP answer %d" % [deleted]


## What the player is told when the router answers `result`.
static func why(result: int) -> String:
	match result:
		UPNP.UPNP_RESULT_NO_GATEWAY, UPNP.UPNP_RESULT_NO_DEVICES, UPNP.UPNP_RESULT_INVALID_GATEWAY, UPNP.UPNP_RESULT_SOCKET_ERROR:
			return NO_ROUTER
		UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MAPPING, UPNP.UPNP_RESULT_CONFLICT_WITH_OTHER_MECHANISM:
			return TAKEN
	return REFUSED % [result]
