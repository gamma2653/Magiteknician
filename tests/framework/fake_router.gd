class_name FakeRouter
extends RefCounted
## Stands in for the router in tests: it answers RouterPort as UpnpRouter
## would, at once, and keeps what it was asked. Nothing leaves the machine.
##
## It is called on RouterPort's thread. Read what it kept only once
## RouterPort.finish() has returned.

## What the router says its address on the internet is.
var address: String = "203.0.113.7"
## Set to have it refuse to open a port, with this as why.
var refuses_with: String = ""
## The ports it sends on, as a router would.
var open_ports: Array = []
## What it was asked, in order, as "open 24653" and "close 24653".
var asked: Array = []
## What the last port it opened was said to be for.
var description: String = ""


func open(port: int, for_what: String) -> Dictionary:
	asked.append("open %d" % [port])
	if not refuses_with.is_empty():
		return {"opened": false, "problem": refuses_with}
	if port not in open_ports:
		open_ports.append(port)
	description = for_what
	return {"opened": true, "address": address}


func close(port: int) -> String:
	asked.append("close %d" % [port])
	open_ports.erase(port)
	return ""
