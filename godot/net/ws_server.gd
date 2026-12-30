class_name WsServer
extends RefCounted
## Accepts WebSocket guests on one port. Knows nothing about rooms: hands up (peer id, message) and takes bytes back.
## Drops who does not finish the handshake, floods, stays silent or cannot keep up.

const MAX_PEERS := 110
const HANDSHAKE_MS := 5000
const SILENT_MS := 15000              # clients ping every 2 s
const RATE := 150.0                   # messages per second, burst twice that
const LINGER_MS := 300
const SKIP_OVER := 256000             # bytes waiting: leave out snapshots
const DROP_OVER := 6000000            # hopeless

signal opened(id: int)
signal received(id: int, m: Dictionary)
signal closed(id: int)

class Peer:
	var id: int
	var ws: WebSocketPeer
	var born: int
	var alive: int
	var open: bool = false
	var tokens: float = 300.0
	var tokens_t: int
	var bad: int = 0
	var close_at: int = 0             # told to go, gets this long to read why
	var why: String = ""

var port: int = 0
var _tcp := TCPServer.new()
var _peers: Dictionary[int, Peer] = {}
var _next: int = 100

## Listens on `want`, or one of the next `tries` ports when that one is taken. 0 = failed.
func listen(want: int, tries: int = 1) -> int:
	for i: int in tries:
		if _tcp.listen(want + i) == OK:
			port = _tcp.get_local_port()
			return port
	return 0

func count() -> int:
	return _peers.size()

func poll() -> void:
	while _tcp.is_connection_available():
		var s: StreamPeerTCP = _tcp.take_connection()
		if _peers.size() >= MAX_PEERS:
			s.disconnect_from_host()
			continue
		var p := Peer.new()
		p.ws = WebSocketPeer.new()
		p.ws.inbound_buffer_size = 1 << 16
		p.ws.outbound_buffer_size = 1 << 23
		p.ws.max_queued_packets = 512
		p.born = Time.get_ticks_msec()
		p.alive = p.born
		p.tokens_t = p.born
		if p.ws.accept_stream(s) != OK:
			continue
		p.id = _next
		_next += 1
		_peers[p.id] = p
	for id: int in _peers.keys():
		if _peers.has(id):
			_poll_peer(_peers[id])

func _poll_peer(p: Peer) -> void:
	var now: int = Time.get_ticks_msec()
	p.ws.poll()
	match p.ws.get_ready_state():
		WebSocketPeer.STATE_CONNECTING:
			if now - p.born > HANDSHAKE_MS:
				_remove(p)
		WebSocketPeer.STATE_OPEN:
			if not p.open:
				p.open = true
				p.ws.set_no_delay(true)
				opened.emit(p.id)
			if p.close_at > 0:
				if now > p.close_at:
					p.ws.close(4000, p.why)
					_remove(p)
				return
			_read(p, now)
			if now - p.alive > SILENT_MS or p.bad > 20:
				p.ws.close(1008, "silent" if p.bad <= 20 else "nonsense")
				_remove(p)
		WebSocketPeer.STATE_CLOSED:
			_remove(p)

func _read(p: Peer, now: int) -> void:
	p.tokens = minf(RATE * 2.0, p.tokens + (now - p.tokens_t) * RATE / 1000.0)
	p.tokens_t = now
	while p.ws.get_available_packet_count() > 0:
		var bytes: PackedByteArray = p.ws.get_packet()
		p.alive = now
		if p.tokens < 1.0:
			continue
		p.tokens -= 1.0
		var m: Dictionary = {} if p.ws.was_string_packet() else Protocol.decode_client(bytes)
		if m.is_empty():
			p.bad += 1
			continue
		received.emit(p.id, m)
		if not _peers.has(p.id) or p.close_at > 0:
			return

## `light` = may be skipped when the line is slow (snapshots: the next one replaces it).
func send(id: int, bytes: PackedByteArray, light: bool = false) -> void:
	var p: Peer = _peers.get(id)
	if p == null or p.ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var waiting: int = p.ws.get_current_outbound_buffered_amount()
	if waiting > DROP_OVER:
		_remove(p)
	elif not light or waiting < SKIP_OVER:
		p.ws.send(bytes, WebSocketPeer.WRITE_MODE_BINARY)

## Ends a connection. The last message sent gets a moment to arrive: a closed socket throws away what was not read yet.
func close(id: int, why: String = "") -> void:
	var p: Peer = _peers.get(id)
	if p and p.close_at == 0:
		p.why = why
		p.close_at = Time.get_ticks_msec() + LINGER_MS

## Waits at most LINGER_MS for the guests to hang up by themselves.
func stop(why: String = "") -> void:
	_tcp.stop()
	var end: int = Time.get_ticks_msec() + LINGER_MS
	while Time.get_ticks_msec() < end and not _peers.is_empty():
		for p: Peer in _peers.values():
			p.ws.poll()
			if p.ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
				_peers.erase(p.id)
		OS.delay_msec(5)
	for p: Peer in _peers.values():
		p.ws.close(4000, why)
		p.ws.poll()
	_peers.clear()

func _remove(p: Peer) -> void:
	if _peers.erase(p.id) and p.open:
		closed.emit(p.id)
