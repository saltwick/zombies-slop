class_name WorldTrims
extends RefCounted
## Puts the kit on the bare shell: wainscots, posts, crowns, wall panels, columns, rails, beams, roof edges and the house fronts behind open rooms.

var shell: WorldShell
var g: MapGrid
var bin: MeshBin
var busy: Dictionary = {}                 # Vector2i(cell, dir) -> true: something hangs there already
var free_walls: Array[Dictionary] = []    # wall fields left for posters and shelves

func build(s: WorldShell) -> void:
	shell = s
	g = s.g
	bin = s.bin
	_mark_items()
	for w: Dictionary in shell.walls:
		bin.room = shell.room_ix(w["room"])
		_wall(w)
	_columns()
	_rails()
	_beams()
	_facades()
	for link: Dictionary in g.links:
		if link.kind != "ladder":
			continue
		var start: Vector3 = link.from
		var top: Vector3 = link.to
		var h: float = top.y - start.y
		var face := Vector3(top.x - start.x, 0, top.z - start.z).normalized()
		var side := face.cross(Vector3.UP)
		var foot := start + face * 0.78
		bin.room = shell.room_ix(g.room_at(start))
		for sign_: float in [-1.0, 1.0]:
			bin.put("common", "rod", foot + side * 0.52 * sign_, 0.0, Vector3(5, h + 0.6, 5))
		var turn := Basis(face, PI / 2.0) * Basis.from_scale(Vector3(3.0, 1.04, 3.0))
		for i: int in range(1, ceili(h / 0.32)):
			bin.stamp(WorldKit.find("rod"), Transform3D(turn, foot - side * 0.52 + Vector3.UP * (0.32 * i)))

func _mark(pos: Vector3, facing: Vector3) -> void:
	var d: int = WorldShell.DIRS.find(Vector2i(-roundi(facing.x), -roundi(facing.z)))
	busy[Vector2i(floori(pos.z * 0.5) * g.width + floori(pos.x * 0.5), d)] = true

func _mark_items() -> void:
	for it: Dictionary in g.items.values():
		var wall: bool = it.kind in ["wallbuy", "grenades"]
		shell.reserve(it.pos + Vector3.UP * 1.65, Vector3(2.35 if wall else 1.7, 3.5, 1.2), it.yaw)
		_mark(it["pos"] + it["facing"] * 0.3, it["facing"])
		if it["kind"] in ["box", "pap", "machine", "power", "bench", "portal"]:
			var side := Vector3(it["facing"].z, 0, -it["facing"].x) * 2.0
			_mark(it["pos"] + it["facing"] * 0.3 + side, it["facing"])
			_mark(it["pos"] + it["facing"] * 0.3 - side, it["facing"])
	for c: Dictionary in g.quest.get("clues", []):
		_mark(c["pos"] + c["dir"] * 0.5, c["dir"])

## Is the next wall field to that side in line with this one?
func _runs_on(w: Dictionary, step: int) -> bool:
	var side := Vector3(w["n"].z, 0, -w["n"].x) * step
	var x: int = int(w["cell"]) % g.width + roundi(side.x)
	var z: int = int(w["cell"]) / g.width + roundi(side.z)
	if x < 0 or z < 0 or x >= g.width or z >= g.depth:
		return false
	var j: int = z * g.width + x
	for t: int in range(g.cell_first[j], g.cell_first[j] + g.cell_count[j]):
		if absf(shell.base[t] - shell.base[w["span"]]) < 0.7 and shell.wall_at.has(Vector2i(t, w["dir"])) and not shell.is_door(t):
			return true
	return false

func _wall(w: Dictionary) -> void:
	var th: Dictionary = shell.theme_of(w["room"])
	var kit: String = th["kit"]
	var h: float = float(w["hi"]) - float(w["lo"])
	var pos := Vector3(w["pos"].x, 0, w["pos"].z)
	var yaw: float = w["yaw"]
	var sky: bool = shell.is_sky(w["span"])
	var door: bool = shell.is_door(w["span"])
	if w["sea"] and w["window"] == "":
		if w["kind"] != WorldShell.HEADER and not door:
			var foot := pos + Vector3.UP * float(w.lo)
			var side := Vector3(w.n.z, 0, -w.n.x)
			bin.put("sets", "quay", foot + w.n * 0.055, yaw, Vector3(1, 1.5, 1))
			bin.panel(foot - w.n * 0.23 - Vector3.UP * 0.01, side * 2, -w.n * 0.5, Color("#788287"), WorldMats.layer("ashlar"))
			for hand: int in [-1, 1]:
				var next: Vector3 = w.pos + side * hand * 2
				var continues := false
				for q: Dictionary in shell.walls:
					if q.sea and q.pos == next and q.n == w.n and q.window == "":
						continues = true
						break
				if not continues:
					bin.put("sets", "tie", foot + side * hand - w.n * 0.245, yaw, Vector3(1, 1.12, 1))
			# A quest dial keeps its position even where the wall becomes a quay.
			for clue: Dictionary in g.quest.get("clues", []):
				if clue.dir == w.n and Vector2(clue.pos.x, clue.pos.z).distance_to(Vector2(foot.x, foot.z)) < 0.2:
					var centre: Vector3 = clue.pos - w.n * 0.12
					bin.put("landmarks", "boardwood", centre, yaw, Vector3(1.52, 1.55, 1))
					bin.put("landmarks", "boardwood", centre, yaw + PI, Vector3(1.52, 1.55, 1))
					for hand: int in [-1, 1]:
						bin.put("sets", "timber", foot + side * hand * 0.56 - w.n * 0.22, yaw, Vector3(0.86, centre.y - foot.y + 0.69, 0.86))
		return
	if w["window"] != "":
		if not sky and not door:
			bin.put(kit, "crown", pos + Vector3(0, w["top"], 0), yaw)
		return
	if w.kind == WorldShell.HEADER and h > 0.38:
		# Face the lintel without lowering the opening or covering glass.
		bin.put("sets", "timber", pos + Vector3.UP * w.lo, yaw, Vector3(9.1, 0.18, 0.85))
	var touches_top: bool = float(w["hi"]) > float(w["top"]) - 0.05
	if touches_top and not sky and not door:
		bin.put(kit, "crown", pos + Vector3(0, w["hi"], 0), yaw)
	if touches_top and sky and not w.thin and w.kind == WorldShell.FULL:
		bin.put("outside", "coping", pos + Vector3(0, w["hi"], 0) - w["n"] * 0.3, yaw)
		bin.put("outside", "eave", pos + Vector3(0, w["hi"] - 0.05, 0), yaw)
		bin.put(kit, "crown", pos + Vector3(0, w["hi"] - 0.25, 0), yaw)
	if w.kind == WorldShell.RISER and w.level and h > 0.25:
		# Both ends of a stair cheek have different heights. Shear the cap
		# along its run so the mitres and all the verticals stay upright.
		var lip := Basis(Vector3.UP, yaw)
		lip.x.y = (w.y[3] - w.y[2]) * 0.5
		var edge: Vector3 = pos + Vector3.UP * ((w.y[2] + w.y[3]) * 0.5)
		if h >= 1.0 or absf(lip.x.y) > 0.01:
			bin.stamp(WorldKit.mesh(kit, "crown"), Transform3D(lip, edge - Vector3.UP * 0.02))
		bin.stamp(WorldKit.mesh("outside", "coping"), Transform3D(lip * Basis.from_scale(Vector3(1, 0.8, 0.3)), edge - w.n * 0.02 - Vector3.UP * 0.1))
		if absf(lip.x.y) > 0.01:
			if th.get("handrail", false):
				bin.stamp(WorldKit.find("handrail"), Transform3D(lip, edge))
			return
	if w.kind == WorldShell.HEADER or not w.level or h < 1.0:
		return
	var bh: float = WorldKit.height(kit, "base")
	var clear := shell.clear_at(pos + Vector3.UP * (w.lo + 1.8), Vector3(1.6, 3.4, 1.6))
	if h > bh + 0.1 and clear:
		bin.put(kit, "base", pos + Vector3(0, w["lo"], 0), yaw)
	if door or h < 2.0:
		return
	_wall_posts(w, th, h, touches_top and not sky)
	if not clear or busy.has(Vector2i(w["cell"], w["dir"])):
		return
	if h > bh + 2.2 and WorldShell.hash01(int(w["cell"]), int(w["dir"]) + 11) < float(th.get("panels", 0.0)):
		var parts: Array[String] = ["panel_a", "panel_b", "panel_c"]
		var pick: int = int(WorldShell.hash01(int(w["cell"]), int(w["dir"]) + 3) * 2.99)
		bin.put(kit, parts[pick], pos + Vector3(0, w["lo"] + bh, 0), yaw)
	else:
		free_walls.append(w)
	if th.get("books", false) and h > 4.0:
		_book_wall(w, pos, h)

func _wall_posts(w: Dictionary, th: Dictionary, h: float, capped: bool) -> void:
	var every: int = int(th.get("post", 2))
	if every <= 0:
		return
	var side := Vector3(w["n"].z, 0, -w["n"].x)
	var kit: String = th["kit"]
	for step: int in [-1, 1]:
		var at: Vector3 = Vector3(w["pos"].x, 0, w["pos"].z) + side * step
		var line: int = roundi((at.x if absf(side.x) > 0.5 else at.z) * 0.5)
		var ends: bool = not _runs_on(w, step)
		if not ends and (step > 0 or line % every != 0):
			continue
		if ends:
			var inner: bool = shell.wall_at.has(Vector2i(w["span"], ([3, 2, 0, 1] if step < 0 else [2, 3, 1, 0])[w["dir"]]))
			at -= side * step * (0.16 if inner else 0.02)
		if not shell.clear_at(at + Vector3.UP * (w.lo + h * 0.5), Vector3(0.64, h, 0.64)):
			continue
		_post(kit, at + Vector3(0, w["lo"], 0), float(w["yaw"]), h, capped)

## Base, as many metres of shaft as fit (stretched a little), cap.
func _post(kit: String, foot: Vector3, yaw: float, h: float, capped: bool) -> void:
	var body: float = h - 0.7 - (1.0 if capped else 0.0)
	bin.put(kit, "post_base", foot, yaw)
	var n: int = maxi(1, roundi(body))
	var each: float = body / n
	for k: int in n:
		bin.put(kit, "post_mid", foot + Vector3(0, 0.7 + k * each, 0), yaw, Vector3(1, each, 1))
	if capped:
		bin.put(kit, "post_cap", foot + Vector3(0, h, 0), yaw)

## Library walls: a wall of books above the wainscot, with real shelves in front of the painted spines.
func _book_wall(w: Dictionary, pos: Vector3, h: float) -> void:
	var side := Vector3(w["n"].z, 0, -w["n"].x)
	var n: Vector3 = w["n"]
	var y0: float = float(w["lo"]) + 1.45
	var y1: float = float(w["hi"]) - 0.6
	var q: Vector3 = pos + n * 0.09
	var u: float = q.dot(side)
	bin.quad([q - side * 0.92 + Vector3(0, y0, 0), q + side * 0.92 + Vector3(0, y0, 0), q + side * 0.92 + Vector3(0, y1, 0), q - side * 0.92 + Vector3(0, y1, 0)], n, Color(0.5, 0.48, 0.48), WorldMats.layer("books"), [0.8, 0.8, 0.95, 0.95],
		[Vector2(u - 0.92, -y0), Vector2(u + 0.92, -y0), Vector2(u + 0.92, -y1), Vector2(u - 0.92, -y1)])
	var y: float = ceilf(y0 / 0.65) * 0.65
	while y < y1:
		var board: ArrayMesh = WorldKit.mesh("common", "bookboard%d" % (int(WorldShell.hash01(int(w["cell"]), int(y * 10.0)) * 2.99)))
		bin.stamp(board, Transform3D(Basis(Vector3.UP, w["yaw"]), q + Vector3(0, y, 0)))
		y += 0.65

func _columns() -> void:
	for i: int in shell.pillars:
		var x: int = i % g.width
		var z: int = i / g.width
		var lo: float = INF
		var hi: float = -INF
		var room: String = ""
		for d: Vector2i in WorldShell.DIRS:
			var j: int = (z + d.y) * g.width + x + d.x
			for t: int in range(g.cell_first[j], g.cell_first[j] + g.cell_count[j]):
				lo = minf(lo, shell.base[t])
				hi = maxf(hi, shell.top_of(t))
				room = g.room_ids[g.span_room[t]]
		if room == "" or shell.theme_of(room)["kit"] == "" or shell.theme_of(room).get("own_pillars", false):
			continue
		bin.room = shell.room_ix(room)
		var kit: String = shell.theme_of(room)["kit"]
		if str(g.rooms[room]["theme"]) == "void":
			bin.put("sets", "standpipe", Vector3(x * 2.0 + 1.0, lo, z * 2.0 + 1.0), WorldShell.hash01(i) * TAU)
			continue
		var at := Vector3(x * 2.0 + 1.0, lo, z * 2.0 + 1.0)
		var body: float = hi - lo - 2.0
		var n: int = maxi(1, roundi(body))
		bin.put(kit, "col_base", at)
		for k: int in n:
			bin.put(kit, "col_mid", at + Vector3(0, 1.0 + k * body / n, 0), 0.0, Vector3(1, body / n, 1))
		bin.put(kit, "col_cap", at + Vector3(0, hi - lo, 0))

func _rails() -> void:
	var glass: Dictionary = {}                                       # panes of a steam room: client/fun/steam_view.gd
	for e: Dictionary in g.map.get("edges", []):
		if str(e.get("look", "")) in ["glass", "gallery"]:
			var l: Array = e["line"]
			var axis: int = 0 if l[0] == l[2] else 1
			for i: int in maxi(absi(l[2] - l[0]), absi(l[3] - l[1])):
				glass[Vector3i(axis, mini(l[0], l[2]) + axis * i, mini(l[1], l[3]) + (1 - axis) * i)] = true
	for key: Vector3i in shell.edge_prims:
		if glass.has(key):
			continue
		for p: Array in shell.edge_prims[key]:
			if p[2] != MapGrid.K_RAIL:
				continue
			var at := Vector3(key.y * 2.0 + (0.0 if key.x == 0 else 1.0), p[0], key.z * 2.0 + (1.0 if key.x == 0 else 0.0))
			var turn := Basis(Vector3.UP, PI * 0.5 if key.x == 0 else 0.0)
			# Use the floor that carries this rail, never a room far below the opening.
			var owner := -1
			var distance := INF
			for hand: int in [-1, 1]:
				var t := g.node_at(at + turn.z * hand * 0.25)
				if t < 0:
					continue
				var gap := absf(g.node_floor(t, at.x, at.z) - at.y)
				if gap < distance:
					distance = gap
					owner = t
			var room := g.node_room(owner)
			bin.room = shell.room_ix(room)
			var free: Vector2 = SlideHoles.rail(g, at, key.x == 1)       # a water slide pushes through between the bars
			if free.y < 0.15:
				continue
			at[2 if key.x == 0 else 0] += free.x
			var height: float = p[1] - p[0]
			# A pool can meet a high guard directly, with no deck under the bars.
			for w: Dictionary in g.waters:
				if float(w.level) <= at.y or float(w.level) > at.y + 0.5:
					continue
				if at.x < w.x0 * 2 or at.x > (w.x1 + 1) * 2 or at.z < w.z0 * 2 or at.z > (w.z1 + 1) * 2:
					continue
				var rim := float(w.level) + 0.15 - at.y
				bin.put("sets", "timber", at - Vector3.UP * 0.3, 0, Vector3(9.1, rim + 0.3, 1.5) if key.x == 1 else Vector3(1.5, rim + 0.3, 9.1))
				at.y += rim
				height -= rim
				break
			if owner >= 0 and distance < 0.02 and g.span_dir[owner]:
				var end := at + turn.x
				var rise := g.node_floor(owner, end.x, end.z) - at.y
				turn.x.y = rise
				height -= absf(rise)
			var kit: String = shell.theme_of(room).kit
			var tall := height > 2.2
			var rail := WorldKit.mesh(kit, "guard" if tall else "rail")
			bin.stamp(rail, Transform3D(turn * Basis.from_scale(Vector3(free.y, height, 1)), at))
			# Kit rails have a post at local -X only. Cap the last open tube.
			var next := key + (Vector3i(0, 0, -1) if key.x == 0 else Vector3i(0, 1, 0))
			var continues := false
			for q: Array in shell.edge_prims.get(next, []):
				if q[2] == MapGrid.K_RAIL and absf(q[0] - p[0] - 2 * turn.x.y) < 0.01 and q[1] >= p[1] - 0.01:
					continues = true
			if not continues or free.y < 1:
				if kit == "pool" and not tall:
					bin.put("common", "rail_end", at + turn.x * free.y, 0, Vector3(1, height, 1))
				else:
					bin.put("sets", "tie", at + turn.x * free.y, 0, Vector3(1, height + 0.03, 1))


func _beams() -> void:
	for s: int in g.node_count():
		var room: String = g.room_ids[g.span_room[s]]
		var th: Dictionary = shell.theme_of(room)
		var every: int = int(th.get("beam", 0))
		if every == 0 or shell.is_sky(s) or shell.is_door(s):
			continue
		bin.room = g.span_room[s]
		var i: int = g.span_cell[s]
		var along_x: bool = not shell.turned(s)          # beams cross the short way
		var line: int = i % g.width if along_x else i / g.width
		if line % every != 0:
			continue
		var at := Vector3((i % g.width) * 2.0 + 1.0, shell.top_of(s), (i / g.width) * 2.0 + 1.0)
		if not shell.clear_at(at - Vector3.UP * 0.28, Vector3(0.6, 0.6, 2) if along_x else Vector3(2, 0.6, 0.6)):
			continue
		bin.put(th["kit"], "beam", at, PI * 0.5 if along_x else 0.0)
		if not th.get("bracket", false):
			continue
		for d: int in ([2, 3] if along_x else [0, 1]):
			if shell.wall_at.has(Vector2i(s, d)):
				var n := Vector3(-WorldShell.DIRS[d].x, 0, -WorldShell.DIRS[d].y)
				var foot := at - n
				bin.put(th["kit"], "bracket", foot, atan2(n.x, n.z) - PI * 0.5)
				bin.put("sets", "timber", foot - Vector3.UP * 1.5, 0, Vector3(1.5, 1.48, 1.5))

## Crooked houses look over the walls of rooms under the sky.
# A kit spans three cells and extends five metres behind its front. A
# lower roof or open courtyard can expose the underside, so use solid backing.
func _overhang(at: Vector3, normal: Vector3, side: Vector3) -> bool:
	for offset: int in [-2, 0, 2]:
		for depth: int in [1, 3, 5]:
			var p := at + side * offset - normal * depth
			if p.x < 0 or p.z < 0 or p.x > g.width * 2 or p.z > g.depth * 2 or g.node_at(p) >= 0:
				return true
	return false

func _full_front(w: Dictionary, side: Vector3) -> bool:
	for hand: int in [-1, 1]:
		var at: Vector3 = w.pos + side * hand * 2
		var found := false
		for other: Dictionary in shell.walls:
			if other.pos == at and other.n == w.n and not other.sea and other.hi >= w.hi - 0.01 and other.kind == WorldShell.FULL:
				found = true
				break
		if not found:
			return false
	return true

func _facades() -> void:
	for w: Dictionary in shell.walls:
		var th: Dictionary = shell.theme_of(w["room"])
		if w["sea"] or w.thin or w.kind != WorldShell.FULL or not th.get("facade", false) or not shell.is_sky(w["span"]) or float(w["hi"]) < float(w["top"]) - 0.05:
			continue
		var side := Vector3(w["n"].z, 0, -w["n"].x)
		var line: int = roundi((w["pos"].x if absf(side.x) > 0.5 else w["pos"].z) * 0.5 - 0.5)
		if line % 3 != 1 or not _full_front(w, side):
			continue
		bin.room = shell.room_ix(w["room"])
		var seed_a: int = int(w["cell"]) * 4 + int(w["dir"])
		if _overhang(w.pos, w.n, side) or not shell.clear_at(w.pos - w.n * 2.5 + Vector3.UP * (w.hi - w.lo + 3), Vector3(6, 5.9, 6)):
			continue
		var n: int = 1 + int(WorldShell.hash01(seed_a, 21) * 2.6)
		var at: Vector3 = Vector3(w["pos"].x, w["hi"], w["pos"].z) - w["n"] * 0.03
		for k: int in n:
			bin.put("outside", "storey%d" % (int(WorldShell.hash01(seed_a, 31 + k) * 2.99)), at + Vector3(0, k * 3.0, 0), w["yaw"])
		# A storey kit is just a front. Across a lower roof, or from a neighbouring
		# gallery, the back, gable and underside can all be seen.
		var front: Vector3 = w["n"]
		var up := Vector3.UP * (3.0 * n)
		var depth := -front * 5.0
		var back := at + depth
		var middle := at + (up + depth) * 0.5
		var brick := WorldMats.layer("brick")
		var col := Color("#80777d")
		bin.panel(back + up * 0.5, -side * 6, up, col, brick)
		bin.panel(middle + side * 3, depth, up, col, brick)
		bin.panel(middle - side * 3, -depth, up, col, brick)
		bin.panel(at + depth * 0.5, -side * 6.0, depth, col, brick)
		var roof: String = ["roof", "roof2", "roof", "roof3"][int(WorldShell.hash01(seed_a, 41) * 3.99)]
		bin.put("outside", roof, at + up, w["yaw"])
		if roof != "roof3":
			var ridge := Vector3.UP * (2.7 if roof == "roof" else 3.5)
			var peak := back + up + ridge
			bin.quad([back + up + side * 3, back + up - side * 3, peak - side * 0.02, peak + side * 0.02],
				-front, col, brick, [0.75, 0.75, 0.7, 0.7], [Vector2(6, 0), Vector2(0, 0), Vector2(3, 3), Vector2(3, 3)])
