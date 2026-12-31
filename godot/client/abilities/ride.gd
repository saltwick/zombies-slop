class_name SpellRide
extends Node3D
## Ice Slide, the ride: moves me by core/ice_rules.gd and draws the ribbon of everybody who rides. A piece of ribbon is one instance of one mesh,
## written once when somebody passed; growing and melting is done by shaders/ride.gdshader.

const STEP := 0.6                # metres of path per piece
const TIP := 9                   # pieces that grow ahead of the feet
const RIDERS := 8
const PIECES := 1200
const MESH_FROM := RIDERS * TIP
const MELT := 1.5                # seconds, as in shaders/ride.gdshader
const REACH := 0.58              # metres each of them is long
const TIP_WIDE: Array[float] = [1.0, 1.0, 0.99, 0.96, 0.91, 0.84, 0.72, 0.56, 0.34, 0.05]
const PROFILE: Array[Vector2] = [Vector2(-1.1, 0.2), Vector2(-0.88, 0.16), Vector2(-0.64, 0.015), Vector2(0, -0.02), Vector2(0.64, 0.015), Vector2(0.88, 0.16),
	Vector2(1.1, 0.2), Vector2(0.9, -0.09), Vector2(0.25, -0.27), Vector2(-0.45, -0.24), Vector2(-0.92, -0.08)]

class Rider:
	var pid: int
	var slot: int
	var last: Vector3 = Vector3.INF
	var yaw: float = 0.0
	var bank: float = 0.0
	var t: float = 0.0
	var secs: float = 7.0
	var loop: int = 0
	var spray: float = 0.0
	var n: int = 0                   # pieces so far: the picture in the ice runs on over them
	var stay: float = 0.0
	var jet: MeshInstance3D = null   # the breath out of the hand that lays the ribbon
	var aim: Vector3 = Vector3.INF   # where it hits
	var lamp: SpellVfx.Lamp = null
	var turn: int = 0
	var post: float = 2.0            # metres since the last column
	var mist: float = 0.0

var ab: SpellCasting
var ctx
var riders: Dictionary[int, Rider] = {}
var me: IceRules.Ride = null
var _mesh: MultiMesh
var _mat: ShaderMaterial
var _spikes: Bits
var _posts: Bits
var _next: int = 0
var _pos: PackedVector3Array = []    # end of every piece, for standing on it
var _born: PackedFloat32Array = []
var _who: PackedInt32Array = []
var _stay: PackedFloat32Array = []   # and how much longer than usual it lies there
var _most: float = 0.0               # the longest of those
var _near: PackedInt32Array = []
var _life: float = 6.0
var _off_t: float = -9.0             # when I left my own ride
var _from: Vector3
var _side: float = 0.0
var _any_t: float = -99.0            # when the newest piece was laid
var _wet: int = 0                    # the oldest piece that has not begun to melt

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	name = "Ride"
	_life = float(IceRules.cfg()["life"])
	_mat = ab.vfx.material("ride")
	_mat.set_shader_parameter("life", _life)
	_mat.set_shader_parameter("half_wide", float(IceRules.cfg()["half"]))
	_mesh = MultiMesh.new()
	_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_mesh.use_custom_data = true
	_mesh.mesh = _piece()
	_mesh.instance_count = MESH_FROM + PIECES
	_mesh.visible_instance_count = 0
	_mesh.custom_aabb = AABB(Vector3.ONE * -512, Vector3.ONE * 1024)
	var n := MultiMeshInstance3D.new()
	n.multimesh = _mesh
	n.material_override = _mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	var bit: ShaderMaterial = ab.vfx.material("ride_bit")
	_spikes = _bits(_turned([Vector2(1.0, 0.0), Vector2(0.0, -1.0)], 5, 0.0), PIECES * 2, bit)
	_posts = _bits(_turned([Vector2(0.5, 0.0), Vector2(0.3, -0.07), Vector2(0.17, -0.22), Vector2(0.11, -0.5), Vector2(0.15, -0.78), Vector2(0.3, -0.93), Vector2(0.62, -1.0)], 7, 0.22), 320, bit)
	_pos.resize(PIECES)
	_born.resize(PIECES)
	_born.fill(-99.0)
	_who.resize(PIECES)
	_stay.resize(PIECES)
	for i: int in MESH_FROM:
		_mesh.set_instance_custom_data(i, Color(-999, -999, 0, 0))
	ab.moves.ride = _drive
	ab.moves.ice_floor = floor_at
	ctx.on("ice", _on_ice)

static func _piece() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = PROFILE.size()
	var out: Array[Vector3] = []
	for i: int in n: # round, not cut
		var way: Vector2 = PROFILE[(i + 1) % n] - PROFILE[(i + n - 1) % n]
		out.append(Vector3(-way.y, way.x, 0.0).normalized())
	for i: int in n:
		var k: int = (i + 1) % n
		for z: int in 3:
			for v: Array in [[i, z], [k, z + 1], [k, z], [i, z], [i, z + 1], [k, z + 1]]:
				st.set_uv(Vector2(1.0 if int(v[0]) > 6 else 0.0, 0))
				st.set_normal(out[v[0]])
				st.add_vertex(Vector3(PROFILE[v[0]].x, PROFILE[v[0]].y, int(v[1]) / 3.0))
	st.index()
	return st.commit()

## Something round that hangs down from its origin: rings = [radius, y], wavy = how far from round.
static func _turned(rings: Array[Vector2], sides: int, wavy: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(r: Vector2, k: int) -> Vector3:
		var a: float = TAU * (k % sides) / sides
		var l: float = r.x * (1.0 + wavy * sin(a * 3.0 + r.y * 9.0))
		return Vector3(cos(a) * l, r.y, sin(a) * l)
	for i: int in rings.size() - 1:
		for k: int in sides:
			for v: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i + 1, k]]:
				if wavy > 0.0:
					st.set_smooth_group(0)
				else:
					st.set_smooth_group(-1)
				st.add_vertex(at.call(rings[v[0]], v[1]))
	st.index()
	st.generate_normals()
	return st.commit()

class Bits: # icicles or columns
	var mesh := MultiMesh.new()
	var next: int = 0

	func put(t: Transform3D, born: float, life: float, kind: int) -> void:
		mesh.set_instance_transform(next, t)
		mesh.set_instance_custom_data(next, Color(born, randf(), life, kind))
		next = (next + 1) % mesh.instance_count
		mesh.visible_instance_count = maxi(mesh.visible_instance_count, next if next > 0 else mesh.instance_count)

	func clear() -> void:
		next = 0
		mesh.visible_instance_count = 0

func _bits(shape: Mesh, most: int, mat: ShaderMaterial) -> Bits:
	var b := Bits.new()
	b.mesh.transform_format = MultiMesh.TRANSFORM_3D
	b.mesh.use_custom_data = true
	b.mesh.mesh = shape
	b.mesh.instance_count = most
	b.mesh.visible_instance_count = 0
	b.mesh.custom_aabb = AABB(Vector3.ONE * -512, Vector3.ONE * 1024)
	var n := MultiMeshInstance3D.new()
	n.multimesh = b.mesh
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return b

## What hangs from this piece, stands on its rim and carries it.
func _dress(r: Rider, p: Vector3, yaw: float, bank: float, born: float) -> void:
	var life: float = _life + r.stay
	var half: float = float(IceRules.cfg()["half"])
	var high: float = p.y - ctx.grid.floor_at(p + Vector3.UP * 0.3)
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	for e: float in [-1.0, 1.0]:
		if high > 0.35 and randf() < 0.75:
			var l: float = minf(high - 0.1, 0.14 + randf() * randf() * 0.75)
			var u: float = e * randf_range(0.7, 1.0) * half
			_spikes.put(_hang(p + side * u + Vector3.UP * (u * sin(bank) - 0.06), Vector3(randf_range(-0.08, 0.08), -1.0, randf_range(-0.08, 0.08)), 0.035 + l * 0.07, l), born, life, 0)
		if randf() < (0.6 if high < 0.5 else 0.3):
			var l: float = 0.12 + randf() * randf() * 0.42
			var u: float = e * randf_range(0.98, 1.1) * half
			_spikes.put(_hang(p + side * u + Vector3.UP * (u * sin(bank) - 0.03), Vector3.UP + side * e * randf_range(0.55, 0.95) + back * randf_range(0.1, 0.5), 0.05 + l * 0.12, l), born, life, 1)
	r.post += STEP
	if high > 0.75 and high < 14.0 and r.post > 2.5:
		r.post = 0.0
		_posts.put(_hang(p - Vector3.UP * 0.12, Vector3.DOWN, 0.55 + high * 0.05, high - 0.1), born, life, 2)

static func _hang(at: Vector3, to: Vector3, wide: float, long: float) -> Transform3D:
	var y: Vector3 = -to.normalized()
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized().rotated(y, randf() * TAU)
	return Transform3D(Basis(x * wide, y * long, x.cross(y) * wide), at)

# ---- laying ice ----
func _write(i: int, a: Vector3, b: Vector3, yaw_a: float, yaw_b: float, bank_a: float, bank_b: float, wide_a: float, wide_b: float, born_a: float, born_b: float, sd: float) -> void:
	_mesh.set_instance_transform(i, Transform3D(Basis(a, b, Vector3(yaw_a, yaw_b, bank_a)), Vector3(bank_b, wide_a, wide_b)))
	var mid: Vector3 = (a + b) * 0.5
	_mesh.set_instance_custom_data(i, Color(born_a, born_b, sd, clampf(mid.y - ctx.grid.floor_at(mid), 0.0, 12.0)))

func _lay(r: Rider, to: Vector3, yaw: float, bank: float, age: float = 0.0) -> void:
	var born: float = ab.clock - age
	r.n += 1
	_write(MESH_FROM + _next, r.last, to, r.yaw, yaw, r.bank, bank, 1.0, 1.0, born - 0.25, born - 0.2, _number(r, 0))
	_stay[_next] = r.stay
	_most = maxf(_most, r.stay)
	_pos[_next] = to
	_born[_next] = born
	_who[_next] = r.pid
	_next = (_next + 1) % PIECES
	_mesh.visible_instance_count = maxi(_mesh.visible_instance_count, MESH_FROM + (_next if _next > 0 else PIECES))
	_any_t = ab.clock
	_dress(r, to, yaw, bank, born)
	r.last = to
	r.yaw = yaw
	r.bank = bank

func _number(r: Rider, more: int) -> float:
	return (r.n + more) % 97 + 100.0 * roundf(r.stay * 10.0)

func _follow(r: Rider, dt: float) -> void:
	r.t += dt
	var own: bool = r.pid == ctx.my_id
	var feet: Vector3 = ab.feet(r.pid)
	if not feet.is_finite() or r.t > r.secs + 1.5:
		stop(r.pid)
		return
	var p: Vector3 = feet - Vector3.UP * 0.05
	if not r.last.is_finite():
		r.last = p
		r.yaw = ab.yaw_of(r.pid)
	var way: Vector3 = p - r.last
	var yaw: float = r.yaw
	if own and me:
		yaw = r.yaw + wrapf(me.yaw - r.yaw, -PI, PI)
		r.bank = lerpf(r.bank, clampf(me.turn * 0.16, -0.42, 0.42), SpellSchool.damp(9.0, dt))
	elif Vector2(way.x, way.z).length() > 0.05:
		yaw = r.yaw + wrapf(atan2(-way.x, -way.z) - r.yaw, -PI, PI)
		r.bank = lerpf(r.bank, clampf((yaw - r.yaw) * 1.6, -0.42, 0.42), SpellSchool.damp(7.0, dt))
	if way.length() > 5.0:
		r.last = p
	elif way.length() >= STEP:
		_lay(r, p, yaw, r.bank)
	# the part that is not there yet: from the last piece to under my feet and a bit ahead
	var from: Vector3 = r.last
	var turn: float = me.turn if own and me else 0.0
	var slope: float = me.slope if own and me else clampf(way.normalized().y, -0.7, 0.7) if way.length() > 0.2 else 0.0
	var ahead: float = yaw
	var last_yaw: float = r.yaw
	var most: float = minf(1.0, r.t * 5.0)
	var bow := Vector3(-sin(yaw) * cos(slope), sin(slope), -cos(yaw) * cos(slope))
	var room: float = ctx.grid.ray(p + Vector3.UP * 0.7, bow, REACH * TIP)
	var one: float = minf(REACH * most, maxf(0.05, room - 0.3) / (TIP - 1))
	for i: int in TIP:
		var to: Vector3 = p if i == 0 else from + Vector3(-sin(ahead) * cos(slope), sin(slope), -cos(ahead) * cos(slope)) * one
		if i > 0:
			ahead += turn * one * 0.075
			to.y = maxf(to.y, ctx.grid.floor_at(to, 1.0) + 0.03)
		_write(r.slot * TIP + i, from, to, last_yaw, ahead, r.bank, r.bank, TIP_WIDE[i], TIP_WIDE[i + 1], ab.clock - (TIP - i) * 0.05, ab.clock - (TIP - 1 - i) * 0.05, _number(r, 1 + i))
		from = to
		last_yaw = ahead
	ab.loop_at(r.loop, feet)
	var q: PView = ctx.players.get(r.pid)
	if q:
		q.ride = true
		q.bank = r.bank
	_blow(r, from, p, yaw, dt)

## The same breath that made the patch: out of the open hand onto the tip of the ribbon, and what it throws up there.
func _blow(r: Rider, tip: Vector3, feet: Vector3, yaw: float, dt: float) -> void:
	var v: SpellVfx = ab.vfx
	var own: bool = r.pid == ctx.my_id
	var breath: FrostBreath = ab.schools["ice"].get("breath")
	var hand: Vector3 = ab.hand_at(r.pid)
	if breath == null or not hand.is_finite():
		return
	v.whose(own)
	var ahead := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var to: Vector3 = tip + ahead * 0.5 + Vector3.UP * 0.05
	if not r.aim.is_finite():
		r.aim = breath.hand_over(r.pid, to)
	r.aim = r.aim.lerp(to, SpellSchool.damp(9.0, dt)) if r.t < 0.6 else to
	if r.jet == null:
		r.jet = ab.looks.jet()
	breath.jet(r.jet, hand, r.aim, 0.34)
	if r.lamp == null or r.lamp.turn != r.turn:
		r.lamp = v.lamp(r.aim, FrostBreath.TONE, 1.5, 7.0, INF, 1.2)
		r.turn = r.lamp.turn if r.lamp else 0
	if r.lamp:
		r.lamp.node.position = hand.lerp(r.aim, 0.7) + Vector3.UP * 0.6
	r.spray += dt * 85.0 * v.many
	while r.spray > 1.0:
		r.spray -= 1.0
		breath.gust(hand, r.aim, 1.1)
	r.mist += dt * 34.0 * v.many
	var side := Vector3(-ahead.z, 0.0, ahead.x)
	while r.mist > 1.0: # cold that rolls off both edges, and snow from the shoes
		r.mist -= 1.0
		var e: float = 1.0 if randf() < 0.5 else -1.0
		if randf() < 0.6:
			v.bit(SpellVfx.SMOKE, 0, tip + side * e * 0.7 - ahead * randf_range(0.0, 1.4), side * e * randf_range(0.8, 2.2) + ahead * 2.0 + Vector3.UP * randf_range(-0.2, 0.6), 0.12, randf_range(0.4, 0.75), randf_range(0.6, 1.1), -0.6, 2.4, 1.0, Color(0.62, 0.82, 0.94, 0.4), 1.0)
		else:
			var back: Vector3 = feet - ahead * (0.4 if not own else 0.9) + side * e * 0.18
			v.chip(back + Vector3.UP * 0.08, side * e * randf_range(0.5, 2.0) + Vector3.UP * randf_range(1.0, 2.6) - ahead * randf_range(0.0, 2.0), randf_range(0.035, 0.08), Color("e9f8ff"), randf_range(0.4, 0.8), back.y - 3.0, 1.4, 0.3)

func start(pid: int, secs: float, stay: float = 0.0) -> void:
	var r: Rider = riders.get(pid)
	if r:
		r.secs = secs
		return
	var used: PackedInt32Array = []
	for q: Rider in riders.values():
		used.append(q.slot)
	r = Rider.new()
	r.pid = pid
	r.secs = secs
	r.stay = stay
	while used.has(r.slot):
		r.slot += 1
	if r.slot >= RIDERS:
		return
	riders[pid] = r
	r.loop = ab.loop("thin_ice_loop", Vector3.INF if pid == ctx.my_id else ab.feet(pid), 0.8)
	ab.sound("ice_slide_on", Vector3.INF if pid == ctx.my_id else ab.feet(pid), 0.9)
	_mesh.visible_instance_count = maxi(_mesh.visible_instance_count, MESH_FROM)
	if pid == ctx.my_id:
		_get_on()

func stop(pid: int) -> void:
	var r: Rider = riders.get(pid)
	if r == null:
		return
	for i: int in TIP:
		_mesh.set_instance_custom_data(r.slot * TIP + i, Color(-999, -999, 0, 0))
	riders.erase(pid)
	ab.loop_end(r.loop)
	if r.jet:
		ab.looks.jet_back(r.jet)
	if r.lamp and r.lamp.turn == r.turn:
		r.lamp.born = ab.vfx.clock
		r.lamp.life = 0.3
	var q: PView = ctx.players.get(pid)
	if q:
		q.ride = false
		q.bank = 0.0

func _on_ice(e: Dictionary) -> void:
	var pid: int = int(e.get("pid", 0))
	match str(e.get("a", "")):
		"start":
			if pid != ctx.my_id or not riders.has(pid):
				start(pid, float(e.get("dur", 7.0)), float(e.get("stay", 0.0)))
		"end":
			if pid == ctx.my_id and me:
				_get_off(0.0, false)
			stop(pid)
		"now":
			for s: Dictionary in e.get("strips", []):
				var r := Rider.new()
				r.pid = int(s.get("pid", 0))
				r.stay = float(s.get("stay", 0.0))
				for q: Array in s.get("q", []):
					var to: Vector3 = (q[0] as Vector3) - Vector3.UP * 0.05
					if r.last.is_finite() and r.last.distance_to(to) < 3.0:
						var way: Vector3 = to - r.last
						_lay(r, to, r.yaw + wrapf(atan2(-way.x, -way.z) - r.yaw, -PI, PI), 0.0, float(q[1]))
					r.last = to

# ---- riding myself ----
func _get_on() -> void:
	var p = ctx.player
	var m: Mover = p.mover
	var flat := Vector2(m.vel.x, m.vel.z)
	me = IceRules.new_ride(m.pos + Vector3.UP * 0.12, atan2(-flat.x, -flat.y) if flat.length() > 3.0 else m.yaw, flat.length())
	m.end_slide()
	m.air_jumps_left = 0
	_from = m.pos
	ab.moves.start(SpellMoves.RIDE)
	p.rig.fov += 8.0 * float(ctx.setting("shake"))

func _get_off(up: float, tell: bool) -> void:
	if me == null:
		return
	var m: Mover = ctx.player.mover
	var cs: float = cos(me.slope)
	m.vel = Vector3(-sin(me.yaw) * me.v * cs, up, -cos(me.yaw) * me.v * cs)
	m.on_ground = false
	m.fall_top = m.pos.y
	m.air_jumps_left = int(ctx.stats.value("extra_jumps", 0.0)) if ctx.stats else 0
	me = null
	_off_t = ab.clock
	ab.moves.mode = SpellMoves.NONE
	ctx.player.rig.fov_add = 0.0
	if tell:
		ctx.send({"t": "ice", "off": true})
	ab.sound("thin_ice_end")
	stop(ctx.my_id)

func _drive(dt: float, side: float, fwd: float, can: bool) -> bool:
	if me == null:
		return false
	if fwd < -9.0: # a Blip carried me away
		_get_off(0.0, true)
		return false
	var m: Mover = ctx.player.mover
	var r: Rider = riders.get(ctx.my_id)
	if r == null or m.pos.distance_to(_from) > 2.2 or m.down:
		_get_off(0.0, true)
		return false
	if can and m._jump_buf > 0.0:
		m._jump_buf = 0.0
		_get_off(float(Data.t("movement")["jump"].get("up", Data.t("movement")["body"]["jump"])) * 0.95 + clampf(sin(me.slope) * me.v * 0.5, -3.0, 3.5), true)
		m.jumped.emit(false)
		return false
	if r.t > r.secs:
		_get_off(0.0, true)
		return false
	_side = side if can else 0.0
	me.pos = m.pos
	IceRules.step(ctx.grid, me, dt, m.yaw, ctx.player.pitch, _side, can and fwd < 0.0)
	m.pos = me.pos
	_from = m.pos
	m.vel = Vector3(-sin(me.yaw) * me.v * cos(me.slope), sin(me.slope) * me.v, -cos(me.yaw) * me.v * cos(me.slope))
	m.on_ground = false
	m.fall_top = m.pos.y
	m.sprint = false
	return true

## Somebody's ice is floor for everybody. My own does not catch me in the first moment after I jumped off it.
func floor_at(p: Vector3) -> float:
	var best: float = -INF
	var half: float = float(IceRules.cfg()["half"]) + 0.12 if not _near.is_empty() else 0.0
	for i: int in _near:
		var q: Vector3 = _pos[i]
		if q.y > p.y + 0.5 or q.y < best:
			continue
		if _who[i] == ctx.my_id and ab.clock - _off_t < 0.5 and _born[i] > _off_t - 0.4:
			continue
		var dx: float = q.x - p.x
		var dz: float = q.z - p.z
		if dx * dx + dz * dz < half * half:
			best = q.y + 0.03
	return best

# ---- for somebody who is carried along, guest_ride.gd ----
func spot(i: int) -> Vector3:
	return _pos[i]

func gone(i: int, pid: int) -> bool:
	return _who[i] != pid or ab.clock - _born[i] > _life + _stay[i]

## The next piece of the same ribbon, -1 = that was the newest.
func after(i: int, pid: int) -> int:
	for k: int in range(1, RIDERS + 1): # others lay theirs in between
		var j: int = (i + k) % PIECES
		if _who[j] == pid and _born[j] >= _born[i] and ab.clock - _born[j] < _life + _stay[j]:
			return j
	return -1

func nearest(pid: int, to: Vector3) -> int:
	var best: int = -1
	var least: float = 9.0
	for i: int in mini(PIECES, maxi(0, _mesh.visible_instance_count - MESH_FROM)):
		if _who[i] == pid and ab.clock - _born[i] < _life + _stay[i]:
			var d: float = _pos[i].distance_squared_to(to)
			if d < least:
				least = d
				best = i
	return best

func _look_near() -> void:
	_near.clear()
	if ab.clock - _any_t > _life + _most or me != null:
		return
	var p: Vector3 = ctx.player.pos
	for i: int in mini(PIECES, _mesh.visible_instance_count - MESH_FROM):
		if ab.clock - _born[i] < _life + _stay[i]:
			var d: Vector3 = _pos[i] - p
			if d.x * d.x + d.z * d.z < 4.0 and absf(d.y) < 3.0:
				_near.append(i)

## What the melting ribbon leaves: drops, a puddle under it, a hiss now and then.
func _drip() -> void:
	var v: SpellVfx = ab.vfx
	for guard: int in 40:
		if _wet == _next or ab.clock - _born[_wet] < _life + _stay[_wet]:
			return
		var at: Vector3 = _pos[_wet]
		if _born[_wet] > 0.0 and v.near(at, 30.0):
			v.whose(_who[_wet] == ctx.my_id)
			var floor_y: float = ctx.grid.floor_at(at + Vector3.UP * 0.3)
			for i: int in v.count(2.0):
				v.chip(at + Vector3(randf_range(-0.9, 0.9), -0.1, randf_range(-0.9, 0.9)), Vector3(0, -0.5, 0), randf_range(0.03, 0.06), Color("8fd3f2"), randf_range(0.6, 1.2), floor_y, 1.2, 0.0)
			if _wet % 4 == 0 and at.y - floor_y < 6.0:
				v.mark(SpellVfx.Mark.SPLAT, SpellVfx.Pal8.FROST, Vector3(at.x, floor_y, at.z), 1.3, 5.0, Vector3.UP, Color("4f9cc4"))
			if _wet % 16 == 0:
				ab.sound("ice_wall_melt", at, 0.45)
		_wet = (_wet + 1) % PIECES

func tick(dt: float) -> void:
	for pid: int in riders:
		var n: int = riders.size()
		_follow(riders[pid], dt)
		if riders.size() != n: # it ended: the rest next frame
			break
	_look_near()
	if me:
		var rig = ctx.player.rig
		rig.roll = lerpf(rig.roll, -clampf(me.turn * 0.035, -0.11, 0.11) * float(ctx.setting("shake")), SpellSchool.damp(10.0, dt))
		rig.fov_add = move_toward(rig.fov_add, 7.0, dt * 30.0)
		ctx.player.mover.step_off = 0.0
	_drip()
	if ab.clock - _any_t > _life + _most + MELT + 0.5 and riders.is_empty() and _mesh.visible_instance_count > 0:
		_mesh.visible_instance_count = 0
		_spikes.clear()
		_posts.clear()
		_next = 0
		_wet = 0
		_most = 0.0

func reset() -> void:
	if me:
		_get_off(0.0, false)
	for pid: int in riders.keys():
		stop(pid)
	_born.fill(-99.0)
	_mesh.visible_instance_count = 0
	_spikes.clear()
	_posts.clear()
	_next = 0
	_wet = 0
	_near.clear()
