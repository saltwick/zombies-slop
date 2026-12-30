class_name Room
extends RefCounted
## One game with its players' connections. Lives entirely inside a SimHost thread: peers in, packets out.
## Turns the sim's outbox (player ids) into packets for connections (peer ids).

const NOTED: PackedStringArray = ["@gone", "join", "create", "quit", "start", "restart", "lobby", "set", "kick", "host", "bot", "dev"] # steps for the flight recorder

var sim: Sim
var code: String = ""
var peer_of: Dictionary[int, int] = {}    # player id -> peer id
var pid_of: Dictionary[int, int] = {}     # peer id -> player id
var empty_since: int = 0
var paused: bool = false                  # the only person here has a menu open: SimHost leaves the ticks out
## [peer ids: PackedInt32Array, bytes, light] or ["left", peer id, why]
var packets: Array = []

func setup(opts: Dictionary, scripts: Array[GDScript] = []) -> void:
	code = str(opts.get("code", ""))
	sim = Sim.new().setup(opts, scripts)
	empty_since = Time.get_ticks_msec()
	for i: int in int(opts.get("bots", 0)):
		sim.add_bot()

func handle(peer: int, m: Dictionary) -> void:
	var t: String = m["t"]
	if t in NOTED:
		Trail.mark("message %s from player %d%s" % [t, pid_of.get(peer, -1), " " + JSON.stringify(m).left(200) if t in ["dev", "set"] else ""])
	var p: SimPlayer = sim.players.get(pid_of.get(peer, -1))
	if t == "pause":
		if p != null:
			_pause(m.get("on") == true)
		return
	if t == "@gone": # the connection ended, the seat stays warm for a while
		_forget(peer)
		if p:
			sim.leave(p, false)
	elif p != null:
		if t == "set" and m.get("rules") is Array:
			_set_rules(p, m["rules"])
		sim.message(p, m)
		if t == "quit":
			_forget(peer)
			packets.append(["left", peer, ""])
	elif t == "join" or t == "create":
		_join(peer, m)
	if paused and not _may_pause(): # a friend came in, or the game was left
		_pause(false)
	flush()

func _may_pause() -> bool:
	return humans() == 1 and sim.G["phase"] == "play"

## Time stands still only for somebody alone. Everybody here hears it, so nobody's picture stays frozen.
func _pause(on: bool) -> void:
	on = on and _may_pause()
	paused = on
	packets.append([PackedInt32Array(pid_of.keys()), Protocol.encode({"t": "pause", "on": on}), false])

## House rules picked by hand in the lobby. An empty list means none; "random" (or never touching it) leaves them to the seed.
func _set_rules(p: SimPlayer, wanted: Array) -> void:
	if sim.G["phase"] != "lobby" or int(WorldState.build(sim).get("host", 0)) != p.id:
		return
	if wanted.has("random"):
		sim.layout_picks.erase("rules")
		sim.G.erase("rules")
	else:
		var list: Array[String] = []
		for id: Variant in wanted.slice(0, 12):
			if id is String and Layout.rule_table().has(id) and not list.has(id):
				list.append(id)
		sim.layout_picks["rules"] = list
		sim.G["rules"] = list.duplicate()
	sim.touch_state()

func _join(peer: int, m: Dictionary) -> void:
	var p: SimPlayer = sim.join(m)
	if p == null:
		packets.append(["left", peer, "full"])
		return
	if peer_of.has(p.id): # the same seat from a second window: the newer one wins
		var old: int = peer_of[p.id]
		_forget(old)
		packets.append(["left", old, "replaced"])
	peer_of[p.id] = peer
	pid_of[peer] = p.id

func _forget(peer: int) -> void:
	var pid: int = pid_of.get(peer, -1)
	pid_of.erase(peer)
	if peer_of.get(pid, -1) == peer:
		peer_of.erase(pid)
	if pid_of.is_empty():
		empty_since = Time.get_ticks_msec()

func tick(dt: float) -> void:
	sim.step(dt)
	flush()

func flush() -> void:
	for row: Array in sim.take_outbox():
		var to: int = row[0]
		var m: Dictionary = row[2]
		var list := PackedInt32Array()
		if to != 0:
			if not peer_of.has(to):
				continue
			list.append(peer_of[to])
		else:
			var skip: int = peer_of.get(int(row[1]), -1)
			for peer: int in pid_of:
				if peer != skip:
					list.append(peer)
		if list.is_empty():
			continue
		if m["t"] == "g":
			m["code"] = code
		packets.append([list, Protocol.encode(m), m["t"] == "s"])
		if m["t"] == "kicked":
			_forget(list[0])
			packets.append(["left", list[0], "kicked"])

func humans() -> int:
	return pid_of.size()

func dispose() -> void:
	sim.dispose()
	sim = null
