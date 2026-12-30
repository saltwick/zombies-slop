class_name Pops
extends Node3D
## Comic words where a fist or a bin lid lands. A pool of labels; the words come from data/strings/toys.json.

const MANY := 10
const TIME := 0.4

var ctx
var _l: Array[Label3D] = []
var _t := PackedFloat32Array()
var _k := PackedFloat32Array()
var _next: int = 0
var _last: float = -1.0

func setup(c) -> void:
	ctx = c
	for i: int in MANY:
		var l := Label3D.new()
		l.font = load("res://assets/fonts/LondrinaSolid-Black.ttf")
		l.font_size = 96
		l.outline_size = 34
		l.pixel_size = 0.004
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.shaded = false
		l.outline_modulate = Color("211e37")
		l.visible = false
		add_child(l)
		_l.append(l)
		_t.append(9.0)
		_k.append(1.0)

## At most about seven a second, so a flurry stays readable.
func pop(at: Vector3, size: float = 1.0, key: String = "toys.pow", c: Color = Color("fff1c3")) -> void:
	if ctx.time - _last < 0.14 and size < 1.3:
		return
	_last = ctx.time
	var l: Label3D = _l[_next]
	_t[_next] = 0.0
	_k[_next] = size * clampf(ctx.camera.global_position.distance_to(at) * 0.17, 0.5, 2.4)
	_next = (_next + 1) % MANY
	l.text = Data.text(key)
	l.modulate = c
	l.position = at
	l.visible = true

func tick(dt: float) -> void:
	for i: int in MANY:
		if _t[i] >= TIME:
			continue
		_t[i] += dt
		var k: float = _t[i] / TIME
		_l[i].scale = Vector3.ONE * _k[i] * (0.4 + 3.0 * k if k < 0.25 else 1.15 - (k - 0.25) * 0.25)
		_l[i].position.y += dt * 0.5
		_l[i].modulate.a = 1.0 if k < 0.7 else (1.0 - k) / 0.3
		_l[i].outline_modulate.a = _l[i].modulate.a
		if k >= 1.0:
			_l[i].visible = false
