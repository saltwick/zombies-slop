extends Toy
## Wonder guns: the Fart Cannon's cloud, Ice Cold Take's crystals, the Ego Deflator's squeeze, the Hole in a Can and the B Gun's swarms.
## My own shots show at once (`wonder_local`), the server's word then only names the field. Reheater, goose and plunger go off through fx.

const LIME := Color("a1ef32")
const PINK := Color("ff4099")
const ICE := Color("7feaff")
const VIOLET := Color("ab58ff")
const ECHO := 1.2                  # seconds in which the server's word about my own shot is old news

class Cloud:
	var mesh: MeshInstance3D
	var t: float = 9.0

class Ice:
	var mesh: MeshInstance3D
	var t: float = 9.0

class Squeeze:
	var root: Node3D
	var t: float = 9.0
	var r: float = 3.0
	var hoops: Array[MeshInstance3D] = []

class Hole:
	var root: Node3D
	var ball: MeshInstance3D
	var disc: MeshInstance3D
	var on: bool = false
	var f: int = -1
	var t: float = 0.0
	var dur: float = 4.0
	var r: float = 7.0
	var snd: int = -1
	var pull: float = 0.0
	var ringed: float = 0.5
	var mine: bool = false

class Swarm:
	var haze: MeshInstance3D
	var mesh: MeshInstance3D
	var on: bool = false
	var f: int = -1
	var p: Vector3
	var goal: int = -1
	var t: float = 0.0
	var left: float = 0.0
	var hum: float = 0.0
	var mine: bool = false

var _clouds: Array[Cloud] = []
var _ice: Array[Ice] = []
var _squeezes: Array[Squeeze] = []
var _holes: Array[Hole] = []
var _swarms: Array[Swarm] = []
var _gas: ShaderMaterial
var _cloud_mesh: ArrayMesh
var _ice_mesh: ArrayMesh
var _bee_mesh: ArrayMesh
var _veil := QuadMesh.new()
var _honey := ShaderMaterial.new()
var _hole_mats: Array[ShaderMaterial] = []
var _shown: Dictionary = {}        # fx -> how many of my own shots are already on screen
var _shown_t: Dictionary = {}
var _speed: float = 11.0

func ready_up() -> void:
	_speed = float((Data.t("wonder")["bees"] as Dictionary)["speed"])
	_gas = PuffMesh.material(Color("4f9a1e"), Color("d4ff62"), 0.6, Color(0.35, 0.42, 0.12, 0.7))
	_cloud_mesh = PuffMesh.build(44)
	_ice_mesh = WonderMeshes.crystals()
	_bee_mesh = WonderMeshes.bees(56)
	_honey.shader = preload("res://client/toys/shaders/honey.gdshader")
	for part: float in [0.0, 1.0]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://client/toys/shaders/hole.gdshader")
		m.set_shader_parameter("part", part)
		_hole_mats.append(m)
	ctx.on("g", _state)
	ctx.on("wonder", _on_wonder)
	ctx.on("wonder_local", _on_local)
	ctx.on("swarm", _on_swarm)

func reset() -> void:
	for h: Hole in _holes:
		_close(h)
	for s: Swarm in _swarms:
		s.on = false
		s.mesh.visible = false
	for c: Cloud in _clouds:
		c.t = 9.0
		c.mesh.visible = false
	for i: Ice in _ice:
		i.t = 9.0
		i.mesh.visible = false
	for q: Squeeze in _squeezes:
		q.t = 9.0
		q.root.visible = false
	_shown.clear()

func _show(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	add_child(m)
	return m

# ---- who fired ----
## {fx, pos, r, dir?}: my own shot went off here.
func _on_local(e: Dictionary) -> void:
	var fx: String = str(e.get("fx", ""))
	_shown[fx] = int(_shown.get(fx, 0)) + 1
	_shown_t[fx] = ctx.time
	_play(fx, e, true)

# Keep predicted shots until their echo. Named fields belong to the host.
func _state(g: Dictionary) -> void:
	var live: Dictionary = {}
	for e: Dictionary in g.get("fields", []):
		live[e["f"]] = e
	for h: Hole in _holes:
		if h.on and h.f >= 0:
			if live.has(h.f):
				h.dur = h.t + float(live[h.f]["dur"])
				live.erase(h.f)
			else:
				_close(h)
	for s: Swarm in _swarms:
		if s.on and s.f >= 0:
			if live.has(s.f):
				var e: Dictionary = live[s.f]
				_on_swarm({"f": s.f, "id": e["target"], "pos": e["pos"], "dur": e["dur"]})
				live.erase(s.f)
			else:
				s.on = false
				s.mesh.visible = false
	for e: Dictionary in live.values():
		_play(e["fx"], e, toys.mine(e["pid"]))

func _on_wonder(e: Dictionary) -> void:
	var fx: String = str(e.get("fx", ""))
	var own: bool = toys.mine(int(e.get("pid", -1)))
	if own and int(_shown.get(fx, 0)) > 0 and ctx.time - float(_shown_t.get(fx, -9.0)) < ECHO:
		_shown[fx] = int(_shown[fx]) - 1
		_name_field(fx, e)
		return
	if own:
		_shown[fx] = 0
	_play(fx, e, own)

## The oldest nameless field of mine is the one the server talks about.
func _name_field(fx: String, e: Dictionary) -> void:
	for h: Hole in _holes:
		if fx == "hole" and h.on and h.mine and h.f < 0:
			h.f = int(e.get("f", 0))
			h.dur = h.t + float(e.get("dur", h.dur))
			h.r = float(e.get("r", h.r))
			return
	for s: Swarm in _swarms:
		if fx == "bees" and s.on and s.mine and s.f < 0:
			s.f = int(e.get("f", 0))
			s.left = float(e.get("dur", s.left))
			return

func _play(fx: String, e: Dictionary, own: bool) -> void:
	var p: Vector3 = e["pos"]
	var r: float = float(e.get("r", 4.0))
	match fx:
		"gust": _gust(p, r, e.get("dir", Vector3.FORWARD), own)
		"freeze": _freeze(p, r)
		"shrink": _shrink(p, r)
		"hole": _open(p, r, e, own)
		"bees": _hive(p, e, own)

# ---- one-shots ----
func _gust(p: Vector3, r: float, dir: Vector3, own: bool) -> void:
	var c: Cloud = null
	for q: Cloud in _clouds:
		if q.t > 1.2:
			c = q
	if c == null:
		if _clouds.size() >= 4:
			return
		c = Cloud.new()
		c.mesh = _show(_cloud_mesh, _gas)
		c.mesh.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
		_clouds.append(c)
	c.t = 0.0
	var free: float = minf(r, ctx.grid.ray(p, dir, r) if ctx.grid else r)
	var from: Vector3 = p + dir * 0.9 - Vector3(0, 0.25, 0)
	var way: Vector3 = dir * maxf(1.5, free * 0.72) - Vector3(0, 0.3, 0)
	c.mesh.position = p
	c.mesh.visible = true
	for row: Array in [[&"born", ctx.time], [&"cut", ctx.time + 0.2], [&"now", ctx.time], [&"from", from], [&"way", way], [&"late", way], [&"shape", Vector4(0.12, 0.42 * free * 0.5 + 0.5, 0.72, 0.8)]]:
		c.mesh.set_instance_shader_parameter(row[0], row[1])
	for i: int in 3:
		var at: Vector3 = p + dir * (1.4 + i * free * 0.24)
		at.y = toys.floor_under(at) + 0.08
		toys.fx(&"ring", [at, 0.9 + i * 0.75, LIME, 0.32 + 0.1 * i])
	for i: int in 2:
		toys.fx(&"hoop", [from + dir * (0.8 + 1.1 * i), way * (0.75 - 0.25 * i), minf(3.6, 1.5 + free * 0.2) * (1.0 - 0.3 * i), LIME, 0.55 + 0.1 * i])
	toys.shake(p, 0.5 if own else 0.25, 14.0)

func _freeze(p: Vector3, r: float) -> void:
	var c: Ice = null
	for q: Ice in _ice:
		if q.t > 2.0:
			c = q
	if c == null:
		if _ice.size() >= 6:
			c = _ice.reduce(func(a: Ice, b: Ice) -> Ice: return a if a.t > b.t else b)
		else:
			c = Ice.new()
			var m := ShaderMaterial.new()
			m.shader = preload("res://client/toys/shaders/ice_burst.gdshader")
			c.mesh = _show(_ice_mesh, m if _ice.is_empty() else _ice[0].mesh.material_override)
			_ice.append(c)
	c.t = 0.0
	var ground: float = toys.floor_under(p)
	c.mesh.position = Vector3(p.x, ground, p.z)
	c.mesh.rotation.y = randf() * TAU
	c.mesh.scale = Vector3(r * 0.62, 1.0, r * 0.62)
	c.mesh.visible = p.y - ground < 3.0
	c.mesh.set_instance_shader_parameter(&"age", 0.0)
	var foot := Vector3(p.x, ground + 0.06, p.z)
	toys.fx(&"flare", [p, ICE, r * 0.42])
	toys.fx(&"shine", [p + Vector3.UP, ICE, 7.0, r * 3.0, 0.6])
	toys.fx(&"shockwave", [foot, r * 1.1, ICE, 0.5])
	toys.fx(&"ring", [p, r * 0.9, Color("c9fbff"), 0.4]) # at the height it went off, that one shows over their heads
	toys.fx(&"rubble", [p, r * 0.8, Color("a9f0ff"), 9])
	toys.fx(&"dust", [foot + Vector3.UP * 0.2, Color("cfeeff"), 5, r * 0.55, 0.4, 0.7])
	toys.fx(&"sparks", [p, Color("dffcff"), 14])
	toys.fx(&"scorch", [foot, r * 0.7, ICE, 2.6, false])
	toys.sound("iceCrack", p, 0.8)
	toys.shake(p, 0.2, 14.0)

## Everything gets smaller, so the picture does too: hoops run inwards and vanish in a squeak.
func _shrink(p: Vector3, r: float) -> void:
	var c: Squeeze = null
	for q: Squeeze in _squeezes:
		if q.t > 0.6:
			c = q
	if c == null:
		if _squeezes.size() >= 5:
			return
		c = Squeeze.new()
		c.root = Node3D.new()
		add_child(c.root)
		var hoop := TorusMesh.new()
		hoop.inner_radius = 0.955
		hoop.outer_radius = 1.0
		hoop.rings = 28
		hoop.ring_segments = 5
		for i: int in 3:
			var m := MeshInstance3D.new()
			m.mesh = hoop
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = [PINK, Color("ffd0ea"), Color("d06ab0")][i]
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.root.add_child(m)
			c.hoops.append(m)
		_squeezes.append(c)
	c.t = 0.0
	c.r = r
	c.root.position = p + Vector3(0, 0.1, 0)
	c.root.visible = true
	toys.fx(&"implode", [p, r, PINK, 0.34])
	toys.fx(&"ring", [Vector3(p.x, toys.floor_under(p) + 0.05, p.z), r, PINK, 0.4])
	toys.fx(&"shine", [p + Vector3.UP * 0.5, PINK, 6.0, r * 3.0, 0.45])

# ---- the hole ----
func _open(p: Vector3, r: float, e: Dictionary, own: bool) -> void:
	var h: Hole = null
	for q: Hole in _holes:
		if not q.on:
			h = q
	if h == null:
		h = Hole.new()
		h.root = Node3D.new()
		add_child(h.root)
		var ball := SphereMesh.new()
		ball.radial_segments = 20
		ball.rings = 10
		h.ball = MeshInstance3D.new()
		h.ball.mesh = ball
		h.ball.material_override = _hole_mats[0]
		var plane := PlaneMesh.new()
		plane.size = Vector2(2, 2)
		h.disc = MeshInstance3D.new()
		h.disc.mesh = plane
		h.disc.material_override = _hole_mats[1]
		for m: MeshInstance3D in [h.ball, h.disc]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			h.root.add_child(m)
		_holes.append(h)
	h.on = true
	h.mine = own
	h.f = int(e.get("f", -1))
	h.t = 0.0
	h.dur = float(e.get("dur", float((Data.t("wonder")["hole"] as Dictionary)["secs"])))
	h.r = r
	h.pull = 0.0
	h.root.position = Vector3(p.x, maxf(p.y, toys.floor_under(p) + 1.1), p.z)
	h.root.visible = true
	h.snd = toys.loop("surface_hole", h.root.position, 1.2)
	if e.has("target"):
		h.t = maxf(0.0, float(Data.row("wonder", "hole")["secs"]) - h.dur)
		h.dur += h.t
		return
	toys.fx(&"flare", [h.root.position, VIOLET, 1.5])
	toys.fx(&"shine", [h.root.position, VIOLET, 7.0, 13.0, 0.5])
	toys.fx(&"implode", [h.root.position, minf(r * 0.8, 5.0), VIOLET, 0.45, 20])
	toys.shake(p, 0.4, 20.0)

func _close(h: Hole) -> void:
	h.on = false
	h.root.visible = false
	h.snd = toys.loop_end(h.snd)

# ---- the bees ----
func _hive(p: Vector3, e: Dictionary, own: bool) -> void:
	var s: Swarm = null
	for q: Swarm in _swarms:
		if not q.on:
			s = q
	if s == null:
		if _swarms.size() >= 16:
			return
		s = Swarm.new()
		if _swarms.is_empty():
			var m := ShaderMaterial.new()
			m.shader = preload("res://client/toys/shaders/bees.gdshader")
			s.mesh = _show(_bee_mesh, m)
		else:
			s.mesh = _show(_bee_mesh, _swarms[0].mesh.material_override)
		s.mesh.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
		s.haze = _show(_veil, _honey)
		s.haze.reparent(s.mesh, false)
		s.haze.visible = true
		_swarms.append(s)
	s.on = true
	s.mine = own
	s.f = int(e.get("f", -1))
	s.p = p
	s.goal = int(e.get("target", -1))
	s.t = 0.0
	s.hum = 0.0
	s.left = float(e.get("dur", float((Data.t("wonder")["bees"] as Dictionary)["secs"])))
	s.mesh.visible = true
	if e.has("target"):
		return
	toys.fx(&"burst", [p, Color("ffbe21"), 14, 5.0, 0.1])
	toys.fx(&"flare", [p, Color("ffbe21"), 0.7])
	toys.fx(&"dust", [p, Color("ffd35e"), 4, 0.5, 0.24, 0.5]) # honey and pollen

func _on_swarm(e: Dictionary) -> void:
	for s: Swarm in _swarms:
		if s.on and s.f == int(e.get("f", -2)):
			s.goal = int(e.get("id", -1))
			s.left = float(e.get("dur", s.left))
			if s.p.distance_squared_to(e["pos"]) > 6.0:
				s.p = e["pos"]
			return

# ---- every frame ----
func tick(dt: float) -> void:
	for c: Cloud in _clouds:
		if c.t < 1.2:
			c.t += dt
			c.mesh.set_instance_shader_parameter(&"now", ctx.time)
			if c.t >= 1.1:
				c.mesh.visible = false
	for c: Ice in _ice:
		if c.t < 2.0:
			c.t += dt
			c.mesh.set_instance_shader_parameter(&"age", c.t)
			if c.t >= 1.95:
				c.mesh.visible = false
	for c: Squeeze in _squeezes:
		if c.t < 0.6:
			c.t += dt
			for i: int in 3:
				var k: float = clampf((c.t - i * 0.07) / 0.34, 0.0, 1.0)
				var s: float = minf(1.5, c.r * 0.5) * (1.0 - k * k)
				c.hoops[i].visible = k > 0.0 and k < 1.0
				c.hoops[i].transform = Transform3D(Basis.from_euler(Vector3(0.5 * i + c.t * 5.0, i * 2.1, 0.4 * i)).scaled(Vector3.ONE * maxf(0.02, s)), Vector3.ZERO)
			c.root.visible = c.t < 0.55
	for h: Hole in _holes:
		if h.on:
			_swallow(h, dt)
	for s: Swarm in _swarms:
		if s.on:
			_buzz(s, dt)

func _swallow(h: Hole, dt: float) -> void:
	h.t += dt
	var end: float = clampf((h.t - h.dur) / 0.28, 0.0, 1.0)
	if end >= 1.0:
		toys.fx(&"explosion", [h.root.position, 3.2, VIOLET, 0.7, {"soot": false, "chunks": 5}])
		toys.sound("hole", h.root.position, 0.5, 1.7)
		_close(h)
		return
	var k: float = pop(h.t / 0.3) * (1.0 - end * end)
	var beat: float = 1.0 + 0.05 * sin(h.t * 9.0)
	h.ball.scale = Vector3.ONE * maxf(0.01, 1.05 * k * beat)
	var to_eye: Vector3 = (toys.eye_of(ctx.my_id) - h.root.position) * Vector3(1, 0, 1) # leans towards whoever looks, so it is never seen edge on
	var lean := Basis(to_eye.normalized().cross(Vector3.DOWN), 0.5 + 0.1 * sin(h.t * 1.7)) if to_eye.length_squared() > 0.01 else Basis.IDENTITY
	h.disc.transform = Transform3D((lean * Basis(Vector3.UP, h.t * 0.6)).scaled(Vector3.ONE * maxf(0.01, minf(3.1, h.r * 0.45) * k)), Vector3.ZERO)
	h.pull -= dt
	if h.pull <= 0.0: # things fall in
		h.pull = 0.07
		var a: float = randf() * TAU
		var from: Vector3 = h.root.position + Vector3(cos(a), randf_range(-0.3, 0.5), sin(a)) * h.r * randf_range(0.4, 0.8)
		var side: Vector3 = Vector3(-sin(a), 0, cos(a)) * 0.6
		if from.distance_squared_to(toys.eye_of(ctx.my_id)) > 12.0: # not across my nose
			toys.fx(&"tracer", [from, from.lerp(h.root.position, 0.4) + side, Color("d9b3ff"), 0.2])
		h.ringed -= 0.07
		if h.ringed <= 0.0:
			h.ringed = 0.42
			toys.fx(&"pull", [h.root.position - Vector3(0, 0.75, 0), h.r * 0.6, VIOLET, 0.6])

func _buzz(s: Swarm, dt: float) -> void:
	s.t += dt
	s.left -= dt
	if s.left <= 0.0:
		var k: float = 1.0 + s.left / 0.35
		if k <= 0.0:
			s.on = false
			s.mesh.visible = false
			return
		s.mesh.set_instance_shader_parameter(&"alive", k)
	else:
		s.mesh.set_instance_shader_parameter(&"alive", minf(1.0, s.t * 5.0))
	var z: ZView = ctx.zombies.get(s.goal)
	var close: float = 0.0
	if z:
		var goal: Vector3 = z.pos + Vector3(0, z.height * 0.6, 0)
		var way: Vector3 = goal - s.p
		var d: float = way.length()
		s.p += way / maxf(d, 0.001) * minf(d, _speed * dt)
		close = 1.0 if d < 1.2 else 0.0
	s.mesh.position = s.p + Vector3(0, 0.12 * sin(s.t * 3.0), 0)
	s.mesh.set_instance_shader_parameter(&"busy", close)
	var reach: float = lerpf(0.3, 1.35, smooth(s.t * 3.0))
	s.mesh.set_instance_shader_parameter(&"size", reach)
	s.haze.scale = Vector3.ONE * (3.1 - 0.65 * close) * reach * clampf(1.0 + s.left / 0.35, 0.01, 1.0)
	s.hum -= dt
	if s.hum <= 0.0:
		s.hum = randf_range(0.5, 0.8)
		toys.sound("beeswarm", s.p, 0.6, randf_range(0.92, 1.12))
