class_name GameServer
extends Node
## Connections on one side, rooms on the other. Two uses:
## - a player hosts: one room, the host sits on a LocalLink, guests come in through an outbound relay or explicit LAN port
## - `--server`: no local player, up to 12 rooms, guests create one or join by its 4 letter code

const Relay := preload("res://net/relay_link.gd")
signal invite_changed
var relay: Relay
var _online: Array[int] = []
var _inviting := false
const LOCAL := 1
const MAX_ROOMS := 12
const EMPTY_ROOM_MS := 120000
const LETTERS := "BCDFGHJKLMNPQRSTVWXZ"   # no vowels: no accidental words

var public_rooms: bool = false
var port: int = 0                     # 0 = nobody can join from outside
var rooms: Dictionary[String, SimHost] = {}

var _ws: WsServer
var _local: LocalLink
var _room_of: Dictionary[int, SimHost] = {}
var _made_at: Dictionary[int, int] = {}
var _defaults: Dictionary = {}
var _clean_t: float = 0.0

## A room for me and my friends. Returns my link.
func host_private(opts: Dictionary) -> LocalLink:
	_open_room(opts)
	_local = LocalLink.new()
	_room_of[LOCAL] = rooms.values()[0]
	_local.sink = _from_local
	return _local

func _from_local(m: Dictionary) -> void: # no waiting for my own _process: a hit reaches the sim within 2 ms
	if _room_of.has(LOCAL):
		_room_of[LOCAL].push(LOCAL, m)

func _init() -> void:
	process_priority = -110 # collect the sim's answers before App hands them out in the same frame

func serve_public(opts: Dictionary) -> void:
	public_rooms = true
	_defaults = opts

## Opens the port for guests. Tries a few ports when `strict` is off. False when none is free.
func listen(want: int, strict: bool = false) -> bool:
	if _ws:
		return true
	_ws = WsServer.new()
	port = _ws.listen(want, 1 if strict else 12)
	if port == 0:
		_ws = null
		return false
	_ws.received.connect(_on_message)
	_ws.closed.connect(_on_closed)
	return true

func invite(url: String) -> void:
	if port or public_rooms or (relay and relay.state != Link.CLOSED):
		return
	_inviting = true
	relay = Relay.new()
	relay.hosting = true
	relay.received.connect(_on_message)
	relay.members_changed.connect(_members)
	relay.open(url)

func _members() -> void:
	var present: Array[int] = []
	if relay.state != Link.CLOSED:
		for id: int in relay.seats:
			if id:
				present.append(Relay.PEER_BASE + id)
	for peer: int in _online:
		if not present.has(peer):
			_on_closed(peer)
	_online = present
	invite_changed.emit()

func stats() -> Dictionary:
	return {} if rooms.is_empty() else rooms.values()[0].stats()

func guests() -> int:
	return _ws.count() if _ws else _online.size()

func _process(dt: float) -> void:
	if _ws:
		_ws.poll()
	if relay and relay.state != Link.CLOSED:
		relay.poll()
	for h: SimHost in rooms.values():
		for row: Array in h.take():
			if row[0] is String:
				_left(row[1], row[2])
			else:
				if relay:
					relay.distribute(row[0], row[1], row[2], row.size() > 3 and row[3])
				for peer: int in row[0]:
					_send(peer, row[1], row[2])
	if relay:
		relay.flush()
		if _inviting and relay.state == Link.CLOSED:
			_inviting = false
			_members()
	_clean_t += dt
	if public_rooms and _clean_t > 5.0:
		_clean_t = 0.0
		_close_empty(EMPTY_ROOM_MS)

func _send(peer: int, bytes: PackedByteArray, light: bool = false) -> void:
	if peer == LOCAL:
		if _local:
			_local.to_client.append(bytes)
	elif _ws:
		_ws.send(peer, bytes, light)

func _on_message(peer: int, m: Dictionary) -> void:
	if relay and (not _online.has(peer) or relay.state != Link.OPEN):
		return
	if (m["t"] as String).begins_with("@"): # our own signals to the room, never from outside
		return
	if _room_of.has(peer):
		if not _room_of[peer].push(peer, m):
			_refuse(peer, "rate")
		return
	match m["t"]:
		"ping":
			_send(peer, Protocol.encode({"t": "pong", "c": m.get("c", 0)}))
		"join", "create":
			if m.get("v") != Protocol.VERSION:
				_refuse(peer, "version")
				return
			_enter(peer, m)

func _enter(peer: int, m: Dictionary) -> void:
	var h: SimHost = null
	if not public_rooms:
		h = rooms.values()[0] if not rooms.is_empty() else null
	elif m["t"] == "create":
		var now: int = Time.get_ticks_msec()
		if now - _made_at.get(peer, -9999) < 1500:
			return
		_made_at[peer] = now
		_close_empty(0 if rooms.size() >= MAX_ROOMS else EMPTY_ROOM_MS)
		if rooms.size() >= MAX_ROOMS:
			_refuse(peer, "busy")
			return
		h = _open_room(_defaults)
	else:
		h = rooms.get(Protocol.clean_code(m.get("code", "")))
	if h == null:
		_refuse(peer, "code")
		return
	_room_of[peer] = h
	if relay:
		h.push(peer, {"t":"@relay", "room":relay.context(), "seat":peer - Relay.PEER_BASE})
	if peer != LOCAL:
		print("[server] somebody joined")
	if not h.push(peer, m):
		_refuse(peer, "rate")

func _open_room(opts: Dictionary) -> SimHost:
	var code: String = ""
	while code == "" or rooms.has(code):
		code = ""
		for i: int in 4:
			code += LETTERS[randi() % LETTERS.length()]
	var h := SimHost.new()
	h.start(opts.merged({"code": code}, true))
	rooms[code] = h
	return h

func _close_empty(older_than: int) -> void:
	for code: String in rooms.keys():
		var h: SimHost = rooms[code]
		if h.stats()["people"] == 0 and h.stats()["empty_ms"] > older_than and not _room_of.values().has(h):
			h.stop()
			rooms.erase(code)
			print("[server] room closed ", code)

func _refuse(peer: int, why: String) -> void:
	if relay:
		relay.drop(peer, why)
		return
	_send(peer, Protocol.encode({"t": "bye", "why": why, "v": Protocol.VERSION}))
	if _ws:
		_ws.close(peer, why)

## The room let go of a connection: quit, kicked, full, replaced.
func _left(peer: int, why: String) -> void:
	_room_of.erase(peer)
	if peer != LOCAL:
		print("[server] somebody left")
		_refuse(peer, why if why != "" else "quit")

func _on_closed(peer: int) -> void:
	_made_at.erase(peer)
	var h: SimHost = _room_of.get(peer)
	if h:
		_room_of.erase(peer)
		h.push(peer, {"t": "@gone", "expired":peer >= Relay.PEER_BASE})

## Tells everybody why it is over, then stops the threads.
func shutdown(why: String = "host_left") -> void:
	if relay:
		relay.close()
		relay = null
		_online.clear()
	if _ws:
		for peer: int in _room_of:
			_refuse(peer, why)
		_ws.stop(why)
		_ws = null
	port = 0
	for h: SimHost in rooms.values():
		h.stop()
	rooms.clear()
	_room_of.clear()
	_local = null

func _exit_tree() -> void:
	shutdown()
