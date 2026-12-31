class_name NetClient
extends RefCounted
## My connection to a game, local or far away: join, keep the seat by token, reconnect with backoff, buffer snapshots, hand out messages.

signal message(m: Dictionary)         # everything except snapshots and pongs
signal joined(id: int)
signal lost                           # connection broke, trying again
signal back                           # and we are in again
signal ended(why: String)             # it is over: version, code, full, busy, kicked, replaced, host_left, unreachable, lost, quit

const OwnerAuth := preload("res://net/owner_auth.gd")
const Relay := preload("res://net/relay_link.gd")
var relay: Relay # host also keeps its local link
var verified: bool = false

const INPUT_EVERY := 0.05
const PING_EVERY := 2.0
const GIVE_UP := 60.0                 # seconds of failed reconnects
const FIRST_TRY := 25.0               # seconds for the very first connection

var link: Link
var my_id: int = -1
var ping: int = 0
var snaps := SnapBuffer.new()
var in_game: bool = false             # welcome received
var reconnecting: bool = false
var bytes_note: String = ""
var their_version: int = 0            # protocol of a host that turned me away for my version

var _url: String = ""
var _join: Dictionary = {}
var _token: String = ""
var _tries: int = 0
var _wait: float = 0.0
var _down_t: float = 0.0
var _sent_join: bool = false
var _done: bool = false
var _ping_t: float = 0.0
var _input_t: float = 0.0
var _polled: float = 0.0
var _queue: Array[Dictionary] = []    # chat typed while the line was dead

## who: {name, color, code?, create?}
func start_local(l: LocalLink, who: Dictionary) -> void:
	link = l
	_start(who)

func start_online(url: String, invite: String, who: Dictionary) -> void:
	relay = Relay.new()
	relay.invite = invite
	link = relay
	link.open(url)
	_start(who)

func start_remote(url: String, who: Dictionary) -> void:
	_url = url
	link = WsLink.new()
	link.open(url)
	_start(who)

func _start(who: Dictionary) -> void:
	_join = {"t": "create" if who.get("create", false) else "join", "v": Protocol.VERSION, "name": who.get("name", ""), "color": who.get("color", 0), "code": who.get("code", ""), "loads": true}

func send(m: Dictionary) -> void:
	if in_game and link.state == Link.OPEN:
		link.send(m)
	elif m.get("t") == "chat" and _queue.size() < 5:
		_queue.append(m)

func set_who(name: String, color: int) -> void:
	_join["name"] = name
	_join["color"] = color
	send({"t": "join", "name": name, "color": color})

func now() -> float:
	return Time.get_ticks_usec() / 1000000.0

## Once per frame. `dt` only tells the snapshot buffer how long the frame was, timeouts go by the real clock.
func poll(dt: float) -> void:
	if _done or link == null:
		return
	var real: float = clampf(now() - _polled, 0.0, 1.0) if _polled > 0.0 else 0.0
	_polled = now()
	snaps.note_frame(dt)
	for m: Dictionary in link.poll():
		# Check the order at the transport boundary, before dispatch into game state.
		if (m.t == "welcome" and (in_game or not _sent_join)) or (not in_game and m.t not in ["welcome", "bye", "pong", "kicked"]):
			_end("invalid")
			return
		_handle(m)
		if _done:
			return
	if link == relay:
		if link.state == Link.CLOSED:
			_end(link.close_why if link.close_why != "" else "lost")
			return
		var stalled: bool = relay.waiting or link.state == Link.CONNECTING
		if in_game and stalled != reconnecting:
			reconnecting = stalled
			if stalled:
				lost.emit()
			else:
				snaps.clear()
				back.emit()
		if stalled:
			return
	match link.state:
		Link.OPEN:
			_run_open(real)
		Link.CONNECTING:
			_down_t += real
		Link.CLOSED:
			_run_closed(real)

func _run_open(dt: float) -> void:
	if not _sent_join:
		_sent_join = true
		var m: Dictionary = _join.duplicate()
		if _token != "":
			m["t"] = "join"
			m["token"] = _token
		link.send(m)
	_down_t = 0.0 if in_game else _down_t + dt
	if not in_game and _down_t > FIRST_TRY and not reconnecting:
		_end("unreachable")
		return
	_ping_t -= dt
	if _ping_t <= 0.0:
		_ping_t = PING_EVERY
		link.send({"t": "ping", "c": now(), "ms": ping})

func _run_closed(dt: float) -> void:
	if link.local:
		_end("lost")
		return
	if link.close_why != "": # the server ended it on purpose, no use knocking again
		_end(link.close_why)
		return
	if in_game:
		in_game = false
		verified = false
		reconnecting = true
		_down_t = 0.0
		_tries = 0
		_wait = 0.3
		lost.emit()
	_down_t += dt
	if _down_t > (GIVE_UP if reconnecting else FIRST_TRY):
		_end("lost" if reconnecting else "unreachable")
		return
	_wait -= dt
	if _wait <= 0.0:
		_tries += 1
		_wait = minf(4.0, 0.4 * pow(2.0, _tries))
		_sent_join = false
		link = WsLink.new()
		link.open(_url)

func _handle(m: Dictionary) -> void:
	match m["t"]:
		"s":
			if m.get("ts") is float and m.get("z") is PackedByteArray and m.get("p") is Array:
				snaps.push(m, now())
		"pong":
			if m.get("c") is float:
				ping = clampi(roundi((now() - m["c"]) * 1000.0), 0, 9999)
		"welcome":
			my_id = int(m.get("id", -1))
			_token = str(m.get("token", ""))
			in_game = true
			verified = link.local and m.get("local_dev") == true
			var context := "local" if link.local else (OwnerAuth.binding(relay.context(), relay.seat) if relay else "")
			if Args.identity != null and context != "" and m.get("nonce") is PackedByteArray and m["nonce"].size() == 32:
				var proof := OwnerAuth.sign(Args.identity, m["nonce"], my_id, context)
				link.send({"t": "owner", "proof": proof})
			_down_t = 0.0
			snaps.clear()
			var again: bool = reconnecting
			reconnecting = false
			for c: Dictionary in _queue:
				link.send(c)
			_queue.clear()
			message.emit(m)
			joined.emit(my_id)
			if again:
				back.emit()
		"owner":
			verified = (link.local or relay != null) and Args.identity != null and m.get("ok") == true
		"g":
			if m.get("code") is String and m["code"] != "": # a reconnect must find this room, not make a new one
				_join["code"] = m["code"]
			message.emit(m)
		"bye":
			their_version = int(m["v"]) if m.get("v") is int else 0
			_end(str(m.get("why", "quit")))
		"kicked":
			_end("kicked")
		_:
			message.emit(m)

## 20 Hz position. Returns true when it is time to send one.
func input_due(dt: float) -> bool:
	_input_t -= dt
	if _input_t > 0.0 or not in_game:
		return false
	_input_t = maxf(0.0, _input_t + INPUT_EVERY)
	return true

func quit() -> void:
	if _done:
		return
	_done = true
	if link:
		if in_game:
			link.send({"t": "quit"})
		link.close()

func _end(why: String) -> void:
	_done = true
	in_game = false
	reconnecting = false
	if link:
		link.close()
	ended.emit(why)
