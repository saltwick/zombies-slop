class_name NoodleArms
extends Toy
## The arms themselves. Every arm is one bent tube on the graphics card plus a fist; the script only says where shoulder, elbow and fist are.

const POKE := {"out": 0.085, "hold": 0.135, "back": 0.3, "end": 0.42}
const CLAP := {"slam": 0.3, "out": 0.38, "hold": 0.47, "back": 0.78, "end": 0.98}
const GHOSTS_MATE := 2             # my own flurry is the one I look at
const GHOSTS := 6                  # extra arms of a flurry, per player
const TRAIL := 18                 # after-images on screen at most, everybody's together
const TRAIL_SECS := 0.17
const TIRED := 5.0                 # last seconds: the foam goes limp
const PAIR := [Color("ff7fb6"), Color("5fd8d0")]   # right, left

class Arm:
	var side: float
	var tube: MeshInstance3D
	var fist: Node3D
	var skin: Array[MeshInstance3D] = []
	var k: String = ""             # what it is doing: p b r, "" = resting, g = a ghost of the flurry
	var t: float = 0.0
	var to: Vector3
	var len: float = 1.0
	var e: float = 0.0             # 0 resting, 1 stretched
	var wind: float = 0.0
	var squash: float = 1.0
	var let_go: bool = false
	var life: float = 0.2
	var shown: bool = false
	var mark: Vector3 = Vector3.INF # where its last after-image is

class Pair:
	var pid: int
	var arms: Array[Arm] = []
	var ghosts: Array[Arm] = []
	var next: int = 0
	var ghost: int = 0
	var flail: float = 0.0
	var out: bool = false
	var left: float = 0.0
	var limp: float = 0.0
	var draw: float = 0.0
	var look: float = randf() * 0.05
	var owed: float = randf() * 0.03
	var joints: PackedVector3Array = []   # elbows right left, hands right left, in the body's space
	var now: PackedVector3Array = []      # the same, gliding

var _tube: ArrayMesh
var _bob: float = 0.0
var _trail: Array[Arm] = []
var _trail_at: int = 0
var _ghost: Array[ShaderMaterial] = []   # tube, fist

func ready_up() -> void:
	_tube = _tube_mesh()

## A straight tube of radius 1 from z 0 to 1. The shader bends it.
static func _tube_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 22
	var sides: int = 9
	for i: int in rings + 1:
		for j: int in sides + 1:
			var a: float = TAU * j / sides
			var n := Vector3(cos(a), sin(a), 0.0)
			st.set_normal(n)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(float(j) / sides, float(i) / rings))
			st.add_vertex(n + Vector3(0, 0, float(i) / rings))
	for i: int in rings:
		for j: int in sides:
			var a: int = i * (sides + 1) + j
			var b: int = a + sides + 1
			for k: int in [a, a + 1, b, b, a + 1, b + 1]:
				st.add_index(k)
	return st.commit()

func _arm(side: float, near: bool) -> Arm:
	var a := Arm.new()
	a.side = side
	a.tube = MeshInstance3D.new()
	a.tube.mesh = _tube
	a.tube.material_override = ToyModels.foam
	a.tube.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	a.tube.visible = false
	a.tube.set_instance_shader_parameter(&"dye", PAIR[0 if side > 0.0 else 1])
	add_child(a.tube)
	a.fist = ToyModels.make("fist" if side > 0.0 else "fist_l")
	a.fist.visible = false
	add_child(a.fist)
	a.skin = ToyModels.meshes(a.fist)
	if near:
		a.tube.set_instance_shader_parameter(&"near", 1.0)
		a.tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for m: MeshInstance3D in a.skin:
			m.set_instance_shader_parameter(&"near", 1.0)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return a

func pair(pairs: Dictionary[int, Pair], pid: int) -> Pair:
	if not pairs.has(pid):
		var p := Pair.new()
		p.pid = pid
		p.arms = [_arm(1.0, toys.mine(pid)), _arm(-1.0, toys.mine(pid))]
		pairs[pid] = p
	return pairs[pid]

# ---- after-images ----
## An arm on its way out or back leaves itself behind every hand's breadth, and that fades.
func _leave(a: Arm, size: float) -> void:
	var to: Vector3 = a.fist.position
	if a.k == "" or not a.mark.is_finite() or a.mark.distance_squared_to(to) > 36.0:
		a.mark = to
		return
	if a.mark.distance_squared_to(to) < 0.1 * maxf(1.0, a.len):
		return
	a.mark = to
	if _ghost.is_empty():
		_ghost = [ToyModels.material(preload("res://client/toys/shaders/ghost_noodle.gdshader")), ToyModels.material(preload("res://client/toys/shaders/ghost.gdshader"))]
	if _trail.size() < TRAIL:
		var g := Arm.new()
		g.tube = MeshInstance3D.new()
		g.tube.mesh = _tube
		g.tube.material_override = _ghost[0]
		g.tube.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
		add_child(g.tube)
		g.fist = ToyModels.make("fist")
		add_child(g.fist)
		g.skin = ToyModels.meshes(g.fist)
		for m: MeshInstance3D in g.skin:
			m.material_override = _ghost[1]
		for m: MeshInstance3D in g.skin + [g.tube]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trail.append(g)
		_trail_at = _trail.size() - 1
	var g: Arm = _trail[_trail_at]
	_trail_at = (_trail_at + 1) % TRAIL
	g.t = 0.0
	g.life = TRAIL_SECS
	g.shown = true
	g.tube.visible = true
	g.fist.visible = true
	g.tube.position = a.tube.position
	for p: StringName in [&"p_a", &"p_c", &"p_b"]:
		g.tube.set_instance_shader_parameter(p, a.tube.get_instance_shader_parameter(p))
	g.fist.transform = a.fist.transform.scaled_local(Vector3.ONE * size)
	if a.side < 0.0: # the other hand is this one in a mirror
		g.fist.transform.basis.x = -g.fist.transform.basis.x
	var c: Color = PAIR[0 if a.side > 0.0 else 1].lightened(0.25)
	for m: MeshInstance3D in g.skin + [g.tube]:
		m.set_instance_shader_parameter(&"flash", c)
		m.set_instance_shader_parameter(&"near", a.tube.get_instance_shader_parameter(&"near"))

func fade_trail(dt: float) -> void:
	for g: Arm in _trail:
		if not g.shown:
			continue
		g.t += dt
		var k: float = 1.0 - g.t / g.life
		if k <= 0.0:
			hide_arm(g)
			continue
		for m: MeshInstance3D in g.skin:
			m.set_instance_shader_parameter(&"fade", 0.6 * k)
		g.tube.set_instance_shader_parameter(&"fade", 0.4 * k)

static func hide_arm(a: Arm) -> void:
	if a.shown:
		a.shown = false
		a.tube.visible = false
		a.fist.visible = false

static func _hide_all(p: Pair) -> void:
	for a: Arm in p.arms:
		hide_arm(a)
	for a: Arm in p.ghosts:
		hide_arm(a)

func drop(p: Pair) -> void:
	for a: Arm in p.arms + p.ghosts:
		a.tube.queue_free()
		a.fist.queue_free()

# ---- moves ----
func strike(p: Pair, k: String, to: Vector3, length: float) -> void:
	for i: int in 2:
		var a: Arm = p.arms[p.next if k == "p" else i]
		a.k = k
		a.t = CLAP["slam"] - 0.06 if k == "b" and not toys.mine(p.pid) else 0.0 # theirs arrives when it lands
		a.to = to
		a.len = length
		a.let_go = false
		if k == "p":
			break
	if k == "p":
		p.next ^= 1

func flurry(p: Pair, to: Vector3, length: float) -> void:
	var most: int = GHOSTS if toys.mine(p.pid) else GHOSTS_MATE
	if p.ghosts.size() < most:
		p.ghosts.append(_arm(1.0 if p.ghosts.size() % 2 == 0 else -1.0, toys.mine(p.pid)))
	var a: Arm = p.ghosts[p.ghost % p.ghosts.size()]
	p.ghost = (p.ghost + 1) % most
	a.k = "g"
	a.t = 0.0
	a.life = randf_range(0.17, 0.22)
	a.to = to
	a.len = length
	p.flail = 0.2

static func _ease_out(k: float) -> float:
	k = 1.0 - clampf(k, 0.0, 1.0)
	return 1.0 - k * k * k

static func _step(a: Arm, dt: float) -> void:
	a.wind = 0.0
	a.squash = 1.0
	if a.k == "":
		a.e = 0.0
		return
	a.t += dt
	var t: float = a.t
	match a.k:
		"p", "b":
			var c: Dictionary = POKE if a.k == "p" else CLAP
			var s: float = c.get("slam", 0.0)
			if t < s:
				a.wind = Toy.smooth(t / s)
				a.e = 0.0
			elif t < c["out"]:
				a.e = _ease_out((t - s) / (float(c["out"]) - s))
				a.squash = 1.4
			elif t < c["hold"]:
				a.e = 1.0 + 0.06 * sin((t - float(c["out"])) / (float(c["hold"]) - float(c["out"])) * PI)
				a.squash = 0.6
			elif t < c["back"]:
				var u: float = (t - float(c["hold"])) / (float(c["back"]) - float(c["hold"]))
				a.e = 1.0 - u * u
			elif t < c["end"]:
				a.e = -0.15 * sin((t - float(c["back"])) / (float(c["end"]) - float(c["back"])) * PI)
			else:
				a.k = ""
				a.e = 0.0
		"r": # holds on until I am there
			if not a.let_go:
				a.e = _ease_out(t / 0.11)
				if t > 0.6:
					a.let_go = true
					a.t = 0.0
			else:
				a.e = 1.0 - pow(minf(1.0, t / 0.2), 2.0)
				if t >= 0.2:
					a.k = ""
					a.e = 0.0
			a.squash = 0.75 if a.e > 0.95 else 1.2
		"g":
			a.e = pow(sin(minf(1.0, t / a.life) * PI), 0.6)
			a.squash = 1.25 if t < a.life * 0.5 else 0.8
			if t >= a.life:
				a.k = ""

# ---- on screen ----
func draw_mine(p: Pair, dt: float, out: bool) -> void:
	if not out:
		_hide_all(p)
		return
	var cam: Transform3D = ctx.camera.global_transform
	var pl = ctx.player
	var run: float = minf(1.0, Vector2(pl.vel.x, pl.vel.z).length() / 6.0) if pl.on_ground else 0.1
	_bob += dt * (6.0 + run * 7.0)
	p.draw = maxf(0.0, p.draw - dt * 3.4)
	p.flail = maxf(0.0, p.flail - dt)
	p.limp = lerpf(p.limp, clampf(1.0 - p.left / TIRED, 0.0, 1.0), damp(3.0, dt))
	var low: float = p.draw * p.draw * 0.55 + 0.1 * p.limp
	var casting: bool = ctx.abilities != null and ctx.abilities.get("hand_up") == true
	for a: Arm in p.arms:
		_step(a, dt)
		if a.side < 0.0 and casting and a.k == "":
			hide_arm(a)
			continue
		var s: float = a.side
		var w: float = a.wind
		var jig: float = sin(ctx.time * 46.0 + s * 1.6) * 0.09 if p.flail > 0.0 else 0.0
		var rest := Vector3(s * lerpf(0.34, 0.8, w) + sin(_bob + (0.0 if s > 0.0 else PI)) * 0.02 * run, lerpf(-0.33, 0.02, w) + sin(ctx.time * 2.4 + s) * 0.008 + absf(cos(_bob)) * 0.02 * run - low, -(lerpf(0.72, 0.42, w) + jig + minf(0.0, a.e) * 1.1))
		var hand: Vector3 = cam * rest
		var root: Vector3 = cam * Vector3(s * lerpf(0.5, 0.75, w), -0.75 - low, -0.12)
		var k: float = clampf(a.e, 0.0, 1.1)
		var off: Vector3 = cam.basis.x * s * (0.16 + a.len * 0.014) if a.k != "p" else Vector3.ZERO
		var end: Vector3 = hand.lerp(a.to + off, k)
		var bend: Vector3 = cam * Vector3(s * lerpf(0.52, 1.05, w), lerpf(-0.42, -0.3, w) - low - 0.12 * p.limp, -0.45)
		if k > 0.0:
			var mid: Vector3 = root.lerp(end, 0.55) + cam.basis.y * (a.len * 0.035 * sin(k * 3.0) + 0.02) + cam.basis.x * s * a.len * 0.03
			bend = bend.lerp(mid, minf(1.0, k * 5.0))
		_put(a, root, bend, end, 0.062, 0.058 * (1.0 + k * a.len * 0.07), lerpf(0.55, 0.8 + a.len * 0.065, minf(1.0, k)) * (1.25 if (a.k == "b" or a.k == "r") else 1.0), 0.1 * (1.0 - minf(1.0, k)) + 0.05 if k > 0.02 else 0.0, cam.basis.y, p.limp)
	for a: Arm in p.ghosts:
		if a.k == "":
			hide_arm(a)
			continue
		_step(a, dt)
		if a.k == "":
			hide_arm(a)
			continue
		var root: Vector3 = cam * Vector3(a.side * 0.42, -0.6, -0.15)
		var end: Vector3 = (cam * Vector3(a.side * 0.3, -0.28, -0.7)).lerp(a.to, a.e)
		_put(a, root, root.lerp(end, 0.5) + cam.basis.x * a.side * a.len * 0.07 + cam.basis.y * a.len * 0.02, end, 0.05, 0.045 * (1.0 + a.len * 0.05), lerpf(0.5, 0.85 + a.len * 0.08, a.e), 0.12, cam.basis.y, 0.0)

## Close by every frame, further off thirty times a second.
func mate(p: Pair, dt: float) -> void:
	p.owed += dt
	if p.owed < 0.03 and toys.pos_of(p.pid).distance_squared_to(ctx.camera.global_position) > 25.0:
		return
	draw_mate(p, p.owed)
	p.owed = 0.0

func draw_mate(p: Pair, dt: float) -> void:
	var q: PView = ctx.players.get(p.pid)
	if q == null or not p.out or q.body == null or not is_instance_valid(q.body) or not q.body.visible:
		_hide_all(p)
		return
	p.flail = maxf(0.0, p.flail - dt)
	p.limp = clampf(1.0 - p.left / TIRED, 0.0, 1.0)
	q.punch_r = maxf(p.arms[0].e, 0.6 * absf(sin(ctx.time * 22.0)) if p.flail > 0.0 else 0.0) - p.arms[0].wind
	q.punch_l = maxf(p.arms[1].e, 0.6 * absf(cos(ctx.time * 22.0)) if p.flail > 0.0 else 0.0) - p.arms[1].wind
	var right := Vector3(cos(q.yaw), 0.0, -sin(q.yaw))
	var body: Transform3D = q.body.global_transform
	p.look -= dt
	if p.look <= 0.0 or p.joints.is_empty(): # asking the skeleton is dear, its arms swing slowly
		p.look = 0.05
		var back: Transform3D = body.affine_inverse()
		p.joints = PackedVector3Array([back * q.body.arm_point(1.0, false), back * q.body.arm_point(-1.0, false), back * q.body.arm_point(1.0, true), back * q.body.arm_point(-1.0, true)])
		if p.now.is_empty():
			p.now = p.joints
	var soft: float = damp(24.0, dt)
	for i: int in 4:
		p.now[i] = p.now[i].lerp(p.joints[i], soft)
	for i: int in 2 + p.ghosts.size():
		var a: Arm = p.arms[i] if i < 2 else p.ghosts[i - 2]
		if a.k == "" and i >= 2:
			hide_arm(a)
			continue
		_step(a, dt)
		var s: int = 0 if a.side > 0.0 else 1
		var elbow: Vector3 = body * p.now[s]
		var hand: Vector3 = body * p.now[s + 2]
		if a.k == "": # at rest: one short straight piece
			_put(a, elbow, elbow.lerp(hand, 0.5), hand, 0.085, 0.08, 1.0, 0.0, Vector3.UP, p.limp)
			continue
		var k: float = clampf(a.e, 0.0, 1.1)
		var off: Vector3 = right * a.side * 0.24 if (a.k == "b" or a.k == "r") else Vector3.ZERO
		var end: Vector3 = hand.lerp(a.to + off, k)
		var bend: Vector3 = elbow.lerp(end, 0.5) + Vector3(0, a.len * 0.04 * sin(k * 3.0), 0) + right * a.side * (a.len * 0.05 * k)
		_put(a, elbow, bend, end, 0.085, 0.08 * (1.0 + k * a.len * 0.04), (1.0 + k * a.len * 0.06) * (1.2 if (a.k == "b" or a.k == "r") else 1.0), 0.1 if k > 0.02 else 0.0, Vector3.UP, p.limp)

## One arm on screen: a = shoulder, c = the point it bends over, b = the wrist.
func _put(a: Arm, from: Vector3, bend: Vector3, to: Vector3, r0: float, r1: float, size: float, ripple: float, up: Vector3, limp: float) -> void:
	if not a.shown:
		a.shown = true
		a.tube.visible = true
		a.fist.visible = true
	var f: Vector3 = (to - bend).normalized()
	if limp > 0.0: # wilts
		f = f.lerp(Vector3.DOWN, limp * 0.4 * (1.0 - clampf(a.e, 0.0, 1.0))).normalized()
	if a.tube.position.distance_squared_to(from) > 25.0: # only its box travels, the shader works in world space
		a.tube.position = from
	a.tube.set_instance_shader_parameter(&"p_a", Vector4(from.x, from.y, from.z, r0 * (1.0 - 0.25 * limp)))
	a.tube.set_instance_shader_parameter(&"p_c", Vector4(bend.x, bend.y, bend.z, ripple))
	a.tube.set_instance_shader_parameter(&"p_b", Vector4(to.x, to.y, to.z, r1 * (1.0 - 0.25 * limp)))
	var x: Vector3 = up.cross(f)
	x = x.normalized() if x.length_squared() > 0.0001 else Vector3.RIGHT
	var y: Vector3 = f.cross(x)
	var fat: float = size / sqrt(maxf(0.2, a.squash))
	a.fist.transform = Transform3D(Basis(x * fat, y * fat, f * size * a.squash), to - y * 0.17 * fat - f * 0.02)
	_leave(a, 0.98)
