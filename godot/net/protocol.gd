class_name Protocol
extends RefCounted
## Bytes <-> messages. A packet is one format byte, then the message: 0 = var_to_bytes, 1 = u32 plain size + zstd of the same.
## Objects are never allowed. Everything from the network goes through decode_client / decode_server, which return {} for anything odd.

const VERSION := 5                    # raise when an old client can no longer play with a new host
const PORT := 8190
const ZIP_OVER := 1024
const MAX_CLIENT := 16384             # a client never has a reason to send more
const MAX_SERVER := 4 << 20           # unpacked size of the largest world state we accept
const MAX_DEPTH := 6

static func encode(m: Dictionary, zip: bool = true) -> PackedByteArray:
	var body: PackedByteArray = var_to_bytes(m)
	var head := PackedByteArray()
	if not zip or body.size() <= ZIP_OVER:
		head.append(0)
		head.append_array(body)
		return head
	head.resize(5)
	head[0] = 1
	head.encode_u32(1, body.size())
	head.append_array(body.compress(FileAccess.COMPRESSION_ZSTD))
	return head

## What a guest sent us. Small, shallow, finite numbers, known kinds of values.
static func decode_client(bytes: PackedByteArray) -> Dictionary:
	var m: Dictionary = _decode(bytes, MAX_CLIENT)
	return m if m.get("t") is String and _clean(m, 0) else {}

static func decode_server(bytes: PackedByteArray) -> Dictionary:
	var m: Dictionary = _decode(bytes, MAX_SERVER)
	return m if m.get("t") is String else {}

static func _decode(bytes: PackedByteArray, limit: int) -> Dictionary:
	if bytes.size() < 9 or bytes.size() > limit + 5:
		return {}
	var body: PackedByteArray
	if bytes[0] == 0:
		body = bytes.slice(1)
	elif bytes[0] == 1:
		var size: int = bytes.decode_u32(1)
		if size < 8 or size > limit:
			return {}
		body = bytes.slice(5).decompress(size, FileAccess.COMPRESSION_ZSTD)
	else:
		return {}
	if body.size() < 8 or body.decode_u32(0) & 0xffff != TYPE_DICTIONARY: # cheap test first: garbage would make the engine print errors
		return {}
	var v: Variant = bytes_to_var(body)
	return v if v is Dictionary else {}

static func _clean(v: Variant, depth: int) -> bool:
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING, TYPE_STRING_NAME:
			return true
		TYPE_FLOAT:
			return is_finite(v)
		TYPE_VECTOR2, TYPE_VECTOR3:
			return v.is_finite()
		TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_BYTE_ARRAY:
			return true
		TYPE_ARRAY:
			if depth >= MAX_DEPTH:
				return false
			for e: Variant in v:
				if not _clean(e, depth + 1):
					return false
			return true
		TYPE_PACKED_VECTOR3_ARRAY:
			for e: Vector3 in v:
				if not e.is_finite():
					return false
			return true
		TYPE_DICTIONARY:
			if depth >= MAX_DEPTH:
				return false
			for k: Variant in v:
				if not (k is String or k is StringName or k is int) or not _clean(v[k], depth + 1):
					return false
			return true
	return false

## Where to connect for what somebody typed: "1.2.3.4", "host:8190", "ws://...", "https://x-y-z.trycloudflare.com", "x-y-z" or "x y z" (tunnel words),
## each with an optional "/ABCD" room code at the end. Returns {url, code} or {} when it makes no sense.
static func parse_address(raw: String) -> Dictionary:
	var s: String = raw.strip_edges().trim_suffix("/")
	var scheme: String = ""
	var cut: int = s.find("://")
	if cut >= 0:
		scheme = {"ws": "ws", "wss": "wss", "http": "ws", "https": "wss"}.get(s.substr(0, cut).to_lower(), "")
		s = s.substr(cut + 3)
		if scheme == "":
			return {}
	var code: String = ""
	var slash: int = s.find("/")
	if slash >= 0:
		code = clean_code(s.substr(slash + 1))
		s = s.substr(0, slash)
	s = s.to_lower().strip_edges()
	if scheme == "" and not s.contains(".") and not s.contains(":"):
		var words := "-".join(s.replace("-", " ").split(" ", false))
		if words.count("-") >= 2:
			s = words + ".trycloudflare.com"
	if s == "" or s.contains(" ") or s.contains("@") or s.contains("?"):
		return {}
	if s.ends_with(".trycloudflare.com"):
		return {"url": "wss://" + s, "code": code}
	if scheme == "wss":
		return {"url": "wss://" + s, "code": code}
	var has_port: bool = s.rfind(":") > s.rfind("]") and (s.count(":") == 1 or s.begins_with("["))
	if has_port and not s.substr(s.rfind(":") + 1).is_valid_int():
		return {}
	return {"url": "ws://" + s + ("" if has_port or scheme == "ws" else ":%d" % PORT), "code": code}

static func clean_code(v: Variant) -> String:
	var out: String = ""
	for c: String in str(v).to_upper().left(24):
		if c >= "A" and c <= "Z":
			out += c
	return out.left(4)
