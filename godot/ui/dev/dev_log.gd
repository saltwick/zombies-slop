extends RefCounted
## Counts what the server sends (and, on the host, what this client sends): per message kind count, bytes, rate.

const KEEP := 120
const WINDOW_S := 5.0

var kinds: Dictionary = {}    # key -> {n, bytes, last_size, recent: Array of [time, size]}
var lines: Array = []         # [time, dir, key, size, text]
var paused: bool = false
var time: float = 0.0
var sees_out: bool = false
var _ctx: Ctx
var _link: Object
var _sink: Callable

func attach(c: Ctx) -> void:
	detach()
	_ctx = c
	if c.net == null:
		return
	c.net.message.connect(_on_in)
	c.on("snapshot", _on_snapshot)
	var link: Object = c.net.link
	if link is LocalLink: # the host: outgoing messages go through one Callable, which can be wrapped
		_link = link
		_sink = link.sink
		var inner: Callable = _sink
		link.sink = func(m: Dictionary) -> void:
			note("out", str(m.get("t", "?")), m)
			inner.call(m)
		sees_out = true

func detach() -> void:
	if _ctx != null and _ctx.net != null and _ctx.net.message.is_connected(_on_in):
		_ctx.net.message.disconnect(_on_in)
	if _link != null and is_instance_valid(_link) and _sink.is_valid():
		(_link as LocalLink).sink = _sink
	_ctx = null
	_link = null
	sees_out = false

func _on_in(m: Dictionary) -> void:
	var key: String = str(m.get("t", "?"))
	if key == "e":
		key = "e " + str(m.get("k", "?"))
	note("in", key, m)

func _on_snapshot(m: Dictionary) -> void:
	note("in", "s (snapshot)", m)

func note(dir: String, key: String, m: Dictionary) -> void:
	if paused:
		return
	var size: int = var_to_bytes(m).size()
	var id: String = "%s %s" % [dir, key]
	var row: Dictionary = kinds.get_or_add(id, {"n": 0, "bytes": 0, "last_size": 0, "recent": []})
	row["n"] += 1
	row["bytes"] += size
	row["last_size"] = size
	row["recent"].append([time, size])
	if key not in ["s (snapshot)", "i", "ping", "chat", "e chat", "feedback", "owner", "welcome"]:
		lines.append([time, dir, key, size, str(m).left(150)])
		if lines.size() > KEEP:
			lines.pop_front()

func tick(dt: float) -> void:
	time += dt
	for row: Dictionary in kinds.values():
		var recent: Array = row["recent"]
		while not recent.is_empty() and time - float(recent[0][0]) > WINDOW_S:
			recent.pop_front()

## [{key, n, per_s, bytes_s, last}] busiest first.
func table() -> Array:
	var out: Array = []
	for key: String in kinds:
		var row: Dictionary = kinds[key]
		var sum: int = 0
		for r: Array in row["recent"]:
			sum += r[1]
		out.append({"key": key, "n": row["n"], "per_s": row["recent"].size() / WINDOW_S, "bytes_s": sum / WINDOW_S, "last": row["last_size"]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["bytes_s"] > b["bytes_s"])
	return out
