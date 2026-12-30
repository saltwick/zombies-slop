extends Node3D
## The pieces explosions and other loud things are made of: lumps of fire that turn to smoke, streaks, flying chunks, shock rings, scars on the floor, the flash,
## three lamps for the light it throws, and the glare over the whole picture. Recipes are in client/fx/fx.gd.

const Pool := preload("res://client/fx/fx_pool.gd")
const PUFFS := 160
const STREAKS := 288
const CHUNKS := 80
const WAVES := 64
const SCARS := 40
const FLASHES := 48
const LAMPS := 3
const APART := 0.34                # seconds between two bright flashes: never more than three a second

class Lamp:
	var node: OmniLight3D
	var t: float = 9.0
	var secs: float = 0.3
	var power: float = 0.0

var puffs: Pool
var streaks: Pool
var chunks: Pool
var waves: Pool
var scars: Pool
var flashes_: Pool
var all: Array[Pool] = []
var lamps: Array[Lamp] = []
var bright: float = 1.0            # the setting "flashes"
var _lamp: int = 0
var _pulse: float = -9.0
var _impact: float = -9.0
var _source: StringName
var _overlap_until: float = -9.0
var _lit: float = -9.0
var _washed: float = -9.0
var _glare := ColorRect.new()
var _glare_a: float = 0.0
var _glare_for: float = 0.3
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	name = "Blasts"

func setup() -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 22
	ball.rings = 12
	puffs = Pool.new(self, preload("res://assets/shaders/fx_puff.gdshader"), ball, PUFFS)
	chunks = Pool.new(self, preload("res://assets/shaders/fx_chunk.gdshader"), _rock(), CHUNKS)
	scars = Pool.new(self, preload("res://assets/shaders/fx_scar.gdshader"), _flat(), SCARS, -4)
	waves = Pool.new(self, preload("res://assets/shaders/fx_wave.gdshader"), _strip(64, 5, true), WAVES, 2)
	streaks = Pool.new(self, preload("res://assets/shaders/fx_streak.gdshader"), _strip(1, 7, false), STREAKS, 4)
	flashes_ = Pool.new(self, preload("res://assets/shaders/fx_flash.gdshader"), _flat(), FLASHES, 7)
	all = [puffs, chunks, scars, waves, streaks, flashes_]
	for i: int in LAMPS:
		var l := Lamp.new()
		l.node = OmniLight3D.new()
		l.node.omni_range = 14.0
		l.node.omni_attenuation = 1.1
		l.node.light_specular = 0.6
		l.node.shadow_enabled = false
		l.node.visible = false
		add_child(l.node)
		lamps.append(l)
	var over := CanvasLayer.new()
	over.layer = 0 # over the world, under the hud
	add_child(over)
	_glare.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glare.visible = false
	over.add_child(_glare)

## A lump of rubble with hard faces.
static func _rock() -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 0.9
	ball.radial_segments = 5
	ball.rings = 2
	var st := SurfaceTool.new()
	st.create_from(ball, 0)
	st.deindex()
	st.set_smooth_group(-1)
	st.generate_normals()
	return st.commit()

static func _flat() -> ArrayMesh:
	return _mesh(PackedVector3Array([Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]),
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), PackedInt32Array([0, 1, 2, 0, 2, 3]))

## A grid in uv only, the shader puts it where it belongs. n along x, k rows along y.
static func _strip(n: int, k: int, _loop: bool) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for j: int in k + 1:
		for i: int in n + 1:
			v.append(Vector3(float(i) / n, 0, float(j) / k))
			uv.append(Vector2(float(i) / n, float(j) / k))
			if i < n and j < k:
				var q: int = j * (n + 1) + i
				ix.append_array([q, q + 1, q + n + 1, q + 1, q + n + 2, q + n + 1])
	return _mesh(v, uv, ix)

static func _mesh(v: PackedVector3Array, uv: PackedVector2Array, ix: PackedInt32Array) -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func settle(v: float) -> void:
	bright = clampf(v, 0.0, 1.0)
	if bright <= 0.0:
		_glare.visible = false
		for l: Lamp in lamps:
			l.node.visible = false
			l.t = l.secs
	for p: Pool in all:
		p.material.set_shader_parameter("flashes", v)

func advance(now: float, dt: float) -> void:
	for p: Pool in all:
		p.advance(now)
	for l: Lamp in lamps:
		if l.t < l.secs:
			l.t += dt
			var k: float = clampf(1.0 - l.t / l.secs, 0.0, 1.0)
			l.node.light_energy = l.power * k * k
			l.node.visible = k > 0.0
	if _glare.visible:
		_glare_a -= dt / _glare_for
		_glare.modulate.a = maxf(0.0, _glare_a)
		_glare.visible = _glare_a > 0.0

# ---- pieces ----
## A lump that starts as fire of colour c for `heat` seconds and is smoke after that.
func puff(now: float, p: Vector3, v: Vector3, size: float, grow: float, c: Color, smoke: Color, heat: float, life: float, rise: float = 0.8, wait: float = 0.0) -> void:
	if heat > 0.01:
		# The hot core of a puff is opaque. Restrict its area and let a longer,
		# cooler trail carry the movement out to the original radius.
		var gain := exposure(now)
		size *= lerpf(0.33, 1.0, gain)
		heat *= lerpf(0.13, 1.0, gain)
		life *= lerpf(1.24, 1.0, gain)
		c = c.darkened((1.0 - gain) * 0.38)
	var s: Color = smoke.srgb_to_linear()
	puffs.emit(now, Transform3D(Vector3(size, size * grow, _rng.randf() * 20.0), Vector3(s.r, s.g, s.b), Vector3(heat, 6.0, rise), p), c, life, v, wait)

func streak(now: float, p: Vector3, v: Vector3, width: float, tail: float, c: Color, life: float, ground: float, gravity: float = 11.0, wait: float = 0.0) -> void:
	width *= lerpf(0.38, 1.0, exposure(now))
	streaks.emit(now, Transform3D(Vector3(width, tail, gravity), Vector3(ground, 0.0, 0.0), Vector3.ZERO, p), c, life, v, wait)

func chunk(now: float, p: Vector3, v: Vector3, size: float, c: Color, glow: Color, life: float, ground: float) -> void:
	var g: Color = glow.srgb_to_linear()
	chunks.emit(now, Transform3D(Vector3(size, 0.0, 13.0), Vector3(ground, _rng.randf() * TAU, 0.0), Vector3(g.r, g.g, g.b), p), c, life, v)

## r below 0: a ring that runs inwards from there.
func wave(now: float, p: Vector3, r: float, c: Color, life: float, high: float, wait: float = 0.0) -> void:
	var gain := exposure(now)
	high *= lerpf(0.28, 1.0, gain)
	c = c.darkened((1.0 - gain) * 0.54)
	life *= lerpf(1.32, 1.0, gain)
	waves.emit(now, Transform3D(Vector3(r, high, _rng.randf() * TAU), Vector3.ZERO, Vector3.ZERO, p), c, life, Vector3.ZERO, wait)

## The same ring on its edge, on its way along `way`.
func hoop(now: float, p: Vector3, way: Vector3, r: float, c: Color, life: float) -> void:
	waves.emit(now, Transform3D(Vector3(r, r * 0.12, _rng.randf() * TAU), way, Vector3.ZERO, p), c, life, Vector3.ZERO)

func scar(now: float, p: Vector3, r: float, c: Color, life: float, electric: bool, wait: float = 0.0) -> void:
	scars.emit(now, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(r, 1.0, r)), p + Vector3(0.0, 0.022, 0.0)), c, life, Vector3(1.0 if electric else 0.0, _rng.randf() * 20.0, 0.0), wait)

## One exposure decision for the whole view. A large impact reserves the peak.
## Its pieces share the same timestamp, including spell draws on the FX clock.
## Followers use a dimmer palette until the peak has faded. Small details only
## sample the decision, so an idle spark cannot steal the next big impact.
func exposure(at: float, source: StringName = &"") -> float:
	if source != &"" and (at > _impact or _source != source):
		if at - _impact < APART:
			_overlap_until = at + 0.48
		_impact = at
		_source = source
	var peak := _admit(at) if source != &"" else _available(at)
	# While impacts overlap, keep the afterglow dim even when enough
	# time has passed for a small star at the next point of impact.
	return lerpf(0.055, 1.0 if peak and at >= _overlap_until else 0.105, bright)

## Sudden camera rotations across a high-contrast crowd can reverse a quarter
## of the image even after the light has faded. Limit the summed impulse only
## during overlapping peaks or while the reduced setting is active.
func shake_limit(now: float) -> float:
	if now >= _overlap_until and now - _impact > 0.55:
		return 1.0
	return lerpf(0.15, 0.28 if now < _overlap_until else 1.0, bright)

func _available(at: float) -> bool:
	return at == _pulse or at - _pulse >= APART

# A star, its glow, lamp and glare share the same instant, including delayed bursts.
func _admit(at: float) -> bool:
	if bright <= 0.0 or not _available(at):
		return false
	_pulse = at
	return true

## star: the hard one, two or three frames long. Otherwise the soft glow. ground: height of the floor under it, it fades out there instead of being cut off.
func flash(now: float, p: Vector3, size: float, c: Color, life: float, star: bool, wait: float = 0.0, ground: float = -1e4) -> void:
	if not _admit(now + wait):
		return
	size *= exposure(now + wait)
	flashes_.emit(now, Transform3D(Vector3(size, ground, 0.0), Vector3.ZERO, Vector3.ZERO, p), c, life, Vector3(0.0 if star else 1.0, _rng.randf() * TAU, 0.0), wait)

## Light on walls, floor and zombies. Three lamps for all; one that comes too soon after the last joins it instead of flashing again.
func light(now: float, p: Vector3, c: Color, power: float, reach: float = 14.0, secs: float = 0.35) -> bool:
	if bright <= 0.0 or power <= 0.0:
		return false
	if now - _lit < APART or not _admit(now):
		return false
	_lit = now
	var l: Lamp = lamps[_lamp]
	_lamp = (_lamp + 1) % lamps.size()
	l.node.position = p
	l.node.light_color = c
	l.node.omni_range = reach
	l.t = 0.0
	l.secs = secs
	l.power = power * bright * exposure(now)
	l.node.light_energy = l.power
	l.node.visible = true
	return true

## The whole picture lights up for a moment: only for the biggest things.
func glare(now: float, c: Color, strength: float, secs: float = 0.25) -> bool:
	if now - _washed < APART or not _admit(now):
		return false
	_washed = now
	_glare.color = Color(c, strength * bright * exposure(now))
	_glare_a = 1.0
	_glare_for = secs
	_glare.modulate.a = 1.0
	_glare.visible = true
	return true

func clear() -> void:
	_pulse = -9.0
	_impact = -9.0
	_source = &""
	_overlap_until = -9.0
	_lit = -9.0
	_washed = -9.0
	for p: Pool in all:
		p.clear()
	for l: Lamp in lamps:
		l.t = 9.0
		l.node.visible = false
	_glare.visible = false
