class_name WsLink
extends Link
## A guest's connection: WebSocket to an address or through a tunnel (wss).

const TIMEOUT := 12.0
var _ws: WebSocketPeer
var _t0: int

func open(url: String) -> void:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 21
	_ws.outbound_buffer_size = 1 << 18
	_ws.max_queued_packets = 4096
	_t0 = Time.get_ticks_msec()
	state = CONNECTING
	if _ws.connect_to_url(url) != OK:
		state = CLOSED

func send(m: Dictionary) -> void:
	if state == OPEN:
		_ws.send(Protocol.encode(m), WebSocketPeer.WRITE_MODE_BINARY)

func poll() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _ws == null or state == CLOSED:
		return out
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_CONNECTING:
			if Time.get_ticks_msec() - _t0 > TIMEOUT * 1000.0:
				_ws.close()
				state = CLOSED
		WebSocketPeer.STATE_OPEN:
			if state != OPEN:
				state = OPEN
				_ws.set_no_delay(true)
			_read(out)
		WebSocketPeer.STATE_CLOSING:
			_read(out)
		WebSocketPeer.STATE_CLOSED:
			_read(out)
			close_why = _ws.get_close_reason() if _ws.get_close_code() == 4000 else ""
			state = CLOSED
	return out

func _read(out: Array[Dictionary]) -> void:
	while _ws.get_available_packet_count() > 0:
		var bytes: PackedByteArray = _ws.get_packet()
		if _ws.was_string_packet():
			continue
		var m: Dictionary = Protocol.decode_server(bytes)
		if not m.is_empty():
			out.append(m)

func close() -> void:
	if _ws and state != CLOSED:
		_ws.close(1000, "bye")
		_ws.poll()
	state = CLOSED
