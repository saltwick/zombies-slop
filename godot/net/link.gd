class_name Link
extends RefCounted
## The client's end of a connection. Two kinds: LocalLink (the host's own game) and WsLink (guests).

enum { IDLE, CONNECTING, OPEN, CLOSED }

var state: int = IDLE
var close_why: String = ""            # what the server gave as the reason, when it closed on purpose
var local: bool = false

func open(_url: String) -> void: pass
func send(_m: Dictionary) -> void: pass
func poll() -> Array[Dictionary]: return []      # messages since the last call; also moves `state`
func close() -> void: pass
