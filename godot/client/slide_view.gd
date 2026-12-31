extends Node3D
## Everything of the water slides you see and hear: the tubes (world/view/slide_mesh.gd), the sign and what is stuck in the entry, rushing water, spray in my
## face, a splash for everybody who comes out. Moving through them is client/slide_ride.gd, zombies in them sim/slides.gd.

const WATER := Color("#a9ecff")
const FOAM := Color("#f2ffff")

class Tube:
	extends RefCounted
	var q: SlidePath
	var node := Node3D.new()
	var duck: MeshInstance3D
	var note: Label3D
	var spill: Vector3                    # where the water lands
	var rooms: PackedInt32Array = []      # of the shell: from where it can be seen
	var sound: int = 0
	var quiet: float = 0.0                 # no splash of zombies before

var ctx: Ctx
var _tubes: Array[Tube] = []
var _in: Dictionary[int, Tube] = {}        # other players in a tube
var _look: Dictionary
var _slow: float = 0.0
var _spray: float = 0.0
var _fall: float = 0.0
var _rush: int = 0

func setup(c: Ctx) -> void:
	ctx = c
	name = "SlideView"
	if c.grid.slides.is_empty():
		set_process(false)
		return
	_look = Data.row("slides", "look")
	var holes: Array[Dictionary] = SlideHoles.find(c.grid)
	for q: SlidePath in c.grid.slides:
		_tubes.append(_build(q, holes))
	c.on("slide", _on_out)
	if c.player:
		c.player.mover.tube.entered.connect(_entered)
		c.player.mover.tube.left.connect(_left)

func _build(q: SlidePath, holes: Array[Dictionary]) -> Tube:
	var t := Tube.new()
	t.q = q
	add_child(t.node)
	var m: SlideMesh = SlideMesh.new().build(q, ctx.grid, holes)
	var wax: bool = q.row.get("waxed", false)
	_part(t, m.solid.mesh(), "slide_tube", true)
	_part(t, m.glass.mesh(), "slide_glass", false)
	_part(t, m.flow.mesh(), "slide_flow", false).set_shader_parameter("speed", 11.0 if wax else 7.0)
	t.spill = m.spill_at()
	var sign_ := WorldText.label(Data.text("slide_sign_" + q.id), 0.62, Color("#fff3d6"), false, 45.0)
	sign_.transform = m.board
	t.node.add_child(sign_)
	t.note = WorldText.label(Data.text("slide_note_jam" if q.is_jammed(ctx.grid) else ("slide_note_wax" if wax else "slide_note")), 0.2, Color("#ffd84a"), false, 22.0)
	t.note.transform = m.board.translated_local(Vector3(0, -0.45, 0.02))
	t.node.add_child(t.note)
	_stick(t)
	if ctx.world:
		var seen: Dictionary = {}
		for i: int in range(0, q.spots.size(), 4):
			var ix: int = ctx.world.shell.room_ix(ctx.grid.room_at(q.spots[i] - Vector3.UP * 0.5))
			if ix >= 0:
				seen[ix] = true
		t.rooms = PackedInt32Array(seen.keys())
	return t

func _part(t: Tube, mesh: ArrayMesh, shader: String, shadow: bool) -> ShaderMaterial:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/%s.gdshader" % shader)
	if shader != "slide_glass":
		mat.set_shader_parameter("grime", load("res://assets/textures/grime.png"))
	if ctx.world:
		ctx.world.bind_light(mat)
	mi.material_override = mat
	t.node.add_child(mi)
	return mat

## The jammed one: the biggest duck of the hotel went first.
func _stick(t: Tube) -> void:
	if not t.q.is_jammed(ctx.grid):
		return
	var mesh: ArrayMesh = WorldKit.prop("pool_duck")
	if mesh == null:
		return
	t.duck = MeshInstance3D.new()
	t.duck.mesh = mesh
	var box: AABB = mesh.get_aabb()
	var k: float = (t.q.r * 2.0 + 0.1) / maxf(box.size.x, 0.1)
	var d: Vector3 = t.q.dir(0.0)
	t.duck.basis = (Basis.looking_at(d) * Basis(Vector3.FORWARD, 0.16) * Basis(Vector3.RIGHT, 0.2)).scaled(Vector3.ONE * k)
	t.duck.position = t.q.duck_center() - t.duck.basis * box.get_center()
	if ctx.world:
		t.duck.material_override = ctx.world.mats.world
	t.node.add_child(t.duck)

# ---- running
func _process(dt: float) -> void:
	for t: Tube in _tubes:
		if t.duck and t.duck.visible != t.q.is_jammed(ctx.grid):
			t.duck.visible = t.q.is_jammed(ctx.grid)
			t.note.text = Data.text("slide_note_jam" if t.duck.visible else "slide_note")
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.25
		_check()
	_others()
	_mine(dt)
	_fall -= dt
	if _fall <= 0.0 and ctx.fx:
		_fall = 0.16
		for t: Tube in _tubes:
			if t.node.visible and _ear().distance_squared_to(t.spill) < 900.0:
				ctx.fx.burst(t.spill + Vector3(randf_range(-0.7, 0.7), 0.05, randf_range(-0.5, 0.5)), FOAM, 2, 1.7, 0.07)

func _ear() -> Vector3:
	return ctx.camera.global_position if ctx.camera else Vector3.ZERO

## Four times a second is enough: who sees it and where the water sounds from.
func _check() -> void:
	var ear: Vector3 = _ear()
	var from: int = -1
	if ctx.world:
		from = ctx.world.shell.room_ix(ctx.grid.room_at(ear - Vector3.UP * 0.8))
	for t: Tube in _tubes:
		t.node.visible = _seen(t, from) or t.q.box.grow(6.0).has_point(ear)
		if ctx.audio:
			var at: Vector3 = t.q.at(t.q.nearest(ear).x)
			var near: bool = at.distance_to(ear) < float(_look["hear"]) and not ctx.player.mover.tube.riding()
			if not near:
				ctx.audio.stop(t.sound, true)
				t.sound = 0
			elif t.sound == 0 or not ctx.audio.level(t.sound, 1.0):
				t.sound = ctx.audio.loop("slide_water", {"pos": at})
			else:
				ctx.audio.move(t.sound, at)

func _seen(t: Tube, from: int) -> bool:
	if from < 0 or t.rooms.is_empty():
		return true
	for r: int in t.rooms:
		if ctx.world.sight.sees(from, r):
			return true
	return false

## My own ride: wind and water by speed, drops that fly past.
func _mine(dt: float) -> void:
	if ctx.player == null:
		return
	var r: SlideRide = ctx.player.mover.tube
	if not r.riding():
		if _rush != 0 and ctx.audio:
			ctx.audio.stop(_rush, true)
			_rush = 0
		return
	var fast: float = clampf(absf(r.v) / 15.0, 0.0, 1.3)
	if ctx.audio and (_rush == 0 or not ctx.audio.level(_rush, 0.25 + 0.85 * fast, 0.8 + 0.35 * fast)):
		_rush = ctx.audio.loop("slide_rush", {"vol": 0.4})
	_spray -= dt
	if _spray <= 0.0 and ctx.fx and fast > 0.3:
		_spray = 0.045
		var s: float = minf(r.s + 2.2 + r.v * 0.12, r.q.length)
		var a: float = r.ang + randf_range(-0.8, 0.8)
		ctx.fx.burst(r.q.floor_at(s, a, 0.12), FOAM if randf() < 0.5 else WATER, 2, 1.2 + fast, 0.045)

func _others() -> void:
	for id: int in ctx.players:
		var p: PView = ctx.players[id]
		if id == ctx.my_id:
			continue
		var t: Tube = _in.get(id)
		var now: SlidePath = SlidePath.of(ctx.grid, p.pos, 0.2)
		if now != null:
			if t == null:
				for each: Tube in _tubes:
					if each.q == now:
						_in[id] = each
		elif t != null:
			_in.erase(id)
			if p.pos.distance_to(t.q.foot_at) < 4.0:
				_splash(t, 1.0)

# ---- in and out
func _entered(_q: SlidePath, from_top: bool) -> void:
	ctx.sound("slide_in", {"vol": 1.0 if from_top else 0.4})

func _left(q: SlidePath, speed: float) -> void:
	for t: Tube in _tubes:
		if t.q == q:
			_splash(t, clampf(speed / 11.0, 0.35, 1.3))

func _on_out(e: Dictionary) -> void:
	for t: Tube in _tubes:
		if t.q.id == str(e.get("id", "")) and ctx.time > t.quiet:
			t.quiet = ctx.time + 0.3
			_splash(t, clampf(0.45 + 0.1 * float(e.get("n", 1)), 0.5, 0.85))

func _splash(t: Tube, big: float) -> void:
	var p: Vector3 = t.spill + Vector3.UP * 0.1
	ctx.sound("splash_big" if big > 0.6 else "splash_small", {"pos": p, "vol": minf(1.0, 0.5 + big * 0.5)})
	if ctx.fx == null or _ear().distance_squared_to(p) > 3600.0:
		return
	var d: Vector3 = t.q.flat_dir(t.q.length)
	for k: int in 5:                          # a wall of water that runs ahead of whoever comes out
		var at: Vector3 = p + d * (0.6 + k * 1.1) + Vector3.UP * 0.15 * k
		ctx.fx.burst(at, FOAM if k % 2 else WATER, int(20 * big), (5.6 - k * 0.5) * big, 0.17 if k % 2 else 0.11)
	for k: int in (3 if big > 0.9 else 1):
		ctx.fx.ring(p + d * (0.6 + k * 1.4), (2.8 - k * 0.6) * big, FOAM, 0.5 + 0.15 * k)
	ctx.fx.smoke(p + d * 1.2, FOAM, int(8 * big), 1.0, 0.3)
