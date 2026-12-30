extends Toy
## Gary, Sky Manatee. Comes down from behind you, off to one side, waters the whole street from left to right and leaves the way he came: up.
## A room with a low ceiling gets a smaller Gary. The jet is where the server's sweep is.

const LEAVE := 0.9
const WATER := Color("8fdcff")
const MANY := 3

class Visit:
	var id: int
	var hat: Node3D
	var node: ToyActor
	var jet: MeshInstance3D
	var on: bool = false
	var t: float = 0.0
	var duration: float
	var eye: Vector3
	var yaw: float
	var dir: float
	var size: float
	var home: Vector3
	var from: Vector3
	var splash: float = 0.0
	var ray: float = 0.0
	var free: float = 14.0
	var snd: int = -1
	var reach: float = 14.0

var _v: Array[Visit] = []
var _delay: float = 0.7
var _dur: float = 2.4
var _half: float = 0.95
var _range: float = 24.0
var _jet_mesh: ArrayMesh
var _jet_mat: ShaderMaterial

func ready_up() -> void:
	var row: Dictionary = Data.row("cards", "gary")
	_dur = float(row.get("dur", 2.4))
	_half = float(row.get("half", 0.95))
	_range = float(row.get("range", 24.0))
	_delay = float((Data.t("card_rules").get("gary", {}) as Dictionary).get("delay", 0.7))
	_jet_mesh = PuffMesh.build(36, true)
	_jet_mat = PuffMesh.material(Color("5acaff"), Color("f2feff"), 0.33)
	ctx.on("cfx", func(e: Dictionary) -> void:
		if str(e.get("a", "")) == "gary":
			_come(e)
		elif e.get("a") in ["clear", "end", "fuse"]:
			for v: Visit in _v:
				if v.on and v.id in e.ids:
					_end(v)
				elif v.on and e.get("a") == "fuse" and v.id == e.id:
					v.duration = v.t - _delay + float(e.s)
					_wear(v, e.wear))

func _wear(v: Visit, id: String) -> void:
	if v.hat:
		v.hat.queue_free()
	v.hat = ToyModels.make("mothilda" if id == "moth" else id)
	v.node.add_child(v.hat)
	v.hat.position.y = 2.36
	v.hat.scale = Vector3.ONE * (2.0 if id == "bunny" else 0.72)

func reset() -> void:
	for v: Visit in _v:
		_end(v)

func _end(v: Visit) -> void:
	v.on = false
	if v.hat:
		v.hat.queue_free()
		v.hat = null
	v.node.visible = false
	v.jet.visible = false
	v.snd = toys.loop_end(v.snd)

func _make() -> Visit:
	var v := Visit.new()
	v.node = ToyActor.make("gary")
	v.jet = MeshInstance3D.new()
	v.jet.visible = false
	v.jet.mesh = _jet_mesh
	v.jet.material_override = _jet_mat
	v.jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.jet.custom_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	add_child(v.node)
	add_child(v.jet)
	_v.append(v)
	return v

func _come(e: Dictionary) -> void:
	var v: Visit = null
	for q: Visit in _v:
		if not q.on:
			v = q
	if v == null:
		v = _make() if _v.size() < MANY else _v[0]
	if v.on:
		_end(v)
	v.on = true
	v.id = int(e.get("id", -1))
	if e.get("wear", "") != "":
		_wear(v, e.wear)
	v.t = maxf(0.0, float(e.get("age", 0.0)))
	v.duration = maxf(0.01, float(e.get("dur", _dur)))
	v.eye = e["pos"]
	v.yaw = float(e.get("yaw", 0.0))
	v.dir = signf(float(e.get("dir", 1.0)))
	var room: float = float(e.get("c", v.eye.y + 9.0)) - v.eye.y
	v.size = clampf(room / 5.2, 0.34, 0.8)
	var f := Vector3(-sin(v.yaw), 0.0, -cos(v.yaw))
	var r := Vector3(cos(v.yaw), 0.0, -sin(v.yaw))
	v.home = v.eye + f * 7.5 + r * v.dir * 3.3 + Vector3(0, clampf(room - 2.0 * v.size, 0.9, 3.6), 0)
	if ctx.grid: # not inside a wall
		var way: Vector3 = v.home - v.eye
		var free: float = ctx.grid.ray(v.eye, way.normalized(), way.length() + 1.0)
		if free < way.length() + 1.0:
			v.home = v.eye + way.normalized() * maxf(1.6, free - 1.0)
	v.from = v.eye - f * 9.0 + r * v.dir * 2.5 + Vector3(0, minf(room + 3.0, 7.0), 0)
	v.from = e.get("origin", v.from)
	v.splash = 0.0
	v.node.visible = true
	v.node.play("swim", 1.0, true, 0.0)
	Toy.set_all(v.node.skin, &"fade", 1.0)
	v.jet.set_instance_shader_parameter(&"born", -1.0)

## Where the hose points at this moment, world angle. The server sweeps the same way.
func _sweep(v: Visit) -> float:
	var k: float = clampf((v.t - _delay) / v.duration, 0.0, 1.0)
	return v.yaw + v.dir * _half * (2.0 * k - 1.0)

func tick(dt: float) -> void:
	for v: Visit in _v:
		if v.on:
			_fly(v, dt)

func _fly(v: Visit, dt: float) -> void:
	var was: float = v.t
	v.t += dt
	var end: float = _delay + v.duration
	if v.t > end + LEAVE:
		_end(v)
		return
	var aim: float = _sweep(v)
	var come: float = smooth(v.t / _delay)
	var go: float = clampf((v.t - end) / LEAVE, 0.0, 1.0)
	var p: Vector3 = v.from.lerp(v.home, come) + Vector3(0, 0.22 * sin(v.t * 3.2), 0)
	p += Vector3(-sin(aim), 0, -cos(aim)) * (6.0 * go * go) + Vector3(0, 11.0 * go * go, 0)
	var wet: bool = v.t >= _delay and v.t < end
	# floats across the view and shows his good side; only the hose follows the sweep
	var side: float = v.yaw + PI + v.dir * 1.05
	var body: float = lerp_angle(side, aim + PI, 0.25 if go <= 0.0 else 0.25 + 0.75 * smooth(go * 2.0))
	var pitch: float = 0.16 if wet else -0.7 * go + 0.35 * (1.0 - come)
	var jolt: float = 0.03 * sin(v.t * 60.0) if wet else 0.0
	v.node.transform = Transform3D(Basis(Vector3.UP, body) * Basis(Vector3.RIGHT, pitch + jolt) * Basis(Vector3.BACK, 0.12 * sin(v.t * 2.1) + v.dir * 0.12) * Basis.from_scale(Vector3.ONE * v.size), p)
	if v.t > _delay * 0.6 and v.t < end:
		v.node.play("spray")
	elif v.t >= end:
		v.node.play("swim", 0.8)
	v.node.step(dt, ctx.camera)
	if go > 0.6:
		Toy.set_all(v.node.skin, &"fade", (1.0 - go) / 0.4)
	_water(v, was, wet, aim, dt)

func _water(v: Visit, was: float, wet: bool, aim: float, dt: float) -> void:
	var nozzle: Vector3 = v.node.at_bone("hose", Vector3(0, 0, 0.6))
	var d := Vector3(-sin(aim), -0.02, -cos(aim))
	if wet and not v.jet.visible:
		v.jet.visible = true
		v.jet.set_instance_shader_parameter(&"born", ctx.time - maxf(0.0, was - _delay))
		v.jet.set_instance_shader_parameter(&"cut", 1e6)
		v.snd = toys.loop("surface_water", nozzle, 1.6)
		toys.shake(v.eye, 0.2)
	if not wet and was < _delay + v.duration and v.t >= _delay + v.duration:
		v.jet.set_instance_shader_parameter(&"cut", ctx.time)
		v.snd = toys.loop_end(v.snd)
	if v.t > _delay + v.duration + 0.6:
		v.jet.visible = false
	if not v.jet.visible:
		return
	v.ray -= dt
	if v.ray <= 0.0:
		v.ray = 0.06
		v.free = minf(_range, ctx.grid.ray(v.eye, d, _range) if ctx.grid else _range)
	v.reach = lerpf(v.reach, v.free, damp(14.0, dt))
	var ground: Vector3 = v.eye + d * v.reach - Vector3(0, 1.3, 0)
	v.jet.set_instance_shader_parameter(&"now", ctx.time)
	v.jet.set_instance_shader_parameter(&"from", nozzle)
	v.jet.set_instance_shader_parameter(&"way", ground - nozzle)
	v.jet.set_instance_shader_parameter(&"late", (ground - nozzle).rotated(Vector3.UP, -v.dir * 0.13)) # the far end lags behind
	v.jet.set_instance_shader_parameter(&"shape", Vector4(0.38 * v.size, 1.02, 0.34, -0.6))
	toys.loop_at(v.snd, nozzle)
	v.splash -= dt
	if wet and v.splash <= 0.0:
		v.splash = 0.07
		var q: Vector3 = v.eye + d * randf_range(3.0, v.reach)
		q.y = v.eye.y - 1.55
		toys.fx(&"burst", [q + Vector3(0, 0.2, 0), WATER, 5, 4.0, 0.12])
		toys.fx(&"burst", [ground + Vector3(0, 0.3, 0), WATER, 9, 7.0, 0.17])
		toys.fx(&"dust", [ground + Vector3(0, 0.2, 0), Color("d5f1ff"), 2, 0.6, 0.45, 0.6])
		if randf() < 0.5:
			toys.fx(&"shockwave", [ground + Vector3(0, 0.05, 0), 2.6, WATER, 0.4])
