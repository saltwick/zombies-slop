class_name SpellVfx
extends Node3D
## The paint box of all spells: soft flames, smoke, sparks, chips, marks on floors and walls, and a few real lamps. Fixed pools; the script says where
## something starts, the graphics card moves it (shaders/vfx_*.gdshader). Every recipe takes a radius or a strength, so a bigger spell is the same recipe
## with a bigger number, and recipes may be put on top of each other.
## Say `whose(mine)` first: friends' spells use fewer and paler bits than my own.

enum { FLAME, SMOKE, SPARK, FLAKE, STAR, GLOW, WISP, BUBBLE, FEATHER, NOTE }
enum Pal8 { FIRE, FROST, HOLY, SHOCK, TOON, HOLE, SHIELD, BLIP }
enum Mark { SCORCH, FROST, CRACK, FRONT, FORK, SHINE, RUNE, SPLAT }
const DIR := "res://client/abilities/shaders/"
const TONES: Array[Color] = [Color("ff7a1c"), Color("7fd4ff"), Color("ffd680"), Color("ffd84a"), Color("ff7ccf"), Color("b65cff"), Color("6dffc4"), Color("8c9bff")]
const SOFT := 1100
const HAZE := 320
const CHIPS := 260
const MARKS := 48

class Heap:
	var mesh := MultiMesh.new()
	var next: int = 0
	var full: int
	var top: int = 0
	var last: float = -1.0       # when the youngest one is over

class Lamp:
	var node: OmniLight3D
	var born: float = 0.0
	var life: float = 0.0        # 0 = free, INF = until given back
	var power: float = 0.0
	var worth: float = 0.0
	var flick: float = 0.0
	var on: float = 0.0
	var turn: int = 0            # who has it: counts up with every new owner

var ab: SpellCasting
var ctx
var clock: float = 0.0
var many: float = 1.0            # how many bits a recipe may use, from the setting and whose spell it is
var pale: float = 1.0
var _quality: float = 1.0
var _flashes: float = 1.0
var _soft := Heap.new()
var _haze := Heap.new()
var _chips := Heap.new()
var _marks := Heap.new()
var _lamps: Array[Lamp] = []
var _mats: Array[ShaderMaterial] = []
var _noise: Texture2D
var _own: bool = true
var _todo: Array = []            # [when, func, whose]

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	name = "Vfx"
	_noise = load(DIR + "magic_noise.png")
	_fill(_marks, BoxMesh.new(), MARKS, material("vfx_stain", -2))
	_fill(_haze, QuadMesh.new(), HAZE, material("vfx_bits", 2))
	_fill(_soft, QuadMesh.new(), SOFT, material("vfx_bits", 3))
	_fill(_chips, _chip(), CHIPS, material("vfx_chip", 0))
	_settings("")
	Settings.changed.connect(_settings)

## A material of mine with the clock, the noise and the world's light in it.
func material(shader: String, order: int = 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + shader + ".gdshader")
	m.render_priority = order
	m.set_shader_parameter("noise_tex", _noise)
	if ctx.world and ctx.world.has_method("bind_light"):
		ctx.world.bind_light(m)
	_mats.append(m)
	return m

func _fill(h: Heap, mesh: Mesh, n: int, mat: Material) -> void:
	h.full = n
	h.mesh.transform_format = MultiMesh.TRANSFORM_3D
	h.mesh.use_custom_data = true
	h.mesh.use_colors = true
	h.mesh.mesh = mesh
	h.mesh.instance_count = n
	h.mesh.visible_instance_count = 0
	h.mesh.custom_aabb = AABB(Vector3.ONE * -512, Vector3.ONE * 1024)
	var node := MultiMeshInstance3D.new()
	node.multimesh = h.mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

static func _chip() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p: Array[Vector3] = [Vector3(0, 0.62, 0.05), Vector3(0, -0.55, 0), Vector3(0.36, 0.05, 0.12), Vector3(-0.1, 0.0, 0.38), Vector3(-0.36, -0.06, -0.1), Vector3(0.08, 0.04, -0.34)]
	for f: Array in [[0, 2, 3], [0, 3, 4], [0, 4, 5], [0, 5, 2], [1, 3, 2], [1, 4, 3], [1, 5, 4], [1, 2, 5]]:
		st.set_smooth_group(-1)
		for i: int in [f[0], f[2], f[1]]:
			st.add_vertex(p[i])
	st.generate_normals()
	return st.commit()

func _settings(_key: String) -> void:
	_quality = clampf(Settings.fx_quality, 0.3, 1.35)
	_flashes = float(Settings.value("flashes"))
	var want: int = 1 if _quality < 0.5 else (2 if _quality < 0.8 else (4 if _quality < 1.2 else 6))
	while _lamps.size() > want:
		_lamps.pop_back().node.queue_free()
	while _lamps.size() < want:
		var l := Lamp.new()
		l.node = OmniLight3D.new()
		l.node.shadow_enabled = false
		l.node.light_specular = 0.0
		l.node.omni_attenuation = 1.1
		l.node.visible = false
		add_child(l.node)
		_lamps.append(l)
	whose(_own)

## The FX clock is shared even when a spell uses its own delayed callbacks.
func exposure(impact: bool = false) -> float:
	return ctx.fx.exposure(&"spell" if impact else &"") if ctx.fx else lerpf(0.055, 1.0, _flashes)

func whose(mine: bool) -> void:
	_own = mine
	many = _quality * (1.0 if mine else 0.6)
	pale = 1.0 if mine else 0.8

## Does something a little later: what comes one after the other in a big effect.
func later(secs: float, what: Callable) -> void:
	_todo.append([clock + secs, what, _own])

func count(n: float) -> int:
	return maxi(1, roundi(n * many)) if n > 0.0 else 0

func near(at: Vector3, reach: float = 55.0) -> bool:
	return ctx.camera.global_position.distance_squared_to(at) < reach * reach

# ---- single things ----
## One soft bit. grav: metres per second squared upwards. long: how much longer than wide when it is quick. solid: 0 adds light, 1 covers.
func bit(kind: int, tone: int, at: Vector3, speed: Vector3, s0: float, s1: float, life: float, grav: float = 0.0, drag: float = 1.0, long: float = 1.0,
		tint: Color = Color.WHITE, solid: float = 0.7, delay: float = 0.0) -> void:
	if kind == FLAME or kind == GLOW or (kind == SMOKE and s1 > 0.5):
		var gain := exposure()
		tint.a *= lerpf(0.18 if kind != GLOW else 0.0, 1.0, gain)
		life *= lerpf(1.18, 1.0, gain)
	var h: Heap = _haze if kind == SMOKE else _soft
	h.mesh.set_instance_transform(h.next, Transform3D(speed, Vector3(s0, s1, life), Vector3(grav, drag, long), at))
	h.mesh.set_instance_custom_data(h.next, Color(clock + delay, kind + 16 * tone, randf(), solid))
	tint.a *= pale
	h.mesh.set_instance_color(h.next, tint)
	_step(h, life + delay)

func _step(h: Heap, life: float) -> void:
	h.next = (h.next + 1) % h.full
	h.top = maxi(h.top, h.next if h.next > 0 else h.full)
	h.mesh.visible_instance_count = h.top
	h.last = maxf(h.last, clock + life)

## A solid splinter; it stays on `floor_y`. shine: 0..1 how much it glows by itself.
func chip(at: Vector3, speed: Vector3, size: float, c: Color, life: float, floor_y: float, long: float = 1.4, shine: float = 0.0) -> void:
	_chips.mesh.set_instance_transform(_chips.next, Transform3D(speed, Vector3(size, 0.0, life), Vector3(-15.0, 0.6, long), at))
	_chips.mesh.set_instance_custom_data(_chips.next, Color(clock, shine, randf(), floor_y))
	_chips.mesh.set_instance_color(_chips.next, c.srgb_to_linear())
	_step(_chips, life)

## Paints on whatever is solid within half a metre of `at`; n = away from the surface. turn: which way up it lies on a floor (yaw of who reads it), else by chance.
func mark(kind: int, tone: int, at: Vector3, r: float, life: float, n: Vector3 = Vector3.UP, tint: Color = Color.WHITE, deep: float = 0.0, turn: float = INF) -> void:
	var side: Vector3 = n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.BACK).normalized()
	side = side.rotated(n, randf() * TAU) if turn == INF else Basis(Vector3.UP, turn) * Vector3.RIGHT
	var b := Basis(side * r * 2.0, n * (deep if deep > 0.0 else clampf(r * 0.5, 0.5, 1.2)), side.cross(n) * r * 2.0)
	_marks.mesh.set_instance_transform(_marks.next, Transform3D(b, at))
	_marks.mesh.set_instance_custom_data(_marks.next, Color(clock, kind + 16 * tone, life, randf()))
	if kind in [Mark.SHINE, Mark.FRONT, Mark.RUNE, Mark.FORK]:
		tint.a *= lerpf(0.42 if kind == Mark.RUNE else 0.13, 1.0, exposure())
	tint = tint.srgb_to_linear()
	_marks.mesh.set_instance_color(_marks.next, tint)
	_step(_marks, life)

## A real light for so many seconds; it takes the place of a less important one. Returns it, or null when all are worth more.
func lamp(at: Vector3, tone: int, power: float, reach: float, life: float, worth: float = 1.0) -> Lamp:
	worth *= (1.0 if _own else 0.6) / (1.0 + ctx.camera.global_position.distance_to(at) * 0.06)
	var best: Lamp = null
	for l: Lamp in _lamps:
		if l.life <= 0.0:
			best = l
			break
		if l.worth < worth and (best == null or l.worth < best.worth):
			best = l
	if best == null:
		return null
	best.born = clock
	best.life = life
	best.power = power * (1.0 if _own else 0.7) * exposure()
	best.worth = worth
	best.flick = 0.0
	best.on = 0.0
	best.turn += 1
	best.node.position = at
	best.node.light_color = TONES[tone]
	best.node.omni_range = reach
	best.node.visible = true
	return best

func lamp_off(l: Lamp) -> void:
	if l and l.life > 0.0:
		l.life = 0.0
		l.node.visible = false

# ---- recipes: r is the size of the whole thing in metres ----
## A burst of rolling flames (or cold, light ...) that fills r and goes up.
func blaze(at: Vector3, r: float, tone: int, n: float, life: float = 0.55, up: float = 0.35) -> void:
	for i: int in count(n):
		var d: Vector3 = _ball()
		d.y = lerpf(d.y, absf(d.y), 0.6)
		var far: float = pow(randf(), 0.5)
		var t: float = life * randf_range(0.6, 1.15)
		var s: float = r * randf_range(0.26, 0.48) * (1.15 - 0.4 * far)
		bit(FLAME, tone, at + d * r * 0.12, d * far * r * 5.2 + Vector3.UP * r * up * 2.0, s * 0.35, s, t, r * 0.9, 5.5, 1.25, Color.WHITE, 0.85, randf() * 0.05)

func sparks(at: Vector3, r: float, tone: int, n: float, dir: Vector3 = Vector3.ZERO, size: float = 0.05) -> void:
	for i: int in count(n):
		var d: Vector3 = (_ball() + dir * 1.6 + Vector3.UP * 0.35).normalized()
		var v: float = sqrt(r) * randf_range(3.5, 8.0)
		bit(SPARK, tone, at, d * v, size * randf_range(0.7, 1.5), size * 0.25, randf_range(0.35, 0.95), -7.5, 1.3, 3.2, Color.WHITE, 0.35)

func smoke(at: Vector3, r: float, c: Color, n: float, life: float = 1.6, delay: float = 0.1) -> void:
	c = c.srgb_to_linear()
	for i: int in count(n):
		var d: Vector3 = _ball()
		c.a = randf_range(0.35, 0.62)
		bit(SMOKE, 0, at + d * r * 0.4, d * r * 1.1 + Vector3.UP * r * 0.35, r * 0.22, r * randf_range(0.45, 0.75), life * randf_range(0.7, 1.2), 0.5, 1.8, 1.0, c, 1.0, delay * randf())

func stars(at: Vector3, r: float, tone: int, n: float, size: float = 0.13) -> void:
	for i: int in count(n):
		var d: Vector3 = (_ball() + Vector3.UP * 0.4).normalized()
		bit(STAR, tone, at + d * r * 0.2, d * r * randf_range(2.2, 4.2), size * 0.6, size * randf_range(0.8, 1.5), randf_range(0.45, 0.8), -3.0, 2.6, 1.0, Color.WHITE, 1.0)

func glow(at: Vector3, r: float, tone: int, life: float, power: float = 0.8) -> void:
	var c: Color = TONES[tone].srgb_to_linear()
	c.a = power
	bit(GLOW, tone, at, Vector3.ZERO, r * 0.7, r, life, 0.0, 1.0, 1.0, c, 0.0)

func chips(at: Vector3, r: float, c: Color, n: float, size: float = 0.11, shine: float = 0.0, long: float = 1.4) -> void:
	var y: float = ctx.grid.floor_at(at)
	for i: int in count(n):
		var d: Vector3 = (_ball() + Vector3.UP * 0.7).normalized()
		chip(at + d * r * 0.1, d * sqrt(r) * randf_range(2.6, 5.4), size * randf_range(0.55, 1.4), c.lightened(randf() * 0.25), randf_range(0.8, 1.7), y, long, shine)

func dust(at: Vector3, r: float, c: Color, n: float) -> void: ## rolls outwards over the floor
	c = c.srgb_to_linear()
	for i: int in count(n):
		var a: float = TAU * (i + randf()) / maxf(1.0, count(n))
		var d := Vector3(cos(a), 0.1, sin(a))
		c.a = randf_range(0.4, 0.65)
		bit(SMOKE, 0, at + d * r * 0.25, d * r * 3.4, r * 0.14, r * randf_range(0.26, 0.42), randf_range(0.6, 1.1), 0.4, 3.8, 1.0, c, 1.0)

## A blast of any element: flash, body, smoke, sparks, floor. `power` 1 = a usual one. The same recipe from a spark to the whole room.
func explode(at: Vector3, r: float, tone: int, power: float = 1.0, soot: Color = Color("33262b")) -> void:
	var y: float = ctx.grid.floor_at(at + Vector3.UP * 0.3)
	exposure(true)
	glow(at, r * 1.7, tone, 0.20, 0.85)
	lamp(at + Vector3.UP * minf(1.0, r * 0.3), tone, 2.6 + power * 1.6, r * 3.0 + 2.0, 0.35 + r * 0.04, 2.0 + r)
	smoke(at + Vector3.UP * r * 0.35, r * 0.75, soot, 4.0 + r * 1.9, 1.3 + r * 0.12, 0.22)
	blaze(at, r, tone, 11.0 + r * 5.5, 0.44 + r * 0.045)
	sparks(at, r, tone, 9.0 + r * 5.0, Vector3.ZERO, 0.045 + r * 0.004)
	if at.y - y < r * 0.8:
		var foot := Vector3(at.x, y, at.z)
		mark(Mark.FRONT, tone, foot, r * 1.2, 0.30 + r * 0.035)
		mark(Mark.SCORCH, tone, foot, r * 0.8, 6.0 + r)
		chips(foot + Vector3.UP * 0.15, r, Color("4a3431"), 4.0 + r * 1.6, 0.07 + r * 0.008, 0.25)

static func _ball() -> Vector3:
	var y: float = randf_range(-1.0, 1.0)
	var a: float = randf() * TAU
	var f: float = sqrt(1.0 - y * y)
	return Vector3(cos(a) * f, y, sin(a) * f)

func tick(dt: float) -> void:
	clock = ab.clock
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("clock", clock)
	var i: int = 0
	while i < _todo.size():
		if clock >= _todo[i][0]:
			var q: Array = _todo.pop_at(i)
			whose(q[2])
			(q[1] as Callable).call()
		else:
			i += 1
	for h: Heap in [_soft, _haze, _chips, _marks]:
		if h.top > 0 and clock > h.last:
			h.top = 0
			h.next = 0
			h.mesh.visible_instance_count = 0
	for l: Lamp in _lamps:
		if l.life <= 0.0:
			continue
		var k: float = (clock - l.born) / l.life if is_finite(l.life) else 0.0
		if k >= 1.0:
			lamp_off(l)
			continue
		l.on = minf(1.0, l.on + dt * 18.0)
		var fire: float = 1.0 + l.flick * (sin(clock * 11.0 + l.born) * 0.5 + sin(clock * 17.3) * 0.3)
		l.node.light_energy = l.power * l.on * (1.0 - k) * (1.0 - k) * fire

func reset() -> void:
	_todo.clear()
	for h: Heap in [_soft, _haze, _chips, _marks]:
		h.top = 0
		h.next = 0
		h.last = -1.0
		h.mesh.visible_instance_count = 0
	for l: Lamp in _lamps:
		lamp_off(l)
