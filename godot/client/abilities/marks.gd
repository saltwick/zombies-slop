class_name SpellMarks
extends Node3D
## Where a spell will go: rings on the floor, hopping dots, the dotted figure of a Blip, brackets round somebody. Also the short warnings before
## something comes down. A mark belongs to whoever took it until it is given back.

enum { LAND, RING, LIGHT, SHADOW, HOLE, EXIT, FILL, NO }

const MARK := preload("res://client/abilities/shaders/mark.gdshader")
const DOTS := preload("res://client/abilities/shaders/dots.gdshader")
const MANY := 16
const GREY := Color("b9b4c9")

var ctx
var mark_mat := ShaderMaterial.new()
var dot_mat := ShaderMaterial.new()
var _free: Array[MeshInstance3D] = []
var _timed: Array = []           # [mark, seconds left, all seconds, k grows]
var ghost: MeshInstance3D
var dots := MultiMeshInstance3D.new()
var note := Label3D.new()        # why not

func setup(c, paper: SpellPaper) -> void:
	ctx = c
	mark_mat.shader = MARK
	mark_mat.render_priority = 5
	var box := BoxMesh.new()
	for i: int in MANY:
		var m := MeshInstance3D.new()
		m.mesh = box
		m.material_override = mark_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		_free.append(m)
	ghost = paper.figure(true)
	ghost.visible = false
	add_child(ghost)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 8
	ball.rings = 4
	dot_mat.shader = DOTS
	dot_mat.render_priority = 7
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ball
	mm.instance_count = 18
	for i: int in 18: # the shader turns this round, so it must be something
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	mm.custom_aabb = AABB(Vector3.ONE * -512, Vector3.ONE * 1024)
	dots.multimesh = mm
	dots.material_override = dot_mat
	dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dots.visible = false
	add_child(dots)
	note.font = SpellWords.FONT
	note.font_size = 60
	note.outline_size = 22
	note.pixel_size = 0.0045
	note.outline_modulate = SpellWords.INK
	note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	note.no_depth_test = true
	note.shaded = false
	note.render_priority = 32
	note.outline_render_priority = 31
	note.visible = false
	add_child(note)

func take() -> MeshInstance3D:
	return _free.pop_back() if not _free.is_empty() else null

func give(m: MeshInstance3D) -> void:
	if m and not _free.has(m):
		m.visible = false
		_free.append(m)

func put(m: MeshInstance3D, at: Vector3, r: float, style: int, c: Color, k: float = 1.0, turn: float = 0.0) -> void:
	if m == null:
		return
	m.visible = true
	m.position = at
	m.scale = Vector3(r * 2.0 + 0.3, 1.6, r * 2.0 + 0.3)
	m.set_instance_shader_parameter("at", Vector4(at.x, at.y, at.z, r))
	m.set_instance_shader_parameter("style", float(style))
	m.set_instance_shader_parameter("tint", c)
	m.set_instance_shader_parameter("k", k)
	m.set_instance_shader_parameter("turn", turn)

## A warning that runs by itself for so many seconds.
func warn(at: Vector3, r: float, style: int, c: Color, secs: float) -> void:
	var m: MeshInstance3D = take()
	if m:
		put(m, at, r, style, c, 0.0)
		_timed.append([m, secs, secs])

func path(from: Vector3, to: Vector3, c: Color, lift: float = 0.09) -> void:
	dots.visible = true
	var mid: Vector3 = (from + to) * 0.5
	mid.y = maxf(from.y, to.y) + from.distance_to(to) * lift
	dots.set_instance_shader_parameter("a", from)
	dots.set_instance_shader_parameter("b", mid)
	dots.set_instance_shader_parameter("c", to)
	dots.set_instance_shader_parameter("tint", c)

func say(at: Vector3, text: String, c: Color) -> void:
	note.visible = text != ""
	if note.visible:
		if note.text != text:
			note.text = text
		note.modulate = c
		note.position = at
		note.scale = Vector3.ONE * clampf(ctx.camera.global_position.distance_to(at) * 0.13, 0.3, 3.0)

## Everything of the running aim goes away. Marks that were taken stay with their owner.
func hush() -> void:
	ghost.visible = false
	dots.visible = false
	note.visible = false

func tick(dt: float, clock: float) -> void:
	mark_mat.set_shader_parameter("clock", clock)
	dot_mat.set_shader_parameter("clock", clock)
	var i: int = _timed.size() - 1
	while i >= 0:
		var t: Array = _timed[i]
		t[1] -= dt
		(t[0] as MeshInstance3D).set_instance_shader_parameter("k", clampf(1.0 - t[1] / t[2], 0.0, 1.0))
		if t[1] <= 0.0:
			give(t[0])
			_timed.remove_at(i)
		i -= 1

func reset() -> void:
	hush()
	for t: Array in _timed:
		give(t[0])
	_timed.clear()
