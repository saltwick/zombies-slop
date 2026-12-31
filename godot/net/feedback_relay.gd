extends RefCounted
## Inside Room. One destination, chosen by the owner's verified connection. Never broadcast a picture.
const CHUNK := 6144
const MAX_BYTES := 390 * 1024
const INTERVAL := 10000
const LIMIT := 30
const MAX_WORDS := 1500

var owner: int = 0
var _streams: Dictionary = {}
var _requests: Dictionary = {}
var _total: int = 0

static func valid_id(id: Variant) -> bool:
	return id is String and id.length() == 32 and id.is_valid_hex_number(false) and not id.begins_with("-") and not id.begins_with("+")

static func valid_piece(m: Dictionary) -> bool:
	if not valid_id(m.get("id")) or not m.get("data") is PackedByteArray or not m.get("at") is int or not m.get("size") is int:
		return false
	var at: int = m["at"]
	var size: int = m["size"]
	if size <= 0 or size > MAX_BYTES or at < 0 or at >= size or at % CHUNK != 0 or m["data"].size() != mini(CHUNK, size - at):
		return false
	if at == 0:
		for key: String in ["words", "time", "map", "room_name", "where"]:
			if not m.get(key) is String or m[key].length() > (MAX_WORDS if key == "words" else 80):
				return false
	return true

static func metadata(n: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: String in ["words", "time", "map", "room_name", "where"]:
		out[key] = str(n.get(key, "")).left(MAX_WORDS if key == "words" else 80)
	return out

func forget(room: Room, pid: int) -> void:
	_requests.erase(pid)
	if pid == owner:
		owner = 0
		_announce(room)

func _announce(room: Room) -> void:
	for pid: int in room.peer_of:
		offer(room, pid)

func offer(room: Room, pid: int) -> void:
	if pid != owner:
		_send(room, pid, {"a": "offer", "pid": owner})

func _send(room: Room, to: int, m: Dictionary) -> void:
	if room.peer_of.has(to):
		m["t"] = "feedback"
		room.packets.append([PackedInt32Array([room.peer_of[to]]), Protocol.encode(m, false), false, m.get("a") == "piece"])

func handle(room: Room, p: SimPlayer, m: Dictionary) -> void:
	var now: int = Time.get_ticks_msec()
	match m.get("a"):
		"listen":
			if p.verified and m.get("on") == true and owner == 0:
				owner = p.id
				_announce(room)
			elif owner == p.id and m.get("on") == false:
				forget(room, p.id)
		"ask":
			if owner != 0 and m.get("nonce") is PackedByteArray and m["nonce"].size() == 32 and now >= _requests.get(p.id, 0):
				_requests[p.id] = now + 1000
				_send(room, owner, {"a": "ask", "pid": p.id, "nonce": m["nonce"]})
		"proof":
			if p.id == owner and m.get("pid") is int and m.get("seat") is int and m.get("proof") is PackedByteArray and m["proof"].size() <= 512:
				_send(room, m["pid"], {"a": "proof", "pid": owner, "seat": m["seat"], "name": p.name, "proof": m["proof"]})
		"piece":
			if owner != 0 and p.id != owner and valid_piece(m):
				_piece(room, p, m, now)
		"ack":
			if p.id == owner and m.get("pid") is int and valid_id(m.get("id")) and m.get("next") is int:
				_send(room, m["pid"], {"a": "ack", "id": m["id"], "next": m["next"]})

func _piece(room: Room, p: SimPlayer, m: Dictionary, now: int) -> void:
	var s: Dictionary = _streams.get(p.id, {})
	if m["at"] == 0:
		if now < s.get("due", 0) or s.get("count", 0) >= LIMIT or _total >= 8 * LIMIT:
			return
		_total += 1
		s = {"id": m["id"], "size": m["size"], "next": 0, "due": now + INTERVAL, "count": s.get("count", 0) + 1, "start": now}
		_streams[p.id] = s
	if s.get("id") != m["id"] or s["next"] != m["at"] or s["size"] != m["size"]:
		return
	# Allow a small burst for jitter. The sender also waits for the receiver every four pieces.
	if m["at"] > 4 * CHUNK + (now - s["start"]) * 200:
		return
	s["next"] += m["data"].size()
	var part := {"a": "piece", "pid": p.id, "name": p.name, "at": m["at"], "id": m["id"], "size": m["size"], "data": m["data"]}
	if m["at"] == 0:
		part.merge(metadata(m))
	_send(room, owner, part)
