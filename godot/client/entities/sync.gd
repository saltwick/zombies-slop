class_name EntitySync
extends Node
## Turns buffered snapshots into this frame's zombies and players (ctx.zombies, ctx.players).
## Runs before every other module, so all of them see the same positions in a frame.
## New snapshot pair: read the bytes once. Every frame in between: only lerp.

const SNAP_DIST := 4.0                # further apart than this between two snapshots is a teleport, not a walk
const FORGET := 15.0

var ctx: Ctx
var _serial: int = -1
var _stamp: int = 0
var _dead: Dictionary[int, float] = {}     # killed by event, still in older snapshots
var _defs: Array[Dictionary] = []          # by type index
var _span: float = 0.05
var _stale: Array[ZView] = []
var _last_snapshot: Dictionary = {}
var _sweep_t: float = 0.0

func setup(c: Ctx) -> void:
	ctx = c
	for ty: String in E.ZTYPES:
		_defs.append(Data.row("zombies", ty))
	ctx.on("roster", _roster)
	ctx.on("zdie", _on_die)
	ctx.on("phase", func(e: Dictionary) -> void:
		if e.get("now") != "over":
			reset())
	ctx.on("welcome", func(_e: Dictionary) -> void: reset())

func _roster(e: Dictionary) -> void:
	_stamp += 1
	_read_zombies(PackedByteArray(), e["z"])
	_read_players([], e["p"])
	for q: PView in ctx.players.values():
		var left: float = float(ctx.row(q.id).get("dance", 0.0))
		if left > 0.0:
			q.emote = "dance"
			q.emote_t = left

func reset() -> void:
	_dead.clear()
	for q: PView in ctx.players.values():
		ctx.emit("player_gone", {"q": q})
	ctx.players.clear()
	for id: int in ctx.zombies.keys():
		_drop(ctx.zombies[id])
	_serial = -1
	_last_snapshot = {}

func _drop(z: ZView) -> void:
	ctx.emit("zgone", {"z": z})
	ctx.zombies.erase(z.id)

## Everybody else hears "zdie" too; order does not matter, the view object stays valid.
func _on_die(e: Dictionary) -> void:
	var id: int = int(e.get("id", -1))
	_dead[id] = ctx.time
	var z: ZView = ctx.zombies.get(id)
	if z:
		ctx.emit("zkilled", {"z": z, "e": e}) # the renderer turns the view into a corpse
		ctx.zombies.erase(id)

func _process(dt: float) -> void:
	if ctx == null or ctx.net == null:
		return
	var s: SnapBuffer = ctx.net.snaps
	if not s.sample(ctx.net.now(), dt):
		return
	if s.serial != _serial:
		_serial = s.serial
		_span = maxf(0.001, float(s.b["ts"]) - float(s.a["ts"]))
		_stamp += 1
		# Ordinarily the previous end pose is already decoded. Fall back to
		# reading both buffers when a frame skips a snapshot or on reset.
		_read_zombies(s.a["z"], s.b["z"], is_same(s.a, _last_snapshot))
		_last_snapshot = s.b
		_read_players(s.a["p"], s.b["p"])
		ctx.emit("snapshot", s.b)
	var k: float = s.k
	var yaw_weight := minf(k, 1.0)
	for id: int in ctx.zombies:
		var z: ZView = ctx.zombies[id]
		z.pos = z.p0.lerp(z.p1, k)
		z.yaw = lerp_angle(z.y0, z.y1, yaw_weight)
	for q: PView in ctx.players.values():
		_move_player(q, k, dt)
	_sweep_t += dt
	if _sweep_t > 5.0:
		_sweep_t = 0.0
		for id: int in _dead.keys():
			if ctx.time - _dead[id] > FORGET:
				_dead.erase(id)

func _read_zombies(from: PackedByteArray, to: PackedByteArray, contiguous: bool = false) -> void:
	var size: int = Snapshot.ROW
	# newer positions first: they decide who exists
	for o: int in range(0, to.size() - size + 1, size):
		var id: int = to.decode_u16(o)
		if _dead.has(id):
			continue
		var z: ZView = ctx.zombies.get(id)
		if z == null:
			z = _new_zombie(id, to[o + 2])
			z.scale = to[o + 16] / Snapshot.SCALE_ONE
			z.seed = to[o + 15]
			ctx.zombies[id] = z
		var previous := z.p1
		var facing := z.y1
		z.p1 = Vector3(to.decode_s16(o + 3), to.decode_s16(o + 5), to.decode_s16(o + 7)) * 0.01
		z.y1 = to[o + 9] * TAU / 256.0
		if contiguous and z.stamp != 0 and previous.distance_squared_to(z.p1) < SNAP_DIST * SNAP_DIST:
			z.p0 = previous
			z.y0 = facing
		else:
			z.p0 = z.p1
			z.y0 = z.y1
		z.state = to[o + 10]
		z.hp = to[o + 11]
		z.status = to.decode_u16(o + 12)
		z.act = to[o + 14]
		z.cold = to[o + 17] / 255.0
		z.scale = to[o + 16] / Snapshot.SCALE_ONE
		if z.stamp == 0:
			z.pos = z.p1
			z.yaw = z.y1
			z.stamp = _stamp
			ctx.emit("zspawn", {"z": z})
		z.stamp = _stamp
	for o: int in range(0, 0 if contiguous else from.size() - size + 1, size):
		var z: ZView = ctx.zombies.get(from.decode_u16(o))
		if z and z.stamp == _stamp:
			var p := Vector3(from.decode_s16(o + 3), from.decode_s16(o + 5), from.decode_s16(o + 7)) * 0.01
			if p.distance_squared_to(z.p1) < SNAP_DIST * SNAP_DIST:
				z.p0 = p
				z.y0 = from[o + 9] * TAU / 256.0
	for id: int in ctx.zombies:
		var z: ZView = ctx.zombies[id]
		if z.stamp != _stamp:
			_stale.append(z)
		else:
			z.speed = Vector2(z.p1.x - z.p0.x, z.p1.z - z.p0.z).length() / _span
	for z: ZView in _stale:
		_drop(z)
	_stale.clear()

func _new_zombie(id: int, type_ix: int) -> ZView:
	var z := ZView.new()
	z.id = id
	z.type_ix = clampi(type_ix, 0, E.ZTYPES.size() - 1)
	z.type = E.ZTYPES[z.type_ix]
	z.radius = float(_defs[z.type_ix].get("radius", 0.45))
	z.height = float(_defs[z.type_ix].get("height", 1.8))
	z.born = ctx.time
	return z

func _read_players(from: Array, to: Array) -> void:
	for row: Array in to:
		var id: int = int(row[0])
		if id == ctx.my_id and not (ctx.player and (ctx.player.dancing or ctx.player.dead)): # me only where the camera is outside
			continue
		var q: PView = ctx.players.get(id)
		if q == null:
			q = PView.new()
			q.id = id
			q.pos = row[1]
			q.yaw = row[2]
			if id == ctx.my_id and ctx.player.dancing:
				q.emote = "dance"
				q.emote_t = 4.0
			ctx.players[id] = q
		q.p1 = row[1]
		q.y1 = row[2]
		q.t1 = row[3]
		q.p0 = q.p1
		q.y0 = q.y1
		q.t0 = q.t1
		q.flags = int(row[4])
		q.weapon = E.WEAPONS[int(row[5])] if int(row[5]) >= 0 and int(row[5]) < E.WEAPONS.size() else "pistol"
		q.pap = int(row[6]) & 1 != 0
		q.tier = int(row[7]) if row.size() > 7 else 0
		q.stamp = _stamp
	for row: Array in from:
		var q: PView = ctx.players.get(int(row[0]))
		if q and q.stamp == _stamp and (row[1] as Vector3).distance_squared_to(q.p1) < SNAP_DIST * SNAP_DIST:
			q.p0 = row[1]
			q.y0 = row[2]
			q.t0 = row[3]
	for id: int in ctx.players.keys():
		if ctx.players[id].stamp != _stamp:
			ctx.emit("player_gone", {"q": ctx.players[id]})
			ctx.players.erase(id)

func _move_player(q: PView, k: float, dt: float) -> void:
	var p: Vector3 = q.p0.lerp(q.p1, k)
	if dt > 0.0:
		var v: Vector3 = (p - q.pos) / dt
		q.vel = q.vel.lerp(v if v.length_squared() < 900.0 else Vector3.ZERO, minf(1.0, dt * 10.0))
	q.pos = p
	q.yaw = lerp_angle(q.y0, q.y1, minf(k, 1.0))
	q.pitch = lerpf(q.t0, q.t1, minf(k, 1.0))
	q.emote_t = maxf(0.0, q.emote_t - dt)
	q.fire_t = maxf(0.0, q.fire_t - dt * 7.0)
	q.slash_t = maxf(0.0, q.slash_t - dt)
