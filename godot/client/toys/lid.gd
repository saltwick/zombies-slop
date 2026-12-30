extends Toy
## Bin Lid of Justice in the air. The server sends corners ("from here to there, this long"); between them the lid flies straight, so this
## only has to keep its own clock near the server's. My own first leg is worked out here with the same rules, so it leaves the arm at once.

const V := LidRules.V
const LOST := 1.2                  # no word from the server for this long after my throw: it was never thrown
const SPIN := 24.0

class Leg:
	var kind: int
	var t: float
	var from: Vector3
	var to: Vector3
	var dur: float
	var id: int
	var told: bool = false         # its bang has been heard

class Flight:
	var pid: int
	var n: int = 0
	var node: Node3D
	var legs: Array[Leg] = []
	var at: int = 0                # the leg it is on
	var c: float = 0.0             # my clock
	var goal: float = 0.0          # the server's, as far as I know
	var sure: bool = true          # the server has spoken
	var shown: Vector3
	var off: Vector3
	var spin: float = 0.0
	var tilt: Vector3 = Vector3.UP
	var trail: float = 0.0
	var over: float = -1.0         # clock time at which it is done
	var caught: bool = true

var fly: Dictionary[int, Flight] = {}
var _spare: Array[Node3D] = []
var _blocks: Dictionary[int, float] = {}
var _done: Array[int] = []

func ready_up() -> void:
	ctx.on("lid", _on_rows)
	ctx.on("lid_throw", _on_throw)
	ctx.on("block", _on_block)

func reset() -> void:
	for pid: int in fly.keys():
		_drop(pid, false)

func out(pid: int) -> bool:
	return fly.has(pid)

func _arm(pid: int) -> Vector3:
	return toys.hand_of(pid)

func _node(pid: int) -> Node3D:
	var n: Node3D = _spare.pop_back() if not _spare.is_empty() else null
	if n == null:
		n = Node3D.new()
		var turn := Node3D.new() # the model is a disc standing on its rim with the face to +X: lay it flat, face up
		turn.rotation.z = PI * 0.5
		turn.name = "turn"
		n.add_child(turn)
		add_child(n)
	var holder: Node3D = n.get_node("turn")
	for c: Node in holder.get_children():
		c.free()
	var pap: bool = false
	var tier: int = 0
	if toys.mine(pid):
		for w: Variant in ctx.me.get("weapons", []):
			if w is Dictionary and w.get("id") == "shield":
				pap = bool(w.get("pap", false))
	elif ctx.players.has(pid):
		pap = ctx.players[pid].pap
		tier = ctx.players[pid].tier
	holder.add_child(GunModels.make("shield", {"id": "shield", "pap": pap, "tier": tier}))
	n.visible = true
	return n

# ---- what happened ----
func _on_throw(e: Dictionary) -> void:
	var pid: int = ctx.my_id
	if fly.has(pid):
		_drop(pid, true)
	var f := _begin(pid, int(e["n"]), e["o"])
	f.sure = false
	var lid: LidRules.Lid = LidRules.new_lid(e["o"], e["d"], bool(e.get("pap", false)))
	if ctx.grid is MapGrid:
		var list: Array = []
		for id: int in ctx.zombies:
			var z: ZView = ctx.zombies[id]
			var k: float = 0.27 if z.status & 128 else 1.0
			list.append(LidRules.Body.make(id, z.pos, z.radius * k, z.height * k))
		LidRules.corner(ctx.grid, lid, V.THROW, list)
	else:
		lid.out.append([V.THROW, 0.0, lid.pos, lid.pos + lid.dir * 30.0, 30.0 / float(lid.cfg["speed"]), 0])
	_add(f, lid.out[0])

func _begin(pid: int, n: int, at: Vector3) -> Flight:
	var f := Flight.new()
	f.pid = pid
	f.n = n
	f.node = _node(pid)
	f.shown = at
	f.node.position = at
	fly[pid] = f
	_tell(pid, true, false)
	return f

func _add(f: Flight, row: Array) -> void:
	var l := Leg.new()
	l.kind = int(row[0])
	l.t = float(row[1])
	l.from = row[2]
	l.to = row[3]
	l.dur = maxf(0.001, float(row[4]))
	l.id = int(row[5]) if row.size() > 5 else 0
	f.legs.append(l)

## Rows: [pid, throw number, kind, ms since the throw, from, to, ms to get there, zombie id]
func _on_rows(e: Dictionary) -> void:
	for r: Array in e.get("v", []):
		var pid: int = int(r[0])
		var n: int = int(r[1])
		var kind: int = int(r[2])
		var t: float = float(r[3]) * 0.001
		var f: Flight = fly.get(pid)
		if kind == V.CAUGHT or kind == V.GONE:
			if f and (f.n == n or not toys.mine(pid)):
				f.sure = true
				f.caught = kind == V.CAUGHT
				if kind == V.GONE:
					_drop(pid, false)
				else:
					f.over = minf(t, f.c + 0.25)
			continue
		if r.size() < 7 or not toys.known(pid):
			continue
		if f == null or f.n != n:
			if toys.mine(pid) and (f != null or kind != V.THROW):
				continue # an old throw of mine still talking
			if f:
				_drop(pid, true)
			f = _begin(pid, n, r[4])
			f.c = float(r[8]) * 0.001 if r.size() > 8 else t
			if not toys.mine(pid) and r.size() <= 8:
				toys.sound("shieldThrow", r[4], 0.8)
		if not f.sure and kind == V.THROW: # my guess becomes what the server says
			f.legs.clear()
			f.at = 0
		f.sure = true
		f.goal = float(r[8]) * 0.001 if r.size() > 8 else t
		# corners that were planned from a leg that never got that far
		_add(f, [kind, t, r[4], r[5], float(r[6]) * 0.001, r[7] if r.size() > 7 else 0])

func _on_block(e: Dictionary) -> void:
	var pid: int = int(e.get("pid", -1))
	if not toys.known(pid):
		return
	_blocks[pid] = 0.4
	var at: Vector3 = _arm(pid) + toys.look_of(pid) * 0.3
	toys.fx(&"sparks", [at, Color("ffd385"), 9])
	toys.pops.pop(at + Vector3(0, 0.35, 0) + toys.look_of(pid) * (0.7 if toys.mine(pid) else 0.0), 0.7, "toys.clang", Color("d3e5df"))
	if toys.mine(pid):
		toys.shake(at, 0.22)
	ctx.emit("lid_block", {"pid": pid})

func _tell(pid: int, gone: bool, caught: bool) -> void:
	if toys.mine(pid):
		ctx.emit("lid_state", {"out": gone, "caught": caught})
	elif ctx.players.has(pid):
		var q: PView = ctx.players[pid]
		q.hands = PView.H.EMPTY if gone else PView.H.GUN

func _drop(pid: int, caught: bool) -> void:
	var f: Flight = fly[pid]
	fly.erase(pid)
	f.node.visible = false
	_spare.append(f.node)
	if caught:
		toys.sound("shieldCatch", Vector3.INF if toys.mine(pid) else f.shown, 0.9)
		if toys.mine(pid):
			toys.shake(f.shown, 0.12)
	else:
		toys.fx(&"smoke", [f.shown, Color("94adbf"), 5, 0.3, 0.6])
	_tell(pid, false, caught)

# ---- every frame ----
func tick(dt: float) -> void:
	if fly.is_empty():
		return
	_done.clear()
	for pid: int in fly:
		if not _move(fly[pid], dt):
			_done.append(pid)
	for pid: int in _done:
		if fly.has(pid):
			_drop(pid, fly[pid].caught)

## Where leg l has the lid at clock c.
func _on_leg(f: Flight, l: Leg, c: float) -> Vector3:
	var u: float = clampf((c - l.t) / l.dur, 0.0, 1.0)
	if l.kind != V.BACK:
		if l.kind == V.HIT or l.kind == V.WALL: # it stands still for a blink where it hit: that is what makes it feel heavy
			var hold: float = float((Data.t("lid")["flight"] as Dictionary)["hold"]) if l.kind == V.HIT else 0.0
			u = clampf((c - l.t - hold) / maxf(0.001, l.dur - hold), 0.0, 1.0)
		return l.from.lerp(l.to, u)
	u = u * u * (1.6 - 0.6 * u)
	var home: Vector3 = _arm(f.pid)
	var way: Vector3 = home - l.from
	var side := Vector3(-way.z, 0.0, way.x) * 0.16
	return l.from.lerp(home, u) + (side + Vector3(0, 0.6, 0)) * sin(u * PI) * minf(1.0, way.length() * 0.2)

func _move(f: Flight, dt: float) -> bool:
	f.goal += dt
	f.c += dt * (clampf(1.0 + (f.goal - f.c) * 3.0, 0.62, 1.5) if f.sure else 1.0)
	if not f.sure and f.c > LOST:
		f.caught = false
		return false
	var was: Vector3 = f.shown
	while f.at + 1 < f.legs.size() and f.legs[f.at + 1].t <= f.c:
		var old: Vector3 = _on_leg(f, f.legs[f.at], f.c)
		f.at += 1
		var l: Leg = f.legs[f.at]
		f.off += old - _on_leg(f, l, f.c)
		if l.kind == V.HIT or l.kind == V.WALL:
			_bang(f, l)
	if f.legs.is_empty():
		return false
	var leg: Leg = f.legs[f.at]
	f.off *= exp(-16.0 * dt)
	f.shown = _on_leg(f, leg, f.c) + f.off
	var home: bool = leg.kind == V.BACK and f.c >= leg.t + leg.dur
	if home or (f.over >= 0.0 and f.c >= f.over and leg.kind == V.BACK):
		f.caught = true
		return false
	if f.c > leg.t + leg.dur + 2.5: # nobody tells me anything any more
		f.caught = false
		return false
	var v: Vector3 = f.shown - was
	f.spin += dt * SPIN
	var lean: Vector3 = Vector3.UP
	if v.length_squared() > 1e-6:
		lean = (Vector3.UP + v.normalized().cross(Vector3.UP) * 0.28).normalized() # banks like a frisbee
	f.tilt = f.tilt.lerp(lean, damp(9.0, dt)).normalized()
	f.node.transform = Transform3D(Basis(Quaternion(Vector3.UP, f.tilt)) * Basis(Vector3.UP, f.spin) * Basis.from_scale(Vector3.ONE * (clampf(ctx.camera.global_position.distance_to(f.shown) * 0.42, 0.34, 1.15) if toys.mine(f.pid) else 1.15)), f.shown) # close to my face as small as on my arm
	f.node.visible = f.c > 0.02
	f.trail -= dt
	if f.trail <= 0.0 and v.length_squared() > 0.0001:
		f.trail = 0.016
		if f.shown.distance_squared_to(ctx.camera.global_position) > 4.0:
			toys.fx(&"beam", [was, f.shown, Color("ffc95a") if toys.mine(f.pid) else Color("9fd0e8"), 0.16, 0.055])
	return true

func _bang(f: Flight, l: Leg) -> void:
	var p: Vector3 = l.from
	var k: float = 1.0 + 0.06 * mini(10, f.at) # climbs a scale from hit to hit
	if l.kind == V.WALL:
		toys.fx(&"sparks", [p, Color("ffd385"), 6])
		toys.sound("shieldPing", p, 0.6, 0.8 * k)
		return
	var way: Vector3 = (l.to - l.from).normalized()
	toys.fx(&"burst", [p, Color("ffd385"), 9, 5.0, 0.11])
	toys.fx(&"blood", [p, way, 6])
	toys.pops.pop(p + Vector3(0, 0.5, 0), 0.9, "toys.clang", Color("fff1c3"))
	toys.sound("shieldPing", p, 1.0, k)
	if toys.mine(f.pid):
		if ctx.hud and ctx.hud.has_method("hitmarker"):
			ctx.hud.hitmarker(false, false)
		toys.shake(p, 0.1, 40.0)
