class_name CardFaces
extends SubViewport
## Draws every card of the Banned Deck once into one picture: portrait, name, kind, all from data/cards.json, so a new name needs no new art.
## CardFaces.card(view) gives a card to hold up: 1 high, front towards +Z.

const W := 256
const H := 358
const COLS := 5
const ROWS := 5
const PAPER := Color("fff1c3")
const INK := Color("211e37")
const KIND := {"small": [Color("16705e"), Color("64edac")], "big": [Color("753888"), Color("ff81d3")],
	"trick": [Color("284291"), Color("63d8fe")], "trap": [Color("ae4c25"), Color("ffbe46")], "page": [Color("9f6334"), Color("ffe490")]}
const WORLD := preload("res://client/toys/shaders/card.gdshader")
const VIEW := preload("res://client/toys/shaders/card_view.gdshader")

static var _mesh: ArrayMesh = null
static var world_mat: ShaderMaterial = null
static var view_mat: ShaderMaterial = null

func setup() -> void:
	name = "CardFaces"
	size = Vector2i(W * COLS, H * ROWS)
	disable_3d = true
	transparent_bg = false
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var sheet := Sheet.new()
	sheet.size = Vector2(size)
	add_child(sheet)
	world_mat = ShaderMaterial.new()
	world_mat.shader = WORLD
	view_mat = ShaderMaterial.new()
	view_mat.shader = VIEW
	for m: ShaderMaterial in [world_mat, view_mat]:
		m.set_shader_parameter("faces", get_texture())
		m.set_shader_parameter("cells", Vector2(COLS, ROWS))

static func index(id: String) -> int:
	return int(Data.row("cards", id).get("ix", 0))

static func ink(id: String) -> Color:
	return (KIND.get(str(Data.row("cards", id).get("kind", "trick")), KIND["trick"]) as Array)[1]

static func card(view: bool) -> MeshInstance3D:
	if _mesh == null:
		_mesh = _build()
	var m := MeshInstance3D.new()
	m.mesh = _mesh
	m.material_override = view_mat if view else world_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 3.0
	m.visible = false
	return m

static func _build() -> ArrayMesh:
	var w: float = 0.5 * W / H
	var r: float = 0.045
	var rim := PackedVector2Array()
	for q: int in 4:
		var c := Vector2((w - r) * (1.0 if q in [0, 3] else -1.0), (0.5 - r) * (1.0 if q < 2 else -1.0))
		for i: int in 5:
			rim.append(c + Vector2.from_angle((q + i / 4.0) * PI * 0.5) * r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = rim.size()
	for i: int in n:
		var a: Vector2 = rim[i]
		var b: Vector2 = rim[(i + 1) % n]
		for s: float in [1.0, -1.0]:
			for p: Vector2 in ([Vector2.ZERO, b, a] if s > 0.0 else [Vector2.ZERO, a, b]):
				st.set_normal(Vector3(0.0, 0.0, s))
				st.set_uv(Vector2(0.5 + p.x * s / (w * 2.0), 0.5 - p.y))
				st.set_uv2(Vector2(1.0 if s > 0.0 else 0.0, 0.0))
				st.add_vertex(Vector3(p.x, p.y, 0.009 * s))
		var out := Vector3(a.x + b.x, a.y + b.y, 0.0).normalized()
		for v: Array in [[a, 1.0], [b, 1.0], [b, -1.0], [a, 1.0], [b, -1.0], [a, -1.0]]:
			st.set_normal(out)
			st.set_uv(Vector2(0.5, 0.5))
			st.set_uv2(Vector2(0.5, 0.0))
			st.add_vertex(Vector3((v[0] as Vector2).x, (v[0] as Vector2).y, 0.009 * float(v[1])))
	return st.commit()

static func forget() -> void:
	_mesh = null
	world_mat = null
	view_mat = null

class Sheet:
	extends Control
	var _big: Font = load("res://assets/fonts/LondrinaSolid-Black.ttf")
	var _keep: Array[Texture2D] = []   # drawn after _draw returns, so somebody has to hold them
	var _small: Font = load("res://assets/fonts/AtkinsonHyperlegibleNext.ttf")

	func _box(r: Rect2, c: Color, round_: int, border: int = 0, bc: Color = INK) -> void:
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.set_corner_radius_all(round_)
		s.set_border_width_all(border)
		s.border_color = bc
		draw_style_box(s, r)

	func _fit(f: Font, text: String, width: float, most: int) -> int:
		var n: int = most
		while n > 12 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > width:
			n -= 1
		return n

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		var table: Dictionary = Data.t("cards")
		for id: String in table:
			if table[id] is Dictionary and (table[id] as Dictionary).has("ix"):
				var ix: int = int(table[id]["ix"])
				_face(id, table[id], Vector2(ix % COLS * W, int(ix / COLS) * H))
		for i: int in 10:
			var o := Vector2((i + 13) % COLS * W, int((i + 13) / COLS) * H)
			draw_rect(Rect2(o, Vector2(W, H)), INK)
			draw_string(_big, o + Vector2(0, 298), str(i), HORIZONTAL_ALIGNMENT_CENTER, W, 338, Color("ffe68e"))
		_back(Vector2((COLS - 1) * W, (ROWS - 1) * H))

	func _face(id: String, row: Dictionary, o: Vector2) -> void:
		var pal: Array = KIND.get(str(row.get("kind", "trick")), KIND["trick"])
		_box(Rect2(o + Vector2(9, 9), Vector2(W - 18, H - 18)), pal[0], 16, 4)
		# a stage with rays behind the portrait
		var stage := Rect2(o + Vector2(17, 80), Vector2(W - 34, 188))
		_box(stage, pal[1], 8)
		var mid: Vector2 = stage.get_center() + Vector2(0, 26)
		for i: int in 9:
			var a: float = PI + (i + 0.1) * PI / 9.0
			var pts := PackedVector2Array([mid, mid + Vector2.from_angle(a) * 118.0, mid + Vector2.from_angle(a + PI / 18.0) * 118.0])
			for k: int in 3:
				pts[k] = pts[k].clamp(stage.position, stage.end)
			if absf((pts[1] - pts[0]).cross(pts[2] - pts[0])) > 4.0:
				draw_colored_polygon(pts, Color(1, 1, 1, 0.22))
		var path: String = "res://assets/textures/toys/card_%s.png" % id
		if ResourceLoader.exists(path):
			_keep.append(load(path))
			draw_texture_rect(_keep[-1], Rect2(o + Vector2(9, 85), Vector2(238, 178.5)), false)
		else:
			push_warning("no portrait for card " + id)
			draw_circle(mid, 50.0, PAPER)
		_box(stage.grow(2), Color(0, 0, 0, 0), 9, 4)
		var title: String = str(row.get("short", row.name)).to_upper()
		_box(Rect2(o + Vector2(14, 14), Vector2(W - 28, 60)), PAPER, 10, 3)
		var n: int = _fit(_big, title, W - 40.0, 52)
		draw_string(_big, o + Vector2(20, 44 + n * 0.36), title, HORIZONTAL_ALIGNMENT_CENTER, W - 40.0, n, INK)
		var c := o + Vector2(52, 306)
		match str(row.kind):
			"trap": draw_colored_polygon(PackedVector2Array([c + Vector2(0, -29), c + Vector2(27, 23), c + Vector2(-27, 23)]), PAPER)
			"trick": draw_colored_polygon(PackedVector2Array([c + Vector2(0, -30), c + Vector2(22, 0), c + Vector2(0, 30), c + Vector2(-22, 0)]), PAPER)
			"small", "big":
				draw_circle(c + Vector2(0, 8), 18, PAPER)
				for x: int in [-1, 0, 1]:
					draw_circle(c + Vector2(x * 19, -13 if x else -21), 8, PAPER)
			_: draw_rect(Rect2(c - Vector2(16, 22), Vector2(32, 44)), PAPER)
		draw_string(_big, o + Vector2(82, 324), Data.text("toys.kind_" + str(row.kind)).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 148, 48, PAPER)

	func _back(o: Vector2) -> void:
		_box(Rect2(o + Vector2(9, 9), Vector2(W - 18, H - 18)), Color("5b3aa8"), 16, 4)
		_box(Rect2(o + Vector2(24, 24), Vector2(W - 48, H - 48)), Color("7d55d8"), 12, 4, Color("ffb730"))
		var c: Vector2 = o + Vector2(W, H) * 0.5
		for i: int in 12:
			draw_line(c + Vector2.from_angle(i * TAU / 12.0) * 62.0, c + Vector2.from_angle(i * TAU / 12.0) * 84.0, Color("ffb730"), 7.0)
		draw_circle(c, 56.0, INK)
		draw_circle(c, 50.0, PAPER)
		for s: float in [-1.0, 1.0]: # the face of a bad idea
			draw_circle(c + Vector2(18 * s, -10), 12.0, INK)
			draw_circle(c + Vector2(18 * s + 4, -14), 4.0, Color.WHITE)
		draw_arc(c + Vector2(0, 6), 26.0, 0.3, PI - 0.3, 14, INK, 7.0)
		var t: String = Data.text("toys.deck").to_upper()
		for up: float in [0.0, 1.0]:
			draw_set_transform(c, PI * up)
			draw_string(_big, Vector2(-80, 132), t, HORIZONTAL_ALIGNMENT_CENTER, 160.0, _fit(_big, t, 160.0, 34), PAPER)
		draw_set_transform(Vector2.ZERO)
