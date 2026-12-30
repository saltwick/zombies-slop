class_name TinyWeb
extends Node
## A web server for tests, on this machine only: path -> {code, body, headers, cut (bytes, then the line goes dead), slow (bytes per frame)}. Anything else is a 404.

var pages: Dictionary = {}
var asked: PackedStringArray = []     # the whole head of every request
var port: int = 0
var _tcp := TCPServer.new()
var _open: Array[Dictionary] = []

func start() -> String:
	for i: int in 20:
		port = randi_range(20000, 60000)
		if _tcp.listen(port, "127.0.0.1") == OK:
			break
	return "http://127.0.0.1:%d" % port

func _process(_dt: float) -> void:
	while _tcp.is_connection_available():
		_open.append({"to": _tcp.take_connection(), "in": "", "out": PackedByteArray(), "at": 0, "slow": 1 << 30})
	for c: Dictionary in _open.duplicate():
		var to: StreamPeerTCP = c["to"]
		to.poll()
		if to.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_open.erase(c)
			continue
		if c["out"].is_empty():
			if to.get_available_bytes() > 0:
				c["in"] += to.get_utf8_string(to.get_available_bytes())
			if (c["in"] as String).contains("\r\n\r\n"):
				_answer(c)
			continue
		var bytes: PackedByteArray = (c["out"] as PackedByteArray).slice(c["at"], c["at"] + c["slow"])
		c["at"] += to.put_partial_data(bytes)[1] if not bytes.is_empty() else 0
		if c["at"] >= c["out"].size() and not c.get("hold", false):
			to.disconnect_from_host()
			_open.erase(c)

func _answer(c: Dictionary) -> void:
	asked.append(c["in"])
	var p: Dictionary = pages.get((c["in"] as String).get_slice(" ", 1), {"code": 404})
	var v: Variant = p.get("body", "")
	var body: PackedByteArray = v if v is PackedByteArray else str(v).to_utf8_buffer()
	var head: String = "HTTP/1.1 %d X\r\nContent-Length: %d\r\nConnection: close\r\n" % [p.get("code", 200), body.size()]
	for h: String in p.get("headers", []):
		head += h + "\r\n"
	c["slow"] = p.get("slow", 1 << 30)
	c["hold"] = p.get("hold", false)
	c["out"] = (head + "\r\n").to_utf8_buffer() + body.slice(0, p.get("cut", body.size()))

func _exit_tree() -> void:
	_tcp.stop()
	for c: Dictionary in _open:
		(c["to"] as StreamPeerTCP).disconnect_from_host()
