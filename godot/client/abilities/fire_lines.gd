class_name FireLines
extends Node3D
## Everything that burns on floors, walls, door frames, tables and ceilings: standing flames close enough together to be one curtain, the bed of embers and the
## soot under them, sparks, smoke and the light. Fed by client/surfaces.gd from the sim's `surf` rows, so every machine, also one that joins late, shows
## the same fire. A line costs script time when it grows, nothing while it burns; sparks and lamps only near the camera.

const FLAMES := 1500
const LINES := 128
const DIE := 2.6                 # seconds in which a fire that ends by itself sinks down
const COOL := 7.0                # as in fire_soot.gdshader
const STEP := 0.27               # metres between two flames
const NONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -500, 0))

class Line:
	var id: int
	var tone: int = 0            # SpellVfx.Pal8
	var a: Vector3
	var b: Vector3
	var n: Vector3
	var r: float
	var born: float
	var end: float
	var wall: bool
	var clip := Rect2()
	var soot: int = -1
	var flames: PackedInt32Array = []
	var roots: PackedVector3Array = []
	var datas: PackedVector3Array = []    # height, width, born
	var leans: PackedVector3Array = []
	var grown: float = 0.0       # metres that have their flames
	var gate: String = ""

var ab: SpellCasting
var vfx: SpellVfx
var lines: Dictionary[int, Line] = {}
var _mesh := MultiMesh.new()
var _soot := MultiMesh.new()
var _free: PackedInt32Array = []
var _soot_end: PackedFloat32Array = []
var _soot_next: int = 0
var _gates: Dictionary = {}      # doorway -> how many lines light it
var _spit: float = 0.0
var _look: float = 0.0
var _lamps: Array = []           # [lamp, whose turn, place]

func setup(a: SpellCasting) -> void:
	ab = a
	vfx = a.vfx
	name = "FireLines"
	_many(_soot, BoxMesh.new(), LINES, vfx.material("fire_soot", -3))
	_soot.visible_instance_count = LINES
	_soot_end.resize(LINES)
	_many(_mesh, QuadMesh.new(), FLAMES, vfx.material("fire_tongue", 1))
	_mesh.visible_instance_count = 0
	for i: int in range(FLAMES - 1, -1, -1):
		_free.append(i)

func _many(mm: MultiMesh, mesh: Mesh, n: int, mat: Material) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = mm == _soot
	mm.mesh = mesh
	mm.instance_count = n
	for i: int in n:
		mm.set_instance_transform(i, NONE)
	mm.custom_aabb = AABB(Vector3.ONE * -512, Vector3.ONE * 1024)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

# ---- the sim ----
## A row of the kind fire or holy_fire, new or longer than before.
func put(e: Dictionary, holy: bool) -> void:
	var id: int = int(e["id"])
	var l: Line = lines.get(id)
	var ttl: float = float(e.get("ttl", -1.0))
	var end: float = INF if ttl < 0.0 else ab.clock + ttl
	var fresh: bool = l == null
	if fresh:
		l = Line.new()
		l.id = id
		l.born = ab.clock
		lines[id] = l
	var pos: Vector3 = e["pos"]
	l.wall = e.has("n")
	l.n = e.get("n", Vector3.UP)
	l.clip = e.get("clip", Rect2())
	var r: float = float(e.get("r", 1.0))
	var tone: int = SpellVfx.Pal8.HOLY if holy else SpellVfx.Pal8.FIRE
	var half: Vector3
	if l.wall:
		half = (e.get("way", Vector3.ZERO) as Vector3) * -0.5
	else:
		var yaw: float = float(e.get("yaw", 0.0))
		half = Vector3(-sin(yaw), 0.0, -cos(yaw)) * float(e.get("len", 0.0)) * 0.5
	var from: Vector3 = pos + half         # a line grows away from this end
	if not fresh and (r != l.r or tone != l.tone or from.distance_to(l.a) > 0.25 or (l.b - l.a).dot(pos - half - l.a) < 0.0):
		_clear(l)                          # another fire than before
	l.a = from
	l.b = pos - half
	l.r = r
	l.tone = tone
	if absf(l.end - end) > 0.12:
		l.end = end
		_again(l)
	_grow(l)
	_bed(l)
	if e.has("gate") and l.gate == "":
		_doorway(l, e["gate"])

## It is over: by itself (it has sunk already), or put out.
func end(id: int) -> void:
	var l: Line = lines.get(id)
	if l == null:
		return
	lines.erase(id)
	var early: bool = l.end > ab.clock + 0.35
	if early:
		l.end = ab.clock + 0.35
		_again(l)
		_bed(l)
		if vfx.near(l.a):
			var c := Color("8d8791")
			for i: int in mini(6, 1 + int(l.a.distance_to(l.b))):
				vfx.smoke(l.a.lerp(l.b, randf()) + l.n * 0.3 + Vector3.UP * 0.3, 0.6, c, 1.6, 1.3)
	_later.append([l.end + 0.1, l.flames])
	if l.gate != "":
		_gates[l.gate] = int(_gates.get(l.gate, 1)) - 1

var _later: Array = []           # [when, slots]

# ---- where the flames stand ----
static func _rnd(id: int, i: int) -> float:
	return fposmod(sin(float(id % 4093) * 12.9898 + i * 78.233) * 43758.5453, 1.0)

func _clear(l: Line) -> void:
	for i: int in l.flames:
		_give(i)
	l.flames.clear()
	l.roots.clear()
	l.datas.clear()
	l.leans.clear()
	l.grown = 0.0
	l.end = -1.0

func _give(i: int) -> void:
	_mesh.set_instance_transform(i, NONE)
	_free.append(i)

func _again(l: Line) -> void:
	for i: int in l.flames.size():
		_write(l, i)

func _write(l: Line, i: int) -> void:
	var fast: float = DIE if l.end - ab.clock > 0.5 else 0.35
	_mesh.set_instance_transform(l.flames[i], Transform3D(l.datas[i], l.leans[i], Vector3(minf(l.end, 1.0e7), fast, _rnd(l.id, i)), l.roots[i]))

func _flame(l: Line, at: Vector3, high: float, wide: float, lean: Vector3, delay: float, solid: float = 0.62) -> void:
	if _free.is_empty():
		return
	var slot: int = _free[-1]
	_free.remove_at(_free.size() - 1)
	l.flames.append(slot)
	l.roots.append(at)
	l.datas.append(Vector3(high, wide, ab.clock + delay))
	l.leans.append(lean)
	_mesh.visible_instance_count = maxi(_mesh.visible_instance_count, slot + 1)
	_mesh.set_instance_custom_data(slot, Color(l.tone, solid, 0, 0))
	_write(l, l.flames.size() - 1)

func _floor(at: Vector3, y: float) -> float:
	var grid: MapGrid = ab.ctx.grid
	if grid.node_at(at + Vector3.UP * 0.5) < 0:
		return y
	var g: float = grid.floor_at(at + Vector3.UP * 0.5, 0.3)
	return g if absf(g - y) < 1.2 else y

func _grow(l: Line) -> void:
	var thin: float = STEP / clampf(vfx._quality, 0.55, 1.1)
	var len: float = l.a.distance_to(l.b)
	if not l.wall and len < 0.01:
		if l.grown == 0.0:
			_round(l, thin)
			l.grown = 0.01
		return
	if len < 0.05 and l.grown == 0.0: # one spot on a wall so far
		_spot(l, l.a, Vector3.ZERO, 0)
		l.grown = 0.02
		return
	var way: Vector3 = (l.b - l.a) / maxf(len, 0.001)
	var from: int = ceili(l.grown / thin)
	var to: int = floori(len / thin)
	for i: int in range(from, to + 1):
		_spot(l, l.a + way * (i * thin), way, i)
	l.grown = maxf(l.grown, (to + 1) * thin)

func _spot(l: Line, at: Vector3, way: Vector3, i: int) -> void:
	var u: float = _rnd(l.id, i)
	var v: float = _rnd(l.id, i + 500)
	var late: float = 0.05 * v
	if l.wall:
		at += way * (u - 0.5) * 0.2
		if l.n.y < -0.7: # under a ceiling: it licks along it
			var side := Vector3(cos(TAU * v), 0.0, sin(TAU * v))
			_flame(l, at + l.n * 0.20, 0.42 + 0.2 * u, 0.9, side * 0.75, late, 0.5)
			_flame(l, at + l.n * 0.38, 0.40, 0.8, -side * 0.6, late, 0.5)
			return
		var flat: bool = absf(way.y) < 0.6
		var side: Vector3 = l.n.cross(Vector3.UP).normalized() * (v - 0.5) * (0.12 if flat else 0.3)
		_flame(l, at + l.n * (0.10 + 0.08 * u) + side + Vector3.DOWN * 0.12, (0.95 if flat else 0.8) + 0.35 * v, 0.62 + 0.3 * u, l.n * 0.10, late)
		if i % 2 == 0:
			_flame(l, at + l.n * 0.24 - side + Vector3.DOWN * 0.16, 0.5 + 0.25 * u, 0.6, l.n * 0.25 - side, late, 0.5)
		return
	var across := Vector3(-way.z, 0.0, way.x)
	var p: Vector3 = at + across * (u - 0.5) * l.r * 0.5
	if not _on(l, p):
		return
	p.y = _floor(p, at.y)
	_flame(l, p, 1.18 + 0.42 * v, 0.82 + 0.35 * u, across * (u - 0.5) * 0.15, late)
	if i % 2 == 0: # smaller ones in front and behind: the wall has a thickness
		p = at + across * l.r * (0.55 if i % 4 == 0 else -0.55) * (0.7 + 0.5 * v)
		if _on(l, p):
			p.y = _floor(p, at.y)
			_flame(l, p, 0.55 + 0.35 * u, 0.7, across * (0.12 if i % 4 == 0 else -0.12), late, 0.5)

func _on(l: Line, p: Vector3) -> bool:
	return not l.clip.has_area() or l.clip.has_point(Vector2(p.x, p.z))

func _round(l: Line, thin: float) -> void:
	var n: int = clampi(roundi(l.r * l.r * PI * 0.62 / thin), 4, 44)
	for i: int in n:
		var k: float = sqrt((i + 0.5) / n)
		var ang: float = i * 2.39996 + _rnd(l.id, 1) * TAU
		var p: Vector3 = l.a + Vector3(cos(ang), 0.0, sin(ang)) * k * l.r * 0.92
		if _on(l, p):
			p.y = _floor(p, l.a.y)
			_flame(l, p, (1.15 - 0.5 * k) * (0.8 + 0.4 * _rnd(l.id, i + 60)), 0.85 + 0.2 * _rnd(l.id, i + 90), Vector3.ZERO, k * 0.18)

## The frame burns: low flames over the sill tell everybody that the way through is hot too.
func _doorway(l: Line, gate: Array) -> void:
	var a: Vector3 = gate[0]
	var b: Vector3 = gate[1]
	l.gate = "%d %d %d" % [roundi((a.x + b.x) * 2.0), roundi((a.y + b.y) * 2.0), roundi((a.z + b.z) * 2.0)]
	_gates[l.gate] = int(_gates.get(l.gate, 0)) + 1
	if _gates[l.gate] > 1:
		return
	var n: int = maxi(2, roundi(a.distance_to(b) / 0.34))
	for i: int in range(1, n):
		var p: Vector3 = a.lerp(b, float(i) / n)
		p.y = _floor(p, a.y)
		_flame(l, p, 0.34 + 0.22 * _rnd(l.id, i + 900), 0.62, Vector3.ZERO, 0.2 + 0.4 * _rnd(l.id, i + 950), 0.4)

func _bed(l: Line) -> void:
	if l.soot < 0:
		l.soot = _soot_next
		for i: int in LINES: # the first one that has cooled down
			var k: int = (_soot_next + i) % LINES
			if _soot_end[k] < ab.clock:
				l.soot = k
				break
		_soot_next = (l.soot + 1) % LINES
	var half: float = l.a.distance_to(l.b) * 0.5
	var along: Vector3 = (l.b - l.a) / (half * 2.0) if half > 0.02 else l.n.cross(Vector3.RIGHT if absf(l.n.x) < 0.9 else Vector3.BACK).normalized()
	var up: Vector3 = l.n
	if not l.wall and absf(along.y) > 0.02:
		up = along.cross(Vector3.UP).cross(along).normalized()
	var over: float = l.r + 1.35
	var b := Basis(along * (half + over) * 2.0, up * (1.1 if l.wall else 1.3), along.cross(up).normalized() * over * 2.0)
	_soot.set_instance_transform(l.soot, Transform3D(b, (l.a + l.b) * 0.5))
	_soot.set_instance_custom_data(l.soot, Color(l.born, minf(l.end, 1.0e7), l.r * (1.0 if l.wall else 0.9), half))
	_soot.set_instance_color(l.soot, Color(l.tone, 0, 0, 1))
	_soot_end[l.soot] = l.end + COOL

# ---- every frame ----
func tick(dt: float) -> void:
	var i: int = _later.size() - 1
	while i >= 0:
		if ab.clock > _later[i][0]:
			for slot: int in _later[i][1]:
				_give(slot)
			_later.remove_at(i)
		i -= 1
	if lines.is_empty():
		if _mesh.visible_instance_count > 0 and _later.is_empty():
			_mesh.visible_instance_count = 0
		if not _lamps.is_empty():
			_dim(0)
		return
	_sparks(dt)
	_look -= dt
	if _look <= 0.0:
		_look = 0.2
		_light()

## Sparks and smoke rise from flames near the camera, a fixed number per second however much burns.
func _sparks(dt: float) -> void:
	var keys: Array = lines.keys()
	_spit += dt * minf(46.0, _mesh.visible_instance_count * 0.45) * vfx._quality
	while _spit > 1.0:
		_spit -= 1.0
		var l: Line = lines[keys[randi() % keys.size()]]
		if l.flames.is_empty() or l.end - ab.clock < 0.4 or not vfx.near(l.a, 32.0):
			continue
		var k: int = randi() % l.flames.size()
		var h: float = l.datas[k].x
		var at: Vector3 = l.roots[k] + Vector3.UP * h * randf_range(0.3, 0.9)
		var out: Vector3 = l.n * 0.5 if l.wall else Vector3.ZERO
		if randf() < 0.80:
			vfx.bit(SpellVfx.SPARK, l.tone, at, out + Vector3(randf_range(-0.6, 0.6), randf_range(1.2, 3.0), randf_range(-0.6, 0.6)), 0.026, 0.012, randf_range(0.6, 1.3), 0.6, 0.6, 2.6, Color.WHITE, 0.3)
		elif not l.wall or l.n.y > -0.7:
			vfx.bit(SpellVfx.SMOKE, 0, at + Vector3.UP * h * 0.5, out + Vector3(0, 1.3, 0), 0.22, 0.75, randf_range(1.2, 2.0), 0.35, 0.8, 1.0, Color(0.085, 0.06, 0.075, 0.30), 1.0)

## One or two real lamps, at the fire nearest to me.
func _light() -> void:
	var want: int = 1 if vfx._lamps.size() < 4 else (2 if vfx._lamps.size() < 6 else 3)
	if vfx._lamps.size() < 2:
		want = 0
	var eye: Vector3 = ab.ctx.camera.global_position
	var spots: Array = []
	for l: Line in lines.values():
		if l.end - ab.clock < 1.0:
			continue
		var len: float = l.a.distance_to(l.b)
		for i: int in maxi(1, ceili(len / 3.0)):
			var p: Vector3 = l.a.lerp(l.b, (i + 0.5) / maxi(1, ceili(len / 3.0))) + l.n * 0.7 + Vector3.UP * 0.4
			spots.append([p.distance_squared_to(eye), p, l.tone])
	spots.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var used: Array[Vector3] = []
	for s: Array in spots:
		if used.size() >= want or s[0] > 900.0:
			break
		if used.any(func(q: Vector3) -> bool: return q.distance_squared_to(s[1]) < 12.0):
			continue
		var k: int = used.size()
		used.append(s[1])
		if k < _lamps.size() and _lamps[k][0].turn == _lamps[k][1] and _lamps[k][0].life > 0.0:
			var node: OmniLight3D = _lamps[k][0].node
			node.position = node.position.lerp(s[1], 0.35) if node.position.distance_to(s[1]) < 4.0 else s[1]
			continue
		vfx.whose(true)
		var lamp: SpellVfx.Lamp = vfx.lamp(s[1], s[2], 1.5, 6.5, INF, 0.5)
		if lamp == null:
			used.pop_back()
			break
		lamp.flick = 0.16
		if k < _lamps.size():
			_lamps[k] = [lamp, lamp.turn]
		else:
			_lamps.append([lamp, lamp.turn])
	_dim(used.size())

func _dim(keep: int) -> void:
	while _lamps.size() > keep:
		var q: Array = _lamps.pop_back()
		if q[0].turn == q[1]:
			vfx.lamp_off(q[0])

func reset() -> void:
	_dim(0)
	for l: Line in lines.values():
		_clear(l)
	lines.clear()
	for q: Array in _later:
		for slot: int in q[1]:
			_give(slot)
	_later.clear()
	_gates.clear()
	_mesh.visible_instance_count = 0
	for i: int in LINES:
		_soot.set_instance_transform(i, NONE)
		_soot_end[i] = -1.0
