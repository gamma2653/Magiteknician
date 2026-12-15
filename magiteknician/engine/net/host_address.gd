class_name HostAddress
extends RefCounted
## Where a host is, as a player writes it to join them.
##
## A host is written as the number of its machine, of the short kind
## (192.168.1.20) or the long kind (2001:db8::1), or as the machine's name
## (duel.example.net). The port can be written after it, after a colon,
## and is the usual one if it is not. The long kind has colons of its own,
## so a port is written after it only with the number in brackets:
## [2001:db8::1]:24653.
##
## Nothing here asks the network anything. A name is looked up by NetLink
## when it is joined.

const NOTHING_WRITTEN := "Say where the host is."
const NOT_AN_ADDRESS := "\"%s\" is not an address. Write the host's as 192.168.1.20, as a name such as duel.example.net, or in brackets as [2001:db8::1]."
const NOT_A_PORT := "\"%s\" is not a port. A port is a number from 1 to 65535."
const NO_PORT := "Write the port after the colon, or leave the colon out to join at port %d."
const UNCLOSED := "An address in brackets needs its closing bracket, as [2001:db8::1]:24653."
const AFTER_BRACKETS := "Only a port can follow the brackets, after a colon, as [2001:db8::1]:24653."

## The longest the name of a machine can be.
const LONGEST_NAME := 253
## The longest a part of a name between two dots can be.
const LONGEST_LABEL := 63
## The most of what was written that is repeated back in a problem.
const LONGEST_SHOWN := 40

const _LABEL := "^[A-Za-z0-9_]([A-Za-z0-9_-]*[A-Za-z0-9_])?$"
# One of the eight parts of a number of the long kind.
const _GROUP := "^[0-9A-Fa-f]{1,4}$"
const _DIGITS_AND_DOTS := "^[0-9.]+$"
const _PORT := "^[0-9]{1,5}$"


## Where `written` says to join, as "address" and "port", or what is wrong
## with it, as "problem". An address with no port written after it is
## joined at `usual_port`.
static func read(written: String, usual_port: int) -> Dictionary:
	var where := written.strip_edges()
	if where.is_empty():
		return _problem(NOTHING_WRITTEN)
	if where.begins_with("["):
		var closing := where.find("]")
		if closing < 0:
			return _problem(UNCLOSED)
		var inside := where.substr(1, closing - 1)
		if not is_number(inside):
			return _problem(NOT_AN_ADDRESS % [_shown(inside)])
		var after := where.substr(closing + 1)
		if after.is_empty():
			return _found(inside, usual_port)
		if not after.begins_with(":"):
			return _problem(AFTER_BRACKETS)
		return _with_port(inside, after.substr(1), usual_port)
	var colons := where.count(":")
	if colons > 1:
		# The long kind, with no port. Its colons are its own.
		if is_number(where):
			return _found(where, usual_port)
		return _problem(NOT_AN_ADDRESS % [_shown(where)])
	if colons == 1:
		var colon := where.find(":")
		var host := where.left(colon)
		if host.is_empty():
			return _problem(NOTHING_WRITTEN)
		if not is_address(host):
			return _problem(NOT_AN_ADDRESS % [_shown(host)])
		return _with_port(host, where.substr(colon + 1), usual_port)
	if not is_address(where):
		return _problem(NOT_AN_ADDRESS % [_shown(where)])
	return _found(where, usual_port)


## Whether `host` is the number of a machine, of either kind, or could be
## the name of one.
static func is_address(host: String) -> bool:
	if is_number(host):
		return true
	# Numbers and dots and nothing else is meant as a number, and is not one.
	if _matches(_DIGITS_AND_DOTS, host):
		return false
	return is_name(host)


## Whether `host` is the number of a machine, of either kind.
static func is_number(host: String) -> bool:
	if ":" in host:
		return is_long_number(host)
	return is_short_number(host)


## Whether `host` is a number of the short kind. The engine would let a
## part of it have a sign, as in 192.168.1.+20.
static func is_short_number(host: String) -> bool:
	return _matches(_DIGITS_AND_DOTS, host) and host.is_valid_ip_address()


## Whether `host` is a number of the long kind: eight groups between
## colons, or fewer with one "::" standing for those left out. The engine
## looks at each group and not at how many there are, so it would have
## 1:2:3 be one.
static func is_long_number(host: String) -> bool:
	var groups := host
	# The last two groups can be written as a number of the short kind.
	var last := host.substr(host.rfind(":") + 1)
	if "." in last:
		if not is_short_number(last):
			return false
		groups = host.trim_suffix(last) + "0:0"
	var halves := groups.split("::")
	if halves.size() > 2:
		return false
	var count := 0
	for half in halves:
		if half.is_empty():
			continue
		for group in half.split(":"):
			if not _matches(_GROUP, group):
				return false
			count += 1
	if halves.size() == 2:
		return count < 8
	return count == 8


## Whether `host` could be the name of a machine: parts of letters, digits,
## hyphens and underscores between dots, none beginning or ending with a
## hyphen. A name can end with a dot.
static func is_name(host: String) -> bool:
	var name := host.trim_suffix(".")
	if name.is_empty() or name.length() > LONGEST_NAME:
		return false
	for label in name.split("."):
		if label.length() > LONGEST_LABEL or not _matches(_LABEL, label):
			return false
	return true


## How `address` and `port` are written, as read() reads them.
static func written(address: String, port: int) -> String:
	if ":" in address:
		return "[%s]:%d" % [address, port]
	return "%s:%d" % [address, port]


static func _with_port(address: String, port_text: String, usual_port: int) -> Dictionary:
	if port_text.is_empty():
		return _problem(NO_PORT % [usual_port])
	if not _matches(_PORT, port_text):
		return _problem(NOT_A_PORT % [_shown(port_text)])
	var port := port_text.to_int()
	# Any port at all can be joined: a router can send any port on to the
	# one the host is on.
	if port < 1 or port > 65535:
		return _problem(NOT_A_PORT % [_shown(port_text)])
	return _found(address, port)


static func _found(address: String, port: int) -> Dictionary:
	return {"address": address, "port": port}


static func _problem(text: String) -> Dictionary:
	return {"problem": text}


static func _matches(pattern: String, text: String) -> bool:
	return RegEx.create_from_string(pattern).search(text) != null


# What was written, short enough to say back.
static func _shown(text: String) -> String:
	if text.length() <= LONGEST_SHOWN:
		return text
	return text.left(LONGEST_SHOWN - 3) + "..."
