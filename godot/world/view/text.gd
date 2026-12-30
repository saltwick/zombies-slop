class_name WorldText
extends RefCounted
## Painted lettering in the world: door signs and price tags as labels that can change, everything else as letters of the kit (letters.glb) that cost no draw call.

const FONT := "res://assets/fonts/LondrinaSolid-Black.ttf"
const INK := Color("#1c1420")

## `size` = height of a line in metres. Readable from `reach` metres.
static func label(text: String, size: float, color: Color, billboard: bool = false, reach: float = 22.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = load(FONT)
	l.font_size = 96
	l.pixel_size = size / 120.0
	l.modulate = color
	l.outline_size = 34
	l.outline_modulate = INK
	l.line_spacing = -21.0
	l.double_sided = false
	l.shaded = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED          # soft edges: cut letters crumble at 15 m
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.visibility_range_end = reach
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	return l

const GAP := 0.075                      # between letters, in heights of a capital
const SPACE := 0.32
const LINE := 1.42

## Puts words into the static world, centred on `at`, facing its +z. code: glow as in world.gdshader, 0 = paint. A `side` colour makes them solid.
## Gives back how wide and high they are.
static func stamp(bin: MeshBin, text: String, height: float, at: Transform3D, color: Color, code: float = 0.0, side: Color = Color.TRANSPARENT) -> Vector2:
	var lines: PackedStringArray = text.to_upper().split("\n")
	var wide: float = 0.0
	var solid: bool = side.a > 0.0
	for k: int in lines.size():
		var w: float = width(lines[k])
		wide = maxf(wide, w)
		var x: float = -w * 0.5
		var y: float = ((lines.size() - 1) * 0.5 - k) * LINE - 0.5
		for c: String in lines[k]:
			var id: int = c.unicode_at(0)
			var face: ArrayMesh = WorldKit.mesh("letters", "f%d" % id)
			if face == null:
				x += SPACE
				continue
			var box: AABB = face.get_aabb()
			var to := Transform3D(Basis.from_scale(Vector3.ONE * height), Vector3(x - box.position.x, y, 0) * height)
			if solid:
				var body: ArrayMesh = WorldKit.mesh("letters", "s%d" % id)
				bin.stamp_arrays("s%d%s" % [id, side.to_html()], _painted.bind(body, side, 0.0), at * to)
				to.origin.z += body.get_aabb().size.z * height
			bin.stamp_arrays("f%d%s%.2f" % [id, color.to_html(), code], _painted.bind(face, color, code), at * to)
			x += box.size.x + GAP
	return Vector2(wide, (lines.size() - 1) * LINE + 1.0) * height

## Width of a line whose capitals are 1 m high.
static func width(line: String) -> float:
	var w: float = -GAP
	for c: String in line.to_upper():
		var face: ArrayMesh = WorldKit.mesh("letters", "f%d" % c.unicode_at(0))
		w += face.get_aabb().size.x + GAP if face else SPACE
	return maxf(w, 0.0)

static func _painted(mesh: ArrayMesh, color: Color, code: float) -> Array:
	var a: Array = mesh.surface_get_arrays(0)
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var c: PackedColorArray = []
	c.resize(n)
	c.fill(color)
	var u: PackedVector2Array = []
	u.resize(n)
	u.fill(Vector2(0, code))
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV2] = u
	return a
