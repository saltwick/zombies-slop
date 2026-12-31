extends Link
## Outbound only. The same socket carries room controls (text) and opaque game batches (binary).
## A host lives alongside LocalLink. Guests use this as their NetClient link.

signal members_changed
signal received(peer: int, m: Dictionary)

const ALPHABET := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
const PEER_BASE := 1000000
const HOST_GRACE := 20000
const GUEST_GRACE := 60000

var hosting := false
var invite := ""
var locked := false
var waiting := false
var seats: Array[int] = []
var room := ""
var seat := -1
var frames := 0
var _resume := ""
var _url := ""
var _ws: WebSocketPeer
var _hello := false
var _deadline := 0
var _retry := 0
var _last := 0
var _ping := 0
var _next := 0
var _batch := PackedByteArray()
var _count := 0
var _remaining := 0
var _low: Array[PackedByteArray] = []
var _low_due := 0
var _pending_drop: Dictionary = {}

const Address := preload("res://net/online_address.gd")

static func endpoint() -> String:
	return Address.endpoint()

func origin() -> String:
	return _url

func context() -> String:
	return _url.sha256_text() + "/" + room if room != "" else ""

static func invitation(raw: String) -> Dictionary:
	var s := raw.strip_edges()
	if s.length() > 400:
		return {}
	if s.to_upper().contains(Address.MARK):
		s = Address.open_line(s)
	var i := s.rfind("/")
	var code := clean(s.substr(i + 1))
	if code == "":
		return {}
	var url := Address.parse(s.left(i)) if i >= 0 else endpoint()
	if i >= 0 and (url == "" or Args.has("relay")):
		return {}
	return {"code":code, "url":url}

static func clean(raw: String) -> String:
	var s := raw.strip_edges().to_upper().replace(" ", "").replace("-", "")
	if s.length() != 8:
		return ""
	for c: String in s:
		if not ALPHABET.contains(c):
			return ""
	return s

static func display(code: String) -> String:
	return code.left(4) + "-" + code.right(4) if code.length() == 8 else ""

static func _device() -> String:
	# Random local ban handle. No system or hardware identifier.
	var path := "user://online-id"
	if FileAccess.file_exists(path):
		var saved := FileAccess.get_file_as_string(path)
		if saved.length() == 32 and saved.is_valid_hex_number(false):
			return saved
	var value := Crypto.new().generate_random_bytes(16).hex_encode()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(value)
	return value

func open(url: String) -> void:
	_url = url
	state = CONNECTING
	_deadline = Time.get_ticks_msec() + 10000
	_dial()

func _dial() -> void:
	_hello = false
	_last = Time.get_ticks_msec()
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 2 << 20
	_ws.outbound_buffer_size = 1 << 20
	_ws.max_queued_packets = 512
	if _ws.connect_to_url(_url) != OK:
		_finish("unavailable")

func control(m: Dictionary) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(m))

func drop(peer: int, why: String) -> void:
	var id := peer - PEER_BASE
	_pending_drop[id] = why
	control({"op":"drop", "id":id, "why":why})

func _announce() -> void:
	_hello = true
	_ws.set_no_delay(true)
	if _resume != "":
		control({"op":"resume", "v":Protocol.VERSION, "room":room, "id":seat, "token":_resume})
	elif hosting:
		control({"op":"create", "v":Protocol.VERSION})
	else:
		control({"op":"join", "v":Protocol.VERSION, "code":invite, "device":_device()})

static func _uuid(s: String) -> bool:
	return RegEx.create_from_string("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$").search(s) != null

static func _seat(value: Variant) -> bool:
	return value is float and value >= 0 and value < 10000000 and value == int(value)

func _notice(bytes: PackedByteArray) -> void:
	var json := JSON.new()
	if bytes.size() > 2048 or json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Dictionary:
		_finish("invalid")
		return
	var m: Dictionary = json.data
	match m.get("op"):
		"ready":
			if state != CONNECTING or not m.get("room") is String or not m.get("token") is String or not m.get("id") is float:
				_finish("invalid")
				return
			if not _uuid(m.room) or not _uuid(m.token) or not _seat(m.id) or (m.id == 0) != hosting:
				_finish("invalid")
				return
			if room != "" and (room != m.room or seat != int(m.id)):
				_finish("lost")
				return
			room = m.room
			seat = int(m.id)
			_resume = m.token
			state = OPEN
			_deadline = 0
			for id: int in _pending_drop:
				control({"op":"drop", "id":id, "why":_pending_drop[id]})
		"members":
			if state != OPEN or not m.get("ids") is Array or m.ids.size() > 8 or not m.get("waiting") is bool or not m.get("locked") is bool:
				_finish("invalid")
				return
			if hosting and (not m.get("code") is String or clean(m.code) == "" or m.code != clean(m.code)):
				_finish("invalid")
				return
			seats.clear()
			for id: Variant in m.ids:
				if not _seat(id) or seats.has(int(id)):
					_finish("invalid")
					return
				seats.append(int(id))
			if not seats.has(0) or not seats.has(seat):
				_finish("invalid")
				return
			for id: int in _pending_drop.keys():
				if not seats.has(id):
					_pending_drop.erase(id)
			waiting = m.waiting
			locked = m.locked
			if hosting:
				invite = m.code
			members_changed.emit()
		"pong":
			pass
		_:
			_finish("invalid")

func send(m: Dictionary) -> void:
	if state != OPEN or waiting:
		return
	var b := Protocol.encode(m)
	var row := PackedByteArray()
	row.resize(4)
	row.encode_u32(0, b.size())
	row.append_array(b)
	_queue(row, m.get("t") == "feedback" and m.get("a") == "piece")

func distribute(peers: PackedInt32Array, b: PackedByteArray, light: bool, low: bool) -> void:
	if state != OPEN or (light and _ws.get_current_outbound_buffered_amount() > 256000):
		return
	var row := PackedByteArray([0])
	for peer: int in peers:
		var id := peer - PEER_BASE
		if id > 0 and seats.has(id) and not _pending_drop.has(id):
			row[0] += 1
			row.resize(row.size() + 4)
			row.encode_u32(row.size() - 4, id)
	if row[0] == 0:
		return
	row.resize(row.size() + 4)
	row.encode_u32(row.size() - 4, b.size())
	row.append_array(b)
	_queue(row, low)

func _queue(row: PackedByteArray, low: bool) -> void:
	if low:
		if _low.size() < 32:
			_low.append(row)
		return
	if _batch.size() + row.size() > (524288 if hosting else 32768) or _count >= (128 if hosting else 16):
		_finish("rate")
		return
	_batch.append_array(row)
	_count += 1

func flush() -> void:
	if state != OPEN or waiting or not _ws or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var now := Time.get_ticks_usec()
	if now < _next:
		return
	if not _low.is_empty() and now >= _low_due and _ws.get_current_outbound_buffered_amount() < 32768 and _batch.size() < 20000 and _count < 15:
		_queue(_low.pop_front(), false)
		_low_due = now + (55000 if hosting else 275000)
	if _batch.is_empty():
		return
	if _ws.send(_batch) != OK:
		_finish("rate")
		return
	frames += 1
	_batch = PackedByteArray()
	_count = 0
	# 4 x 30 Hz, then 20 Hz for the host plus 105 Hz shared between guests.
	var hz := 30.0 if seats.size() <= 4 else (20.0 if hosting else 105.0 / (seats.size() - 1))
	var step := ceili(1000000.0 / hz)
	_next = maxi(now + step / 2, _next + step)

func _read(b: PackedByteArray, out: Array[Dictionary]) -> bool:
	var p := 0
	var peer := 0
	if hosting:
		if b.size() < 8:
			return false
		peer = PEER_BASE + b.decode_u32(0)
		p = 4
	while p < b.size():
		if p + 4 > b.size():
			return false
		var n := b.decode_u32(p)
		p += 4
		if n < 9 or p + n > b.size():
			return false
		var packet := b.slice(p, p + n)
		p += n
		if hosting:
			var m := Protocol.decode_client(packet)
			if m.is_empty() or (m.t as String).begins_with("@"):
				drop(peer, "invalid")
				return true
			m.erase("token") # only the relay may resume an online seat
			received.emit(peer, m)
		else:
			_remaining -= Protocol.plain_size(packet)
			var m := Protocol.decode_server(packet) if _remaining >= 0 else {}
			if not Protocol.server_shape(m) or out.size() >= 1024:
				return false
			out.append(m)
	return true

func poll() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state == CLOSED:
		return out
	var now := Time.get_ticks_msec()
	if _deadline > 0 and now > _deadline:
		_finish("lost" if room != "" else "unavailable")
		return out
	if _ws == null:
		if now >= _retry:
			_dial()
		return out
	_ws.poll()
	var status := _ws.get_ready_state()
	if status == WebSocketPeer.STATE_OPEN and not _hello:
		_announce()
	_remaining = Protocol.MAX_POLL
	while _ws.get_available_packet_count() and state != CLOSED:
		var b := _ws.get_packet()
		_last = now
		if _ws.was_string_packet():
			_notice(b)
		elif not _read(b, out):
			if hosting and b.size() >= 4:
				drop(PEER_BASE + b.decode_u32(0), "invalid")
			else:
				_finish("invalid")
	if state == CLOSED:
		return []
	if status == WebSocketPeer.STATE_CLOSED or now - _last > 9000:
		if _ws.get_close_code() == 4000:
			var why := _ws.get_close_reason()
			_finish(why if why in ["version","code","full","locked","occupied","busy","quota","rate","expired","kicked","replaced","host_left","lost","invalid"] else "unavailable")
		else:
			if _deadline == 0:
				_deadline = now + (HOST_GRACE if hosting else GUEST_GRACE)
			_ws = null
			state = CONNECTING
			_retry = now + 650
			_batch.clear()
			_low.clear()
			_count = 0
			members_changed.emit()
	elif state == OPEN:
		if now >= _ping:
			control({"op":"ping"})
			_ping = now + 4000
		if not hosting:
			flush()
	return out

func _finish(reason: String) -> void:
	close_why = reason
	close()

func close() -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		control({"op":"leave"})
		_ws.poll()
		_ws.close(1000)
		_ws.poll()
	state = CLOSED
