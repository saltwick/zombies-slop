class_name WorldSetPieces
extends RefCounted
## The big things of a room: pools, the sea with its ships, hanging fish, carousels, plumbing, the whirlpool. The carousel stands on its map collider.

var dress: WorldDressing
var shell: WorldShell
var g: MapGrid
var bin: MeshBin
var root: Node3D
var mats: WorldMats
var glows: Array[Dictionary] = []         # light the pieces give, for WorldLights
var spinners: Array[MeshInstance3D] = []

func build(d: WorldDressing) -> void:
	dress = d
	shell = d.shell
	g = d.g
	bin = d.bin
	root = d.root
	mats = d.mats
	_waters()
	_sea()
	_sets()

# ---- water

func _waters() -> void:
	for w: Dictionary in g.waters:
		var mi := water(Vector2(w["x0"], w["z0"]) * 2.0, Vector2(float(w["x1"]) + 1.0, float(w["z1"]) + 1.0) * 2.0, w["level"])
		mi.name = "water_" + str(w.get("id", ""))
		mi.set_meta("water", w)
		if w.get("id") == "tide":
			# The shallow wash reaches the planks. Let the outer ripples dip below them.
			var plane: PlaneMesh = mi.mesh
			plane.subdivide_width = 32
			plane.subdivide_depth = 48
			mi.set_instance_shader_parameter("wash", 1.0)

func water(a: Vector2, b: Vector2, level: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = b - a
	p.subdivide_width = clampi(int(p.size.x), 0, 40)
	p.subdivide_depth = clampi(int(p.size.y), 0, 40)
	mi.mesh = p
	mi.position = Vector3((a.x + b.x) * 0.5, level, (a.y + b.y) * 0.5)
	mi.material_override = mats.water
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi

## Rooms with "sea": a low quay on one side (shell.sea), behind it water to the horizon with ships and buoys.
func _sea() -> void:
	for room: String in shell.sea:
		var d: int = shell.sea[room]
		bin.room = shell.room_ix(room)
		var dir := Vector3(WorldShell.DIRS[d].x, 0, WorldShell.DIRS[d].y)
		var side := Vector3(-dir.z, 0, dir.x)
		var r: Dictionary = dress._room_rect(room)
		var mid := Vector3((float(r["x0"]) + float(r["x1"]) + 1.0), float(g.rooms[room]["h"]), (float(r["z0"]) + float(r["z1"]) + 1.0))
		var half := Vector3((float(r["x1"]) - float(r["x0"]) + 1.0), 0, (float(r["z1"]) - float(r["z0"]) + 1.0))
		var edge: Vector3 = mid + dir * absf(half.dot(dir))
		var long: float = absf(half.dot(side))
		var a := edge - side * 320.0
		var b := edge + dir * 320.0 + side * 320.0
		var sea: MeshInstance3D = water(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(maxf(a.x, b.x), maxf(a.z, b.z)), mid.y - 0.9)
		sea.material_override = mats.sea
		var yaw: float = atan2(-dir.x, -dir.z)
		bin.put("sets", "ship", edge + dir * 27.0 - side * (long * 0.35) + Vector3(0, -1.6, 0), yaw + 0.25)
		bin.put("sets", "ship", edge + dir * 44.0 + side * (long * 1.0) + Vector3(0, -1.6, 0), yaw - 0.4, Vector3.ONE * 0.8)
		for k: int in 5:
			var p: Vector3 = edge + dir * (4.5 + WorldShell.hash01(k, 3) * 14.0) + side * ((WorldShell.hash01(k, 5) - 0.5) * 2.2 * long) + Vector3(0, -1.05, 0)
			var part: String = ["buoy", "barrel", "crate_s", "crate_s", "buoy"][k]
			if part == "buoy" and WorldKit.has_prop("buoy"):
				bin.stamp(WorldKit.prop("buoy"), Transform3D(Basis(Vector3(0.2, 0.9, 0.1).normalized(), k * 1.3), p))
			else:
				bin.put("common", part, p, k * 1.1)
		_boats(edge, dir, side, long)
		bin.halo(edge + dir * 27.0 - side * (long * 0.35) + Vector3(0, 7.0, 0), 2.6, Color("#ffbf5e"), 0.5, 1.0)

func _boats(edge: Vector3, dir: Vector3, side: Vector3, long: float) -> void:
	var boat: ArrayMesh = WorldKit.prop("boat") if WorldKit.has_prop("boat") else null
	if boat == null:
		return
	var count := mini(3, maxi(1, floori(long * 2.0 / 5.0)))
	for k: int in count:
		var berth := edge + dir * (5.6 if k == 1 else 3.5) + side * ((k - (count - 1) * 0.5) * long * 0.62)
		for w: Dictionary in g.windows.values():
			if berth.distance_to(w.face) < 5.5:
				berth += dir * 3.0
		bin.stamp(boat, Transform3D(Basis(Vector3.UP, atan2(side.x, side.z) + (WorldShell.hash01(k, 9) - 0.5) * 0.5) * Basis.from_scale(Vector3.ONE * 1.25), berth + Vector3(0, -1.15, 0)))

# ---- set pieces

const SIDES := {"n": Vector3(0, 0, -1), "s": Vector3(0, 0, 1), "e": Vector3(1, 0, 0), "w": Vector3(-1, 0, 0)}

## themes.json "sets", one dictionary each: part (sets/ or common/), at: "mid" or a wall "n".."w", out: metres behind that wall (below 0 = into the room),
## along: sideways, y: over the floor, scale, yaw and tilt in degrees, spin: turns with power (radians a second, axis "y" or "z"),
## glow: [colour, energy, range, y offset] light it gives, need: only rooms at least that wide (cells), rope: hangs on a rod up to the ceiling.
## baked: true = the glow is only in the baked light, it takes no real lamp. In rooms.json also: pos: [x, y, z] in the map instead of at/out/along/y, size: [x, y, z] stretches, roll: degrees it leans sideways,
## wall: [cell x, cell z, side 0..3 = +x -x +z -z] only when that side is closed (variants open some), words: lettering, see _words,
## carpet: [x0, z0, x1, z1] with color: a runner on the floor. An entry with only pos and glow is light from nowhere.
func _sets() -> void:
	for room: String in g.rooms:
		var r: Dictionary = dress._room_rect(room)
		bin.room = shell.room_ix(room)
		var mid := Vector3((float(r["x0"]) + float(r["x1"]) + 1.0), float(g.rooms[room]["h"]), (float(r["z0"]) + float(r["z1"]) + 1.0))
		var half := Vector3((float(r["x1"]) - float(r["x0"]) + 1.0), 0, (float(r["z1"]) - float(r["z0"]) + 1.0))
		for e: Dictionary in shell.theme_of(room).get("sets", []):
			if minf(half.x, half.z) < float(e.get("need", 0.0)):
				continue
			var dir: Vector3 = SIDES.get(str(e.get("at", "mid")), Vector3.ZERO)
			var side := Vector3(-dir.z, 0, dir.x) if dir != Vector3.ZERO else Vector3(1, 0, 0)
			var at: Vector3 = mid + dir * (absf(half.dot(dir)) + float(e.get("out", 0.0))) + side * float(e.get("along", 0.0))
			at.y += float(e.get("y", 0.0))
			if e.get("part") == "carousel":
				if not g.carousel:
					continue
				at = g.carousel.center
				at.y = float(g.rooms[room]["h"])
			if e.has("pos"):
				at = MapCompiler.vec(e["pos"])
			if e.has("wall") and not _closed(e["wall"], at.y):
				continue
			var yaw: float = (atan2(-dir.x, -dir.z) if dir != Vector3.ZERO else 0.0) + deg_to_rad(float(e.get("yaw", 0.0)))
			var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(float(e.get("tilt", 0.0)))) * Basis(Vector3.BACK, deg_to_rad(float(e.get("roll", 0.0))))
			var tf := Transform3D(turn * Basis.from_scale(MapCompiler.vec(e["size"]) if e.has("size") else Vector3.ONE * float(e.get("scale", 1.0))), at)
			if e.has("carpet"):
				_carpet(e["carpet"], float(g.rooms[room]["h"]), Color(str(e["color"])))
				continue
			if not e.has("part") and not e.has("words"):       # only light
				_glow(room, e, at)
				continue
			if e.has("words"):
				_words(e, Transform3D(turn, at))
				_glow(room, e, at)
				continue
			if e["part"] == "whirlpool":
				_whirlpool(at, float(e.get("radius", 20.0)))
				continue
			if e.part in ["flamingo", "swag", "gravypipe", "keyrack", "hood", "storey0", "storey1", "storey2", "bamboo", "bigbook", "bigtankard"]:
				shell.reserved.append((tf * WorldKit.find(e.part).get_aabb()).grow(0.1))
			if e.part == "washline":
				for end: int in [-1, 1]:
					var hook: Vector3 = tf * Vector3(end * 3, 0, 0)
					bin.put("common", "rod", hook, 0.0, Vector3(1.6, g.ceil_at(hook) - hook.y, 1.6))
			if e.has("spin") or e["part"] == "carousel":
				_spinner(WorldKit.find(e["part"]), tf, e)
			else:
				bin.stamp(WorldKit.find(e["part"]), tf)
			if e.get("rope", false):
				var hook := tf * Vector3(0, -1.05, 0) if e.part == "bigbook" else at
				bin.put("common", "rod", hook, 0.0, Vector3(2.5, maxf(g.ceil_at(hook) - hook.y, 0.1), 2.5))
			_glow(room, e, at)

func _glow(room: String, e: Dictionary, at: Vector3) -> void:
	if not e.has("glow"):
		return
	var l: Array = e["glow"]
	glows.append({"room": room, "pos": at + Vector3(0, float(l[3]), 0), "color": Color(str(l[0])).lerp(Color.WHITE, 0.15).srgb_to_linear(), "tint": Color(str(l[0])), "energy": float(l[1]), "range": float(l[2]), "power": not bool(e.get("always", false)), "light": null, "bare": true, "baked": bool(e.get("baked", false))})

## A runner: [x0, z0, x1, z1] in metres, with a paler border.
func _carpet(r: Array, h: float, color: Color) -> void:
	var a := Vector3(r[0], h + 0.012, r[1])
	var b := Vector3(r[2], h + 0.012, r[3])
	dress._rug_quad(a, b, Color("#c9a25a"), "canvas")
	dress._rug_quad(a + Vector3(0.14, 0.006, 0.14), b - Vector3(0.14, -0.006, 0.14), color, "rug")

func _closed(w: Array, y: float) -> bool:
	var i: int = int(w[1]) * g.width + int(w[0])
	for s: int in range(g.cell_first[i], g.cell_first[i] + g.cell_count[i]):
		if y >= shell.base[s] - 0.6 and y < shell.top_of(s) and shell.wall_at.has(Vector2i(s, int(w[2]))):
			return true
	return false

## Lettering of a set entry: words (lines cut by \n), height of a capital in metres, color, code (glow, see world.gdshader; none = paint), solid with side colour,
## tall: stretched upwards (paint on a floor is read from far off, very flat),
## board: a kit part of 1 x 1 m behind it, pad: how far that sticks out.
func _words(e: Dictionary, at: Transform3D) -> void:
	var h: float = float(e.get("height", 0.4))
	var tall: float = float(e.get("tall", 1.0))
	var box: Vector2 = WorldText.stamp(bin, str(e["words"]), h, at.scaled_local(Vector3(1, tall, 1)).translated_local(Vector3(0, 0, 0.075 if e.has("board") else 0.0)), Color(str(e.get("color", "#ffe7b8"))), float(e.get("code", 0.0)), Color(str(e["side"])) if e.has("side") else Color.TRANSPARENT)
	if absf(at.basis.z.y) < 0.1:
		var padding: float = float(e.get("pad", h * 0.55))
		shell.reserve(at.origin, Vector3(box.x + padding * 2, box.y + padding * 2, 1.15), at.basis.get_euler().y)
	if e.has("board"):
		var pad: float = float(e.get("pad", h * 0.55))
		bin.stamp(WorldKit.find(str(e["board"])), at * Transform3D(Basis.from_scale(Vector3(box.x + pad * 2.0, box.y + pad * 2.0, 1.0)), Vector3.ZERO))

func _spinner(mesh: ArrayMesh, tf: Transform3D, e: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mats.world
	mi.transform = tf
	mi.set_meta("room", bin.room)
	if e["part"] == "carousel":
		mi.set_meta("carousel", true)
	else:
		mi.set_meta("spin", float(e["spin"]))
	mi.set_meta("axis", Vector3.BACK if str(e.get("axis", "y")) == "z" else Vector3.UP)
	root.add_child(mi)
	spinners.append(mi)

## The plughole from below: a disc of turning water overhead whose middle hangs down as a funnel.
func _whirlpool(at: Vector3, radius: float) -> void:
	bin.put("sets", "overflow_rim", at)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 22
	const SEGS := 48
	for k: int in RINGS + 1:
		var r: float = lerpf(0.0, radius, pow(k / float(RINGS), 1.7))
		var y: float = -5.0 * exp(-r * r / 18.0)
		for j: int in SEGS + 1:
			var a: float = TAU * (j % SEGS) / SEGS
			st.set_normal(Vector3(0, -1, 0))
			st.add_vertex(Vector3(cos(a) * r, y, sin(a) * r))
	for k: int in RINGS:
		for j: int in SEGS:
			var i: int = k * (SEGS + 1) + j
			for v: int in [i, i + 1, i + SEGS + 1, i + 1, i + SEGS + 2, i + SEGS + 1]:
				st.add_index(v)
	var mi := MeshInstance3D.new()
	mi.name = "whirlpool"
	mi.mesh = st.commit()
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("room", bin.room)
	mi.set_meta("spin", 0.0)             # listed with the spinners so it hides with its room; the shader turns it
	mi.set_meta("axis", Vector3.UP)
	var m: ShaderMaterial = mats.make("water")
	m.set_shader_parameter("swirl", 1.0)
	m.set_shader_parameter("shallow", Color("#3fb4b8"))
	m.set_shader_parameter("deep", Color("#0f4660"))
	mi.material_override = m
	root.add_child(mi)
	spinners.append(mi)
