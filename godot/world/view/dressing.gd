class_name WorldDressing
extends RefCounted
## Fills the rooms: furniture the map made solid, small clutter along the walls, things on walls and overhead, rugs. Water and big pieces: set_pieces.gd.
## Everything is seeded by cell, so all players see the same mess. Only map furniture has collision, so nothing big stands in the way.

## Heights the kit furniture was built for. Taller map blocks stretch or stack.
const NOMINAL := {"table": 0.9, "bar": 1.2, "crate": 1.4, "coffin": 1.0, "vat": 2.4, "bed": 0.8, "surgery": 1.0, "bookshelf": 3.0, "stack": 2.7, "barrels": 1.4,
	"boat": 1.0, "chips": 1.0, "washer": 1.8, "hob": 0.95, "drum": 1.2, "sofa": 1.0,
	"reception": 1.1, "hottub": 1.3, "lockers": 1.8, "luggage": 1.9}
const TURNS: Array[String] = ["table", "crate", "vat", "barrels", "boat", "drum", "chips"]
const BIG: Array[String] = ["barrel", "crate_s", "planter", "chair", "suitcase", "sack", "stool"]
## What the "Show small plants" setting leaves out.
const PLANTS: Array[String] = ["tuft", "tuft2", "mushrooms", "ivy", "planter"]
const WALL_Y := {"shelf": 1.95, "frame": 2.35, "clock": 2.7, "sign": 2.5, "poster": 2.05, "buoy": 1.8, "ivy": 1.9}

var shell: WorldShell
var trims: WorldTrims
var g: MapGrid
var bin: MeshBin
var density: float = 1.0
var foliage: bool = true
var root: Node3D
var mats: WorldMats
var glows: Array[Dictionary] = []         # light of bulb strings and set pieces, for WorldLights
var spinners: Array[MeshInstance3D] = []

func build(s: WorldShell, t: WorldTrims, parent: Node3D, m: WorldMats) -> void:
	trims = t
	shell = s
	g = shell.g
	bin = shell.bin
	root = parent
	mats = m
	var big := WorldSetPieces.new()
	big.build(self)
	glows.append_array(big.glows)
	spinners.append_array(big.spinners)
	trims.build(shell)
	_furniture()
	_colliders()
	_rugs()
	_along_walls()
	_marks()
	_box_spots()
	_banners()
	_open_floor()
	_overhead()
	_map_decor()
	_hazard_sources()

func _roll(a: int, b: int) -> float:
	return WorldShell.hash01(a, b)

# ---- map furniture

func _furniture() -> void:
	var arcade: Dictionary = {}
	var kinds: Dictionary = {}
	for p: Dictionary in g.props:
		kinds[p["pos"]] = str(p["kind"])
	for p: Dictionary in g.props:
		var kind: String = str(p["kind"])
		var at: Vector3 = p["pos"]
		var h: float = p["h"]
		var c := Vector2i(floori(at.x * 0.5), floori(at.z * 0.5))
		var cell: int = c.y * g.width + c.x
		var on: int = g.node_at(at + Vector3.UP * h) if g.cell_count[cell] else -1    # its own storey, not the cellar below: rooms out of sight are hidden
		bin.room = g.span_room[on] if on >= 0 else -1
		var yaw: float = floorf(_roll(cell, 71) * 4.0) * PI * 0.5 if TURNS.has(kind) else 0.0
		if kinds.get(at + Vector3.BACK * 2.0, "") == kind or kinds.get(at - Vector3.BACK * 2.0, "") == kind:
			yaw = PI * 0.5                             # a row that runs along z
		elif not TURNS.has(kind):                      # back to the nearest wall
			for d: int in 4:
				if on >= 0 and shell.wall_at.has(Vector2i(on, d)):
					yaw = atan2(-WorldShell.DIRS[d].x, -WorldShell.DIRS[d].y)
		if kind == "game":
			var along: int = c.y if yaw == PI * 0.5 else c.x
			var across: int = c.x if yaw == PI * 0.5 else c.y
			if not arcade.has(bin.room):
				arcade[bin.room] = SurfaceTool.new()
				arcade[bin.room].begin(Mesh.PRIMITIVE_TRIANGLES)
			var st: SurfaceTool = arcade[bin.room]
			for side: int in 2:
				var basis := Basis(Vector3.UP, yaw + side * PI).scaled(Vector3(1, h * 0.5, 1))
				for seat: int in 2:
					var game: int = posmod(2 * along + across - 1 + seat, 6) + 6 * side
					var pose := Transform3D(basis, at + basis.x * (seat - 0.5))
					bin.stamp(WorldKit.mesh("common", "game%d" % game), pose)
					st.append_from(WorldKit.mesh("common", "game_art%d" % game), 0, pose)
			continue
		var swap: Dictionary = shell.theme_of(g.room_ids[g.span_room[on]]).get("swap", {}) if on >= 0 else {}
		var part: String = str(swap.get(kind, kind))
		if part == "luggage" and (c.x + c.y) % 2:
			part = "luggage_sport"
		var mesh: ArrayMesh = WorldKit.prop("boat") if kind == "boat" and WorldKit.has_prop("boat") else WorldKit.find(part)
		if mesh == null and kind != "":
			part = "crate"
			mesh = WorldKit.mesh("common", part)
		var nominal: float = NOMINAL.get(part, maxf(mesh.get_aabb().size.y, 0.1) if mesh else 1.0)
		var stack: int = maxi(1, roundi(h / nominal))
		for k: int in stack:
			bin.stamp(mesh, Transform3D(Basis(Vector3.UP, yaw + k * 0.2) * Basis.from_scale(Vector3(1.0 - k * 0.12, h / stack / nominal, 1.0 - k * 0.12)), at + Vector3(0, k * h / stack, 0)))
		if WorldKit.has("common", part + "_top"):
			bin.put("common", part + "_top", at + Vector3(0, h, 0), yaw)
		elif WorldKit.has("landmarks", part + "_top0"):         # four different things lie on it, in turn
			bin.put("landmarks", part + "_top%d" % posmod(c.x + c.y, 4), at + Vector3(0, h, 0), yaw)

	# One animated surface per room, hidden with the other moving set pieces.
	for room: int in arcade:
		var material := mats.make("arcade")
		material.set_shader_parameter("atlas", load("res://assets/textures/arcade.png"))
		var face := MeshInstance3D.new()
		face.name = "arcade_%d" % room
		face.mesh = arcade[room].commit()
		face.material_override = material
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		face.set_meta("room", room)
		face.set_meta("spin", 0.0)
		face.set_meta("axis", Vector3.UP)
		root.add_child(face)
		spinners.append(face)

const STAND_IN := {"plank": ["common", "board0"]}      # looks nobody made a model for

## Solid things the map author placed by hand. `look` is a model name; without one a plain crate or barrel stands in.
func _colliders() -> void:
	for c: Dictionary in g.map.get("colliders", []):
		if c.get("off", false) or str(c.get("look", "")) == "none":
			continue
		var at: Vector3 = MapCompiler.vec(c["at"])
		var size: Vector3 = Vector3(float(c["r"]) * 2.0, float(c["h"]), float(c["r"]) * 2.0) if c.has("r") else Vector3(float(c["size"][0]), float(c["h"]), float(c["size"][1]))
		bin.room = shell.room_ix(g.room_at(at + Vector3(0, 0.1, 0)))
		var look := str(c.get("look", "barrel" if c.has("r") else "crate"))
		if look == "planks" and size.z > size.x:
			look = "sleepers"
		model_in(look, at, deg_to_rad(float(c.get("yaw", 0.0))), size)

## Fits a model into a box: shape kept when it is nearly right, stretched when it must fill the collider.
func model_in(look: String, at: Vector3, yaw: float, size: Vector3) -> void:
	var mesh: ArrayMesh = WorldKit.mesh(STAND_IN[look][0], STAND_IN[look][1]) if STAND_IN.has(look) else WorldKit.find(look)
	if mesh == null:
		mesh = WorldKit.mesh("common", "crate")
	if mesh == null:
		return
	var b: AABB = mesh.get_aabb()
	var k := Vector3(size.x / maxf(b.size.x, 0.05), size.y / maxf(b.size.y, 0.05), size.z / maxf(b.size.z, 0.05))
	var mean: float = pow(k.x * k.y * k.z, 1.0 / 3.0)
	for a: int in 3:
		k[a] = clampf(k[a], mean * 0.72, mean * 1.4)
	bin.stamp(mesh, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(k), at))

## `decor` rows of the map: {kind, pos, yaw, scale}. kind = a prop, a common kit part or a set piece.
func _map_decor() -> void:
	for d: Dictionary in g.decor:
		var kind: String = str(d["kind"])
		bin.room = shell.room_ix(g.room_at(d["pos"] + Vector3(0, 0.1, 0)))
		var k: float = float(d.get("scale", 1.0))
		var at := Transform3D(Basis(Vector3.UP, d["yaw"]) * Basis.from_scale(Vector3.ONE * k), d["pos"])
		bin.stamp(WorldKit.mesh(STAND_IN[kind][0], STAND_IN[kind][1]) if STAND_IN.has(kind) else WorldKit.find(kind), at)

## Only permanent map hazards get props. A spell leaves no furniture behind.
func _hazard_sources() -> void:
	for patch: Dictionary in g.surfaces:
		if patch.kind == "fire" and patch.get("ttl", 0.0) <= 0.0:
			var p: Vector3 = patch.pos
			bin.room = shell.room_ix(g.room_at(p + Vector3.UP * 0.1))
			bin.put("common", "laundry_fire", p, _roll(int(p.x), int(p.z)) * TAU)
	for slide: SlidePath in g.slides:
		if not slide.row.get("waxed", false):
			continue
		# Keep the crew's mop and warning sign clear of the boarding line.
		var back := -slide.flat_dir(0.0)
		var side := Vector3(back.z, 0, -back.x)
		var p := slide.top_at + back * 1.5 + side * 1.3
		var yaw := atan2(back.x, back.z)
		bin.room = shell.room_ix(g.room_at(p + Vector3.UP * 0.1))
		bin.put("common", "bucket", p, yaw, Vector3.ONE * 1.35)
		bin.put("common", "mop", p + Vector3.UP * 0.08, yaw)
		bin.put("common", "wetsign", p + back * 0.55 - side * 0.3, yaw - 0.25, Vector3.ONE * 1.35)

# ---- floor

func _room_rect(room: String) -> Dictionary:
	var r: Dictionary = g.rooms[room]
	return MapCompiler.rect((r["rects"] as Array)[0]) if r.has("rects") else r

## A carpet in the middle of the room: the biggest flat rectangle of free cells round the centre, in the colour themes.json gives it.
func _rugs() -> void:
	for room: String in g.rooms:
		var th: Dictionary = shell.theme_of(room)
		if str(th.get("rug", "")) == "":
			continue
		bin.room = shell.room_ix(room)
		var r: Dictionary = _room_rect(room)
		var cx: int = (int(r["x0"]) + int(r["x1"])) / 2
		var cz: int = (int(r["z0"]) + int(r["z1"])) / 2
		var h: float = float(g.rooms[room]["h"])
		var x0: int = cx
		var x1: int = cx
		var z0: int = cz
		var z1: int = cz
		var grown: bool = true
		while grown and (x1 - x0 < 4 or z1 - z0 < 4):
			grown = false
			for side: Array in [[-1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1]]:
				var a: Array[int] = [x0 + int(side[0]), z0 + int(side[1]), x1 + int(side[2]), z1 + int(side[3])]
				if a[2] - a[0] <= 4 and a[3] - a[1] <= 4 and _flat(a, h, room):
					x0 = a[0]
					z0 = a[1]
					x1 = a[2]
					z1 = a[3]
					grown = true
		if (x1 - x0) < 1 or (z1 - z0) < 1:
			continue
		var color := Color(str(th["rug"]))
		var a := Vector3(x0 * 2.0 + 0.35, h + 0.012, z0 * 2.0 + 0.35)
		var b := Vector3(x1 * 2.0 + 1.65, h + 0.012, z1 * 2.0 + 1.65)
		_rug_quad(a, b, color, "rug")
		_rug_quad(a + Vector3(0.28, 0.006, 0.28), b - Vector3(0.28, -0.006, 0.28), color * 0.72, "rug")
		_rug_quad(a + Vector3(0.42, 0.012, 0.42), b - Vector3(0.42, -0.012, 0.42), color * 1.08, "rug")

func _rug_quad(a: Vector3, b: Vector3, color: Color, layer: String) -> void:
	var x: float = a.x
	while x < b.x - 0.01:                            # small fields, so the pieces land in their own chunks
		var nx: float = minf(b.x, x + 2.0)
		var z: float = a.z
		while z < b.z - 0.01:
			var nz: float = minf(b.z, z + 2.0)
			bin.quad([Vector3(x, a.y, nz), Vector3(nx, a.y, nz), Vector3(nx, a.y, z), Vector3(x, a.y, z)], Vector3.UP, Color(color.r, color.g, color.b), WorldMats.layer(layer), [1.0, 1.0, 1.0, 1.0], [Vector2(x, nz), Vector2(nx, nz), Vector2(nx, z), Vector2(x, z)])
			z = nz
		x = nx

func _flat(a: Array[int], h: float, room: String) -> bool:
	for z: int in range(a[1], a[3] + 1):
		for x: int in range(a[0], a[2] + 1):
			var i: int = z * g.width + x
			if x < 0 or z < 0 or x >= g.width or z >= g.depth or g.cell_count[i] == 0 or g.span_dir[g.cell_first[i]] != 0 or absf(shell.base[g.cell_first[i]] - h) > 0.02 or g.room_ids[g.span_room[g.cell_first[i]]] != room:
				return false
	return true

# ---- along the walls

func _along_walls() -> void:
	var spots: Dictionary = {}
	for it: Dictionary in g.items.values():
		spots[floori(it["stand"].z * 0.5) * g.width + floori(it["stand"].x * 0.5)] = true
	for list: String in ["runes", "ducks"]:
		for q: Dictionary in g.quest.get(list, []):
			spots[floori(q["pos"].z * 0.5) * g.width + floori(q["pos"].x * 0.5)] = true
	for w: Dictionary in trims.free_walls:
		if shell.is_door(w["span"]) or w["sea"]:
			continue
		var th: Dictionary = shell.theme_of(w["room"])
		bin.room = shell.room_ix(w["room"])
		var seed_a: int = int(w["cell"]) * 4 + int(w["dir"])
		var foot := Vector3(w["pos"].x, w["lo"], w["pos"].z)
		var h: float = float(w["hi"]) - float(w["lo"])
		if h > 2.9 and minf(w.y[2], w.y[3]) - w.lo > 2.9 and not th.get("books", false):
			_wall_bit(th, foot, w, seed_a)
	for w: Dictionary in shell.walls:
		if w.sea or w["kind"] == WorldShell.HEADER or not w["level"] or w["window"] != "" or shell.is_door(w["span"]) or float(w["hi"]) - float(w["lo"]) < 1.2 or trims.busy.has(Vector2i(w["cell"], w["dir"])) or spots.has(int(w["cell"])):
			continue
		if shell.prop_cells.has(int(w["cell"])):
			continue
		bin.room = shell.room_ix(w["room"])
		_wall_clutter(shell.theme_of(w["room"]), w)

func _wall_bit(th: Dictionary, foot: Vector3, w: Dictionary, seed_a: int) -> void:
	var r: float = _roll(seed_a, 51)
	for e: Array in th.get("wallbits", []):
		r -= float(e[1]) * lerpf(0.5, 1.6, density)
		if r < 0.0:
			var part: String = e[0]
			if part == "shelf":
				shell.reserve(foot + Vector3.UP * 2.1, Vector3(1.7, 1.1, 1.15), w.yaw)
			if not foliage and PLANTS.has(part):
				return
			if part == "poster":
				_poster(foot + Vector3(0, WALL_Y[part], 0), w, seed_a)
				return
			var off: float = (_roll(seed_a, 52) - 0.5) * 0.14
			var side := Vector3(w["n"].z, 0, -w["n"].x)
			bin.put("common", part, foot + side * off + w["n"] * 0.05 + Vector3(0, float(WALL_Y.get(part, 2.0)), 0), w["yaw"])
			return

## Bills, one to three of them, each a little askew. The pictures are simple shapes in poster colours.
func _poster(at: Vector3, w: Dictionary, seed_a: int) -> void:
	var side := Vector3(w["n"].z, 0, -w["n"].x)
	var n: int = 1 + int(_roll(seed_a, 60) * 1.9)
	for k: int in n:
		var v: int = int(_roll(seed_a, 61 + k) * 5.99)
		var part: String = "poster%d" % v if WorldKit.has("common", "poster%d" % v) else "poster"
		var tilt: float = (_roll(seed_a, 70 + k) - 0.5) * 0.16
		var pos: Vector3 = at + side * ((k - (n - 1) * 0.5) * 0.54) + w["n"] * (0.012 + k * 0.004) + Vector3(0, (_roll(seed_a, 80 + k) - 0.5) * 0.35, 0)
		bin.stamp(WorldKit.mesh("common", part), Transform3D(Basis(Vector3.UP, w["yaw"]) * Basis(Vector3.BACK, tilt) * Basis.from_scale(Vector3.ONE * 0.8), pos))

func _wall_clutter(th: Dictionary, w: Dictionary) -> void:
	var seed_a: int = int(w["cell"]) * 4 + int(w["dir"])
	var side := Vector3(w["n"].z, 0, -w["n"].x)
	var foot := Vector3(w["pos"].x, w["lo"], w["pos"].z)
	var d: int = w["dir"]
	var corner: int = 0                              # -1/1: there is a wall on that side too, so big things may stand here
	if shell.wall_at.has(Vector2i(w["span"], [3, 2, 0, 1][d])):
		corner = -1
	elif shell.wall_at.has(Vector2i(w["span"], [2, 3, 1, 0][d])):
		corner = 1
	if corner != 0:
		side *= corner
	var tries: int = 2 if corner != 0 else 1
	for t: int in tries:
		var r: float = _roll(seed_a, 91 + t * 13) * (0.55 if corner != 0 else 1.0)
		for e: Array in th.get("clutter", []):
			var big: bool = BIG.has(e[0])
			if big and corner == 0:
				continue
			r -= float(e[1]) * (1.7 if big else 1.0) * density
			if r >= 0.0:
				continue
			var off: float = (0.62 - t * 0.55 if corner != 0 else (_roll(seed_a, 95 + t) - 0.5) * 1.5)
			if big and corner and th.kit == "pier":
				off -= 0.52
			var out: float = 0.42 if big else 0.27 + _roll(seed_a, 97 + t) * 0.12
			var k: float = 0.88 + _roll(seed_a, 99 + t) * 0.3
			if foliage or not PLANTS.has(e[0]):
				bin.put("common", e[0], foot + side * off + w["n"] * out, float(w["yaw"]) + (_roll(seed_a, 101 + t) - 0.5) * 1.6, Vector3.ONE * k)
			break
	if corner != 0 and WorldShell.hash01(seed_a, 111) < 0.10 * density and float(w["hi"]) - float(w["lo"]) > 3.0 and not shell.is_sky(w["span"]):
		var turn: float = PI if corner > 0 else -PI * 0.5
		bin.stamp(WorldKit.mesh("common", "spider"), Transform3D(Basis(Vector3.UP, w["yaw"]) * Basis(Vector3.BACK, turn), foot + side * 0.95 + Vector3(0, float(w["hi"]) - float(w["lo"]) - 0.4, 0) + w["n"] * 0.02))

## Flat paint under the 1.72 x 0.88 m plinth. When the claw machine walks away it uncovers the whole sign.
func _box_spots() -> void:
	for it: Dictionary in g.items_of("box"):
		bin.room = shell.room_ix(it["room"])
		var at := Transform3D(Basis(Vector3.UP, it["yaw"]), PropsView.position_of(it) + Vector3.UP * 0.012)
		# Paint the marker on the wall when its footprint straddles stair treads.
		if it.node >= 0 and g.span_dir[it.node] != 0:
			at.origin = it.pos - it.facing * 0.23 + Vector3.UP * 1.56
			at = at.rotated_local(Vector3.RIGHT, PI * 0.5)
		var paint := Color("#ffdf91")
		for sign: int in [-1, 1]:
			_stripe(at, 0, sign * 0.415, 1.72, 0.05, paint)
			_stripe(at, sign * 0.835, 0, 0.05, 0.78, paint)
			_stripe(at, sign * 0.53, 0, 0.33, 0.055, paint)
		var face := at.rotated_local(Vector3.RIGHT, -PI * 0.5)
		WorldText.stamp(bin, "?", 0.70, face, Color("#443344"))
		WorldText.stamp(bin, "?", 0.63, face.translated_local(Vector3(0, 0.015, 0.004)), Color("#fff1bd"))

func _stripe(at: Transform3D, x: float, z: float, w: float, h: float, color: Color) -> void:
	var p: Array[Vector3] = []
	var uv: Array[Vector2] = []
	for side: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var v := at * Vector3(x + side.x * w * 0.5, 0, z + side.y * h * 0.5)
		p.append(v)
		uv.append(Vector2(v.x, v.z))
	bin.quad(p, Vector3.UP, color, WorldMats.layer("paint"), [0.9, 1.0, 0.95, 0.8], uv)

## Paint and ironwork in the floor: a sign in the middle, lanes, drains, a stripe before raised floors. themes.json "marks": {mid, lane, drain, edge}.
func _marks() -> void:
	for room: String in g.rooms:
		var m: Dictionary = shell.theme_of(room).get("marks", {})
		if m.is_empty():
			continue
		bin.room = shell.room_ix(room)
		var r: Dictionary = _room_rect(room)
		var h: float = float(g.rooms[room]["h"])
		var spots: Array[Vector2i] = []
		var cx: int = (int(r["x0"]) + int(r["x1"]) + 1) / 2
		var cz: int = (int(r["z0"]) + int(r["z1"]) + 1) / 2
		if m.has("mid"):                                   # 3 x 3 cells of flat floor, as near to the middle as there are
			for ring: int in 4:
				for dz: int in range(-ring, ring + 1):
					for dx: int in range(-ring, ring + 1):
						if spots.is_empty() and maxi(absi(dx), absi(dz)) == ring and _flat([cx + dx - 1, cz + dz - 1, cx + dx + 1, cz + dz + 1], h, room) and not _prop_near(cx + dx, cz + dz):
							spots.append(Vector2i(cx + dx, cz + dz))
			for c: Vector2i in spots:
				bin.put("common", str(m["mid"]), Vector3(c.x * 2.0 + 1.0, h, c.y * 2.0 + 1.0), 0.0, Vector3(1.05, 1, 1.05))
		for z: int in range(int(r["z0"]), int(r["z1"]) + 1):
			for x: int in range(int(r["x0"]), int(r["x1"]) + 1):
				var i: int = z * g.width + x
				if not _flat([x, z, x, z], h, room) or shell.prop_cells.has(i):
					continue
				var at := Vector3(x * 2.0 + 1.0, h, z * 2.0 + 1.0)
				var wall_x: bool = x - int(r["x0"]) == 2 or int(r["x1"]) - x == 2
				if m.has("lane") and (wall_x and z - int(r["z0"]) >= 2 and int(r["z1"]) - z >= 2):
					bin.put("common", str(m["lane"]), at, 0.0)
				elif m.has("lane") and (z - int(r["z0"]) == 2 or int(r["z1"]) - z == 2) and x - int(r["x0"]) >= 2 and int(r["x1"]) - x >= 2:
					bin.put("common", str(m["lane"]), at, PI * 0.5)
				elif m.has("drain") and (x * 7 + z * 13) % 23 == 0 and (spots.is_empty() or Vector2(spots[0] - Vector2i(x, z)).length() > 2.2):
					bin.put("common", str(m["drain"]), at, 0.0 if (x + z) % 2 else PI * 0.5)
	for w: Dictionary in shell.walls:                       # the foot of every raised floor
		var e: String = str(shell.theme_of(w["room"]).get("marks", {}).get("edge", ""))
		if e != "" and w["kind"] == WorldShell.RISER and w["level"] and not w["thin"] and g.span_dir[w.span] == 0 and float(w["hi"]) - float(w["lo"]) < 4.6:
			bin.room = shell.room_ix(w["room"])
			bin.put("common", e, Vector3(w["pos"].x, w["lo"], w["pos"].z) + w["n"] * 0.45, w["yaw"])

func _prop_near(x: int, z: int) -> bool:
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if shell.prop_cells.has((z + dz) * g.width + x + dx):
				return true
	return false

## Tall walls get banners above the wall lamps, every third field.
func _banners() -> void:
	for w: Dictionary in shell.walls:
		var th: Dictionary = shell.theme_of(w["room"])
		var parts: Array = th.get("banners", [])
		if parts.is_empty() or w["kind"] != WorldShell.FULL or w["window"] != "" or w["sea"] or shell.is_door(w["span"]) or float(w["hi"]) - float(w["lo"]) < 7.4:
			continue
		var side := Vector3(w["n"].z, 0, -w["n"].x)
		var line: int = roundi((w["pos"].x if absf(side.x) > 0.5 else w["pos"].z) * 0.5 - 0.5)
		if line % 4 != 2:
			continue
		bin.room = shell.room_ix(w["room"])
		bin.put("sets", str(parts[(line / 4) % parts.size()]), Vector3(w["pos"].x, float(w["hi"]) - 0.75, w["pos"].z) + w["n"] * 0.05, w["yaw"])

## Flat litter in the middle of the room: nothing you could stumble over.
func _open_floor() -> void:
	for s: int in g.node_count():
		if shell.is_door(s) or g.span_flags[s] & MapGrid.SPAN_PROP or g.span_dir[s] != 0:
			continue
		var i: int = g.span_cell[s]
		var litter: Array = shell.theme_of(g.room_ids[g.span_room[s]]).get("litter", [])
		if litter.is_empty() or _roll(i, 201) > 0.16 * density:
			continue
		bin.room = g.span_room[s]
		var at := Vector3((i % g.width) * 2.0 + 0.5 + _roll(i, 203), shell.base[s], (i / g.width) * 2.0 + 0.5 + _roll(i, 204))
		var bit: String = str(litter[int(_roll(i, 202) * litter.size()) % litter.size()])
		if not foliage and PLANTS.has(bit):
			continue
		bin.put("common", bit, at, _roll(i, 205) * TAU, Vector3.ONE * (0.8 + _roll(i, 206) * 0.4))

# ---- overhead

func _overhead() -> void:
	for room: String in g.rooms:
		var th: Dictionary = shell.theme_of(room)
		var row: Dictionary = g.rooms[room]
		var ix: int = g.room_ids.find(room)
		bin.room = ix
		for e: Array in th.get("over", []):
			var part: String = e[0]
			if part in ["pipe", "pipe_s", "cable"]:
				_pipes(room, part, float(e[1]))
			elif density > 0.2:
				_strings(room, ix, part, float(e[1]) * density, row)

## Runs along whole walls under the ceiling.
func _pipes(room: String, part: String, chance: float) -> void:
	var rid: int = hash(room) % 9973
	var drop: float = {"pipe": 0.62, "pipe_s": 0.98, "cable": 0.32}[part]
	var bare: Dictionary = {}
	for w: Dictionary in trims.free_walls:
		bare[Vector2i(w["cell"], w["dir"])] = true
	var ends: Dictionary = {}
	var out: float = {"pipe": 0.4, "pipe_s": 0.32, "cable": 0.3}[part]
	for w: Dictionary in shell.walls:
		if w.sea or w["room"] != room or w["kind"] == WorldShell.RISER or shell.is_sky(w["span"]) or shell.is_door(w["span"]) or float(w["hi"]) < float(w["top"]) - 0.05:
			continue
		# Leave room for the name over a thin doorway in a low ceiling.
		if w["kind"] == WorldShell.HEADER and float(w["hi"]) - float(w["floor"]) - drop < 3.7:
			continue
		if _roll(rid + int(w["dir"]), part.length() * 17) > chance * 0.8:
			continue
		var at: Vector3 = Vector3(w["pos"].x, float(w["hi"]) - drop, w["pos"].z) + w["n"] * out
		var along := Vector3(w.n.z, 0, -w.n.x)
		if not shell.clear_at(at, along.abs() * 1.9 + Vector3.ONE * 0.25):
			continue
		bin.put("common", part, at, w["yaw"])
		for hand: int in [-1, 1]:
			var end := at + along * hand
			if not ends.erase(end):
				ends[end] = along * hand
		if part == "pipe" and w["kind"] == WorldShell.FULL and bare.has(Vector2i(w["cell"], w["dir"])) and shell.clear_at(at - Vector3.UP * 1.5, Vector3(1.0, 3.0, 1.0)) and _roll(int(w["cell"]), 141) < 0.16:
			bin.put("common", "pipe_drop", at, w["yaw"], Vector3(1, minf(1.0, (float(w["hi"]) - drop - float(w["lo"])) / 3.0), 1))

	# Only contiguous, actually stamped pipe sections share a joint.
	for end: Vector3 in ends:
		var dir: Vector3 = ends[end]
		# Two straight runs already cross inside a square corner. Turn
		# only free ends up to the ceiling, with the same bore as the run.
		var corner := false
		for other: Vector3 in ends:
			var delta := other - end
			if absf(delta.y) < 0.01 and dir.dot(ends[other]) == 0 and delta.dot(dir) < 0 and delta.dot(ends[other]) > 0 and delta.length() < 0.85:
				corner = true
				break
		if not corner:
			bin.put("common", part + "_return", end, atan2(dir.x, dir.z))

## Extend a line across the whole room, even if the map encodes it as
## several rectangles. A door header counts as an anchor, a quay does not.
func _anchor(at: Vector3, normal: Vector3) -> bool:
	for w: Dictionary in shell.walls:
		if w.sea or w.n != normal or at.y < w.lo or at.y > w.hi:
			continue
		if absf(at.x - w.pos.x) < 0.2 and absf(at.z - w.pos.z) < 0.2:
			return true
	return false

func _strings(room: String, ix: int, part: String, chance: float, row: Dictionary) -> void:
	var used := {}
	var y: float = float(row.h) + minf(float(row.ceil) - (1.6 if row.get("sky", false) else 0.75), 4.8 if part == "bunting" else 5.6)
	for p: Variant in row.get("rects", [row]):
		var r: Dictionary = MapCompiler.rect(p)
		var w: int = r.x1 - r.x0 + 1
		var d: int = r.z1 - r.z0 + 1
		var axis := Vector3.RIGHT if w <= d else Vector3.BACK
		for l: int in range(1 if part == "bunting" else 2, maxi(d, w), 3):
			if _roll(ix * 31 + l, part.length()) > chance:
				continue
			var centre := Vector3(int(r.x0) * 2 + 1, y, int(r.z0) * 2 + 1)
			centre += (Vector3.BACK if w <= d else Vector3.RIGHT) * (l * 2)
			var ends: Array[Vector3] = []
			for hand: int in [-1, 1]:
				var q := centre
				while true:
					var t := g.node_at(q)
					if t < 0 or g.span_room[t] != ix or y - shell.base[t] < 2.9 or y > shell.top_of(t) - 0.3:
						break
					q += axis * hand * 2
				var last := q - axis * hand
				if _anchor(last, -axis * hand):
					ends.append(last)
			if ends.size() != 2 or used.has(ends[0]) or ends[0].distance_to(ends[1]) < 3.9:
				continue
			var length := ends[0].distance_to(ends[1])
			var span := axis * length + Vector3(0.05, 0.5, 0.05)
			var mid := (ends[0] + ends[1]) * 0.5 - Vector3.UP * 0.22
			if not shell.clear_at(mid, span):
				continue
			if part == "bunting" and row.get("sky", false):
				# A high landing can put a row of flags across open leaves.
				var lift := 0.0
				for door: Dictionary in g.doors.values():
					if absf(door.dir.dot(axis)) > 0.9 and minf(door.pos.distance_to(ends[0]), door.pos.distance_to(ends[1])) < 3.6:
						lift = maxf(lift, door.pos.y + 3.65 - y)
				var up := Vector3.UP * lift
				if lift > 0 and _anchor(ends[0] + up, axis) and _anchor(ends[1] + up, -axis) and shell.clear_at(mid + up, span):
					ends[0] += up
					ends[1] += up
			used[ends[0]] = true
			for hand: int in 2:
				var normal := axis if hand == 0 else -axis
				bin.put("common", "hook", ends[hand], atan2(normal.x, normal.z))
			for k: int in roundi(length * 0.5):
				var at := ends[0] + axis * (k * 2 + 1)
				bin.put("common", part, at, 0.0 if w <= d else PI * 0.5)
				if part == "bulbs" and k % 3 == 1:
					glows.append({"room": room, "pos": at - Vector3(0, 0.5, 0), "color": Color("#ffd8a0").srgb_to_linear(), "tint": Color("#ffd8a0"), "energy": 1.5, "range": 8.0, "power": true, "light": null, "bare": true})
