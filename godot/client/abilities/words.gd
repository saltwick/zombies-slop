class_name SpellWords
extends Node3D
## Comic words in the world: POP, the names of reactions. A pool; a word near another one moves up so both can be read.

const MANY := 10
const FONT := preload("res://assets/fonts/LondrinaSolid-Black.ttf")
const STAR := preload("res://client/abilities/shaders/star.gdshader")
const INK := Color("211e37")

class Word:
	var root := Node3D.new()
	var top := Label3D.new()
	var sub := Label3D.new()
	var star := MeshInstance3D.new()
	var t: float = 9.0
	var life: float = 1.0
	var size: float = 1.0

var ctx
var _w: Array[Word] = []
var _next: int = 0

func setup(c) -> void:
	ctx = c
	var quad := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = STAR
	mat.render_priority = 30
	for i: int in MANY:
		var w := Word.new()
		for l: Label3D in [w.top, w.sub]:
			l.font = FONT
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.shaded = false
			l.pixel_size = 0.004
			l.outline_modulate = INK
			l.outline_render_priority = 31
			l.render_priority = 32
			w.root.add_child(l)
		w.top.font_size = 104
		w.top.outline_size = 36
		w.sub.font_size = 46
		w.sub.outline_size = 20
		w.star.mesh = quad
		w.star.material_override = mat
		w.star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.root.add_child(w.star)
		w.root.visible = false
		add_child(w.root)
		_w.append(w)

## key and sub_key are text already. star = with a paper burst behind it.
func say(at: Vector3, text: String, color: Color, size: float = 1.0, life: float = 0.7, sub: String = "", star: Color = Color(0, 0, 0, 0)) -> void:
	for w: Word in _w:
		if w.t < w.life * 0.7 and absf(w.root.position.y - at.y) < 0.5 and Vector2(w.root.position.x - at.x, w.root.position.z - at.z).length() < 1.6:
			at.y += 0.55
	var w: Word = _w[_next]
	_next = (_next + 1) % MANY
	w.t = 0.0
	w.life = life
	w.size = size
	w.top.text = text
	w.top.modulate = color
	w.sub.text = sub
	w.sub.visible = sub != ""
	w.star.visible = star.a > 0.0
	w.star.set_instance_shader_parameter("tint", star)
	w.star.set_instance_shader_parameter("seed", float(_next) * 1.7)
	w.root.position = at
	w.root.visible = true

func tick(dt: float) -> void:
	for w: Word in _w:
		if w.t >= w.life:
			continue
		w.t += dt
		if w.t >= w.life:
			w.root.visible = false
			continue
		var far: float = ctx.camera.global_position.distance_to(w.root.position)
		var k: float = w.t / w.life
		var s: float = w.size * clampf(far * 0.13, 0.14, 2.6) # near and far it takes about the same part of the screen
		var pop: float = minf(1.0, w.t / 0.09)
		s *= 0.35 + 0.65 * pop + 0.22 * sin(PI * clampf((w.t - 0.05) / 0.2, 0.0, 1.0))
		w.root.position.y += dt * 0.35 * (1.0 - k)
		w.root.scale = Vector3.ONE * s
		w.sub.position.y = -0.27
		var a: float = clampf((1.0 - k) / 0.25, 0.0, 1.0)
		w.top.modulate.a = a
		w.top.outline_modulate.a = a
		w.sub.modulate.a = a
		w.sub.outline_modulate.a = a
		w.star.set_instance_shader_parameter("age", w.t)
		w.star.set_instance_shader_parameter("fade", a)

func reset() -> void:
	for w: Word in _w:
		w.t = 9.0
		w.root.visible = false
