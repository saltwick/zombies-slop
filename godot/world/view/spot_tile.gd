class_name SpotTile
extends Node3D
## One sign: a thick rounded slab in its colour with a picture, the price on a plate below, pips on top and its name over it when I am close.

const RIM := 0.05                     # share of the size that is ink
const GREY := Color("#6d6880")
const PLATE := Color("#ffc63f")
const PLATE_NO := Color("#c9c3d4")

static var _slab: ArrayMesh
static var _paints: Dictionary = {}

var color: Color = Color.WHITE
var spot: Dictionary = {}
var _body: Node3D
var _face: MeshInstance3D
var _icon: Sprite3D
var _plate: MeshInstance3D
var _price: Label3D
var _mark: Sprite3D
var _name: Label3D
var _pips: Array[MeshInstance3D] = []
var _size: float = 0.58
var _key: String = ""
var _id: String = ""
var _punch: float = 0.0
var _slide: float = 0.0
var _pop: float = 0.0
var _hot: float = 0.0
var _seed: float = 0.0
var _full: float = float(Spots.cfg("zoom").get("full", 2.6))
var _least: float = float(Spots.cfg("zoom").get("least", 0.42))
var _most: float = float(Spots.cfg("zoom").get("most", 1.25))

func place(at: Vector3, yaw: float, size: float) -> void:
	position = at
	rotation.y = yaw
	_size = size
	_seed = at.x * 1.7 + at.z
	_body = Node3D.new()
	add_child(_body)
	_face = _part(Vector3.ZERO, Vector3(size, size, size * 0.2))
	_icon = _picture(Vector3(0, size * 0.06, size * 0.115), size * 0.66)
	_plate = _part(Vector3(0, -size * 0.5, size * 0.05), Vector3(size * 0.84, size * 0.3, size * 0.2))
	_price = WorldText.label("", size * 0.27, Color("#1c1420"), false, 14.0)
	_price.outline_size = 0
	_price.position = Vector3(0, -size * 0.5, size * 0.165)
	_body.add_child(_price)
	_mark = _picture(Vector3(-size * 0.42, -size * 0.5, size * 0.17), size * 0.26)
	_mark.texture = UiIcon.tex("cross")
	_name = WorldText.label("", size * 0.23, Color.WHITE, false, float(Spots.cfg()["names"]))
	_name.position = Vector3(0, size * 0.74, 0)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_name.line_spacing = -30.0
	_body.add_child(_name)

func _part(at: Vector3, size: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = slab()
	m.position = at
	m.scale = size
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(m)
	return m

func _picture(at: Vector3, size: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.position = at
	s.set_meta("size", size)
	s.shaded = false
	s.double_sided = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_body.add_child(s)
	return s

func put(s: Dictionary) -> void:
	var key: String = "%s %s %s %s %s %s %s" % [s["what"], s["id"], s["cost"], s["ok"], s["why"], s.get("have", 0), s.get("of", 0)]
	if key == _key:
		return
	var was: String = _id
	_key = key
	_id = "%s %s %s" % [s["what"], s["id"], s.get("have", 0)]
	spot = s
	if was != "" and was != _id: # the next one comes in from the side
		_slide = 1.0
	color = SpotText.tone(s)
	var pays: bool = s["ok"]
	var done: bool = s["what"] == "done"
	_face.material_override = paint(color if pays else GREY.lerp(color, 0.45 if done else 0.25).darkened(0.25 if done else 0.0))
	_icon.texture = UiIcon.tex(SpotText.icon(s))
	_icon.pixel_size = float(_icon.get_meta("size")) / _icon.texture.get_height()
	_icon.modulate = Color.WHITE if pays or done else Color(0.62, 0.6, 0.68)
	var why: String = s["why"]
	_plate.material_override = paint(PLATE if pays else PLATE_NO)
	_price.text = Ui.num(int(s["cost"])) if s["cost"] > 0 else Data.text("spot_tag_" + (why if why != "" else "free"))
	_price.scale = Vector3.ONE * minf(1.0, 6.5 / maxf(1.0, _price.text.length()))
	_mark.visible = why == "poor" or done
	_mark.texture = UiIcon.tex("check" if done else "cross")
	_mark.pixel_size = float(_mark.get_meta("size")) / _mark.texture.get_height()
	_name.text = SpotText.title(s).replace(" ", "\n")
	_name.modulate = color.lerp(Color.WHITE, 0.45)
	_pip_row(int(s.get("have", 0)), int(s.get("of", 0)))

## One square per step along the top edge: filled = mine.
func _pip_row(have: int, of: int) -> void:
	while _pips.size() < of:
		_pips.append(_part(Vector3.ZERO, Vector3.ONE))
	var w: float = minf(_size * 0.17, _size * 0.9 / maxi(1, of))
	for i: int in _pips.size():
		var p: MeshInstance3D = _pips[i]
		p.visible = i < of
		p.position = Vector3((i - (of - 1) * 0.5) * w, _size * 0.5, _size * 0.06)
		p.scale = Vector3(w * 0.92, w * (0.95 if i < have else 0.62), _size * 0.2)
		p.material_override = paint(Color("#fff6dc") if i < have else Color("#3a3150"))

func punch() -> void:
	_punch = 1.0

func sold() -> void:
	_punch = 0.0
	_pop = 1.0

func tick(dt: float, t: float, eye: Vector3, aimed: bool) -> void:
	_punch = move_toward(_punch, 0.0, dt * 2.2)
	_pop = move_toward(_pop, 0.0, dt * 4.0)
	_slide = move_toward(_slide, 0.0, dt * 5.0)
	_hot = move_toward(_hot, 1.0 if aimed else 0.0, dt * 9.0)
	var up: bool = spot.get("ok", false)
	var far: float = eye.distance_to(global_position)
	var zoom: float = clampf(lerpf(1.0, far / _full, 1.0 if far < _full else 0.12), _least, _most)
	_body.position = Vector3(_slide * _slide * 0.4, sin(t * 2.1 + _seed) * 0.018 if up else -0.03, (0.05 if up else -0.05) + _hot * 0.07 - _punch * 0.12)
	_body.scale = Vector3.ONE * (0.92 + _hot * 0.14 + _pop * 0.22 - _punch * 0.12) * (1.0 - _slide * 0.45) * zoom
	_body.visible = far > 0.4 # not in my face when I run through it

# ---- shape and paint, shared by all ----
## A rounded slab 1 x 1 x 1 around its middle: coloured front, darker sides, ink rim. Vertex colour: r = how much of the colour, 0 = ink.
static func slab() -> ArrayMesh:
	if _slab:
		return _slab
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer: PackedVector2Array = _round(0.5, 0.16)
	var inner: PackedVector2Array = _round(0.5 - RIM, 0.13)
	var n: int = outer.size()
	for i: int in n:
		var k: int = (i + 1) % n
		var a := Vector3(outer[i].x, outer[i].y, 0.5)
		var b := Vector3(outer[k].x, outer[k].y, 0.5)
		var c := Vector3(inner[k].x, inner[k].y, 0.5)
		var d := Vector3(inner[i].x, inner[i].y, 0.5)
		var ink := Color(0.0, 0, 0)
		_quad(st, [a, b, c, d], ink)
		_tri(st, [d, c, Vector3(0, 0, 0.5)], Color(1.0, 0, 0))
		var low: float = 0.62 + 0.2 * outer[i].y
		_quad(st, [a - Vector3(0, 0, 1), b - Vector3(0, 0, 1), b, a], Color(low, 0, 0))
	_slab = st.commit()
	return _slab

static func _round(half: float, corner: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for q: int in 4:
		var m: Vector2 = Vector2.from_angle(PI * (0.25 + 0.5 * q)) * (half - corner) * sqrt(2.0)
		for s: int in 4:
			out.append(m + Vector2.from_angle(PI * 0.5 * (q + s / 3.0)) * corner)
	return out

static func _tri(st: SurfaceTool, p: Array[Vector3], c: Color) -> void:
	for v: Vector3 in [p[0], p[2], p[1]]:
		st.set_color(c)
		st.add_vertex(v)

static func _quad(st: SurfaceTool, p: Array[Vector3], c: Color) -> void:
	_tri(st, [p[0], p[1], p[2]], c)
	_tri(st, [p[0], p[2], p[3]], c)

static func paint(c: Color) -> ShaderMaterial:
	var key: int = c.to_rgba32()
	if not _paints.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://world/view/spot_tile.gdshader")
		m.set_shader_parameter("tone", c)
		_paints[key] = m
	return _paints[key]
