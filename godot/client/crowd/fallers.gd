extends RefCounted
## Zombies on their way down a Pocket Hole. The hole is only painted on the floor, so everything of them below it is drawn through its opening:
## the shader keeps what the eye sees through the rim and throws the rest away. Order: they slide in, hang in the air for a moment, and drop.
const Batch := preload("res://client/crowd/batch.gd")
const Model := preload("res://client/crowd/model.gd")
const CAP := 48
const SLIDE := 0.20             # s until they are over the hole
const HANG := 0.44              # s until they notice
const PULL := 16.0              # m/s2
const DEEP := 7.0               # m, nobody sees them any more
const FAR := 60.0
const CLIP_FALL := 9            # Crowd.FALL

class Faller:
	var model: Model
	var from: Vector3
	var to: Vector3
	var t: float
	var yaw: float
	var spin: float
	var tip: Vector3
	var scale: float
	var style: int
	var phase: float
	var hole: Vector3
	var r: float
	var surf: int
	var open: float = 1.0
	var shut: bool = false

var _shader: Shader # not static: what a script keeps for good is freed after the renderer when the game closes, and that aborts
var _list: Array[Faller] = []
var _batches: Dictionary[Model, Batch] = {}
var materials: Array[ShaderMaterial] = []

func _init(parent: Node, models: Array) -> void:
	_shader = Shader.new()
	_shader.code = below(Model.SHADER.code)
	for m: Model in models:
		var source: ShaderMaterial = m.batches[0].node.material_override
		if source == null or _batches.has(m):
			continue
		var mat: ShaderMaterial = source.duplicate()
		mat.shader = _shader
		mat.render_priority = 8 # over the painted hole, under words
		var b := Batch.new(parent, m.batches[0].mm.mesh, CAP)
		b.node.material_override = mat
		_batches[m] = b
		materials.append(mat)

## The crowd's own shader with an opening in the floor. COLOR.xyz of an instance = middle of the hole, INSTANCE_CUSTOM.y = its radius.
static func below(code: String) -> String:
	var swaps: Array = [
		["render_mode cull_back,", "render_mode cull_back, depth_draw_always, shadows_disabled,"],
		["varying vec3 room;", "varying vec3 room;\nvarying vec3 v_at;\nvarying flat vec4 v_hole;"],
		["\tVERTEX += COLOR.xyz * mat3(MODEL_MATRIX) * (advance / dot(MODEL_MATRIX[0].xyz,MODEL_MATRIX[0].xyz));", "\tv_hole = vec4(COLOR.xyz, INSTANCE_CUSTOM.y);\n\tv_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;"],
		["void fragment() {", """void fragment() {
	float down = v_hole.y - v_at.y;
	float real_depth = FRAGCOORD.z;
	if (down > 0.0) {
		vec3 eye = CAMERA_POSITION_WORLD;
		if (eye.y < v_hole.y + 0.02) {discard;}
		vec3 rim_at = mix(eye, v_at, (eye.y - v_hole.y) / (eye.y - v_at.y));
		if (length(rim_at.xz - v_hole.xz) > v_hole.w) {discard;}
		rim_at += normalize(eye - rim_at) * (0.03 + 0.25 / (1.0 + down));
		vec4 clip_at = PROJECTION_MATRIX * VIEW_MATRIX * vec4(rim_at, 1.0);
		real_depth = clip_at.z / clip_at.w;
	}
	DEPTH = real_depth;"""],
		["\tEMISSION = glow + (c*0.7 + vec3(0.95,0.62,0.42)*rim)*effects.x;", """	EMISSION = glow + (c*0.7 + vec3(0.95,0.62,0.42)*rim)*effects.x;
	float dim = exp(-max(down, 0.0) * 0.42);
	ALBEDO *= dim;
	EMISSION = (EMISSION + vec3(0.55, 0.10, 0.38) * rim * smoothstep(0.0, 1.0, down)) * dim;
	ALPHA = 1.0;"""],
	]
	for s: Array in swaps:
		if not code.contains(s[0]):
			push_error("crowd.gdshader changed, the falling bodies need: " + str(s[0]).left(60))
			return code
		code = code.replace(s[0], s[1])
	return code

func add(model: Model, from: Vector3, yaw: float, scale: float, seed_: int, style: int, hole: Vector3, r: float, surf: int) -> void:
	if not _batches.has(model) or _list.size() >= CAP:
		return
	var f := Faller.new()
	f.model = model
	f.from = from
	var off := Vector3(from.x - hole.x, 0.0, from.z - hole.z)
	f.to = Vector3(hole.x, maxf(from.y, hole.y), hole.z) + off.limit_length(r * 0.42)
	f.t = -randf() * 0.12
	f.yaw = yaw
	f.spin = randf_range(-2.6, 2.6)
	var a: float = randf() * TAU
	f.tip = Vector3(cos(a), 0.0, sin(a))
	f.scale = scale
	f.style = style + ((seed_ & 255) << 16)
	f.phase = randf()
	f.hole = hole
	f.r = r
	f.surf = surf
	_list.append(f)

## The hole closes over them.
func close(surf: int) -> void:
	for f: Faller in _list:
		if f.surf == surf:
			f.shut = true

func clear() -> void:
	_list.clear()

func busy() -> int:
	return _list.size()

## Where it is after t seconds, and how far it has tipped over.
static func way(from: Vector3, to: Vector3, t: float) -> Vector3:
	var k: float = clampf(t / SLIDE, 0.0, 1.0)
	var p: Vector3 = from.lerp(to, k * (2.0 - k))
	p.y += 0.16 * sin(PI * clampf(t / HANG, 0.0, 1.0))
	var fall: float = maxf(0.0, t - HANG)
	p.y -= 0.5 * PULL * fall * fall
	return p

func run(dt: float, eye: Vector3) -> void:
	var i: int = _list.size() - 1
	while i >= 0:
		var f: Faller = _list[i]
		i -= 1
		f.t += dt
		if f.shut:
			f.open = move_toward(f.open, 0.0, dt * 4.0)
		var p: Vector3 = way(f.from, f.to, f.t)
		if p.y < f.hole.y - DEEP or f.open <= 0.0:
			_list.erase(f)
			continue
		if p.distance_squared_to(eye) > FAR * FAR:
			continue
		var clip: Vector4 = f.model.clips[CLIP_FALL]
		f.phase = fposmod(f.phase + dt * (2.2 if f.t < HANG else 1.3) / maxf(0.2, clip.z), 1.0) # they paddle in the air first
		var b: Batch = _batches[f.model]
		var o: int = b.count * 20
		if o >= b.data.size():
			continue
		b.put(p, 0.0, f.scale, clip.x + f.phase * clip.y, f.r * 0.93 * f.open, 0, f.style, f.hole)
		var fall: float = maxf(0.0, f.t - HANG)
		var turn := Basis(f.tip, minf(0.75, fall * 1.1)) * Basis(Vector3.UP, f.yaw + f.spin * fall)
		var mid := Vector3.UP * 0.9 * f.scale # turns round its middle, not round its shoes
		var at: Vector3 = p + mid - turn * mid
		turn = turn.scaled_local(Vector3.ONE * f.scale)
		for row: int in 3:
			b.data[o + row * 4] = turn.x[row]
			b.data[o + row * 4 + 1] = turn.y[row]
			b.data[o + row * 4 + 2] = turn.z[row]
			b.data[o + row * 4 + 3] = at[row]
	for b: Batch in _batches.values():
		b.flush()
