extends Node3D
## What The Idiot says, on paper over its head. Event dummy{id, a: say|think|wave|trip, key, i}. Client module.

const MANY := 4
const FAR := 28.0
const FONT := preload("res://assets/fonts/LondrinaSolid-Black.ttf")

class Bubble:
	extends RefCounted
	var root: Node3D
	var paper: MeshInstance3D
	var text: Label3D
	var who: ZView
	var t: float = 99.0
	var secs: float = 0.0

var ctx: Ctx
var _all: Array[Bubble] = []

func setup(c: Ctx) -> void:
	ctx = c
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://client/boss/bubble.gdshader")
	mat.render_priority = 18
	for i: int in MANY:
		var b := Bubble.new()
		b.root = Node3D.new()
		b.root.visible = false
		b.paper = MeshInstance3D.new()
		b.paper.mesh = QuadMesh.new()
		b.paper.material_override = mat
		b.paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.paper.extra_cull_margin = 3.0
		b.text = Label3D.new()
		b.text.font = FONT
		b.text.font_size = 56
		b.text.pixel_size = 0.0032
		b.text.width = 520.0
		b.text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.text.outline_size = 0
		b.text.modulate = Color("241433")
		b.text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		b.text.shaded = false
		b.text.render_priority = 19
		b.root.add_child(b.paper)
		b.root.add_child(b.text)
		add_child(b.root)
		_all.append(b)
	ctx.on("dummy", _on_dummy)

func _on_dummy(e: Dictionary) -> void:
	var z: ZView = ctx.zombies.get(int(e.get("id", -1)))
	if z == null or ctx.camera == null or ctx.camera.global_position.distance_to(z.pos) > FAR:
		return
	match str(e.get("a", "")):
		"say":
			var lines: Variant = Data.strings.get(str(e.get("key", "dummy_say")), [])
			if lines is Array and not lines.is_empty():
				_say(z, str(lines[int(e.get("i", 0)) % lines.size()]), float(e.get("dur", DummyModule.SPEECH)))
		"think": _say(z, "?", 1.6)
		"trip":
			if ctx.fx:
				ctx.fx.smoke(z.pos, Color("c8bfa8"), 5, 0.5, 0.8)

func _say(z: ZView, words: String, secs: float) -> void:
	var b: Bubble = null
	for one: Bubble in _all:
		if one.who == z and one.t < one.secs:
			if words == "?":
				return # it is still talking
			b = one
	if b == null:
		b = _all[0]
		for one: Bubble in _all:
			if one.t - one.secs > b.t - b.secs:
				b = one
	b.who = z
	b.t = 0.0
	b.secs = secs
	b.text.text = words
	var box: Vector2 = FONT.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, b.text.width, b.text.font_size) * b.text.pixel_size
	b.paper.set_instance_shader_parameter("size", box * 0.5 + Vector2(0.12, 0.09))

func _process(dt: float) -> void:
	for b: Bubble in _all:
		b.t += dt
		var on: bool = b.t < b.secs and b.who != null and ctx.zombies.get(b.who.id) == b.who
		b.root.visible = on
		if not on:
			continue
		var pop: float = minf(1.0, b.t * 7.0)
		pop = 1.0 + sin(pop * PI) * 0.25 if pop < 1.0 else clampf((b.secs - b.t) * 8.0, 0.05, 1.0)
		var d: float = ctx.camera.global_position.distance_to(b.who.pos)
		var s: float = clampf(d * 0.16, 0.8, 2.4)      # readable from across the room
		b.root.position = b.who.pos + Vector3.UP * (b.who.height * b.who.scale + 0.42 * s + 0.1)
		b.root.scale = Vector3.ONE * s
		b.paper.set_instance_shader_parameter("pop", pop)
		b.text.scale = Vector3.ONE * pop
