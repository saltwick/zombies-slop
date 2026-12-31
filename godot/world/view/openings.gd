class_name WorldOpenings
extends Node3D
## Everything in the walls that moves: doors that swing open, window boards that fly off and get nailed back, rubble the layout put in the way.
## Reads ctx.G for the state and the events for the show. Frames and alcoves are static and go into the bin.

const BOARDS := 6
const BOARD_Y := 0.42                     # lowest board over the sill, the rest every BOARD_STEP
const BOARD_STEP := 0.37
var g: MapGrid
var ctx: Ctx
var shell: WorldShell
var mats: WorldMats
var _doors: Dictionary = {}               # id -> {leaves: [[node, open yaw, delay]], signs, open, t, center}
var _blocks: Dictionary = {}              # id -> {node, open}
var _windows: Array[Dictionary] = []      # {id, basis, pos, n}
var _win_ix: Dictionary = {}
var _boards: Array[MultiMesh] = []
var _moving: Array[Dictionary] = []       # flying boards: {w, b, t, off}

func build(s: WorldShell, m: WorldMats, c: Ctx) -> void:
	shell = s
	g = s.g
	mats = m
	ctx = c
	for id: String in g.doors:
		_door(id, g.doors[id])
	for id: String in g.windows:
		_window(id, g.windows[id])
	for id: String in g.blockers:
		_blocker(id, g.blockers[id])
	_board_meshes()
	ctx.on("door", func(e: Dictionary) -> void: _open_door(str(e.get("id", "")), false))
	ctx.on("board", _on_board)
	ctx.on("g", sync)

# ---- doors

func _leaf(mesh: ArrayMesh, at: Vector3, yaw: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mats.world
	mi.position = at
	mi.rotation.y = yaw
	mi.visibility_range_end = 60.0
	add_child(mi)
	return mi

func _door(id: String, d: Dictionary) -> void:
	var dir: Vector3 = d["dir"]
	var pos: Vector3 = d["pos"]
	var size: Vector3 = d["size"]
	var deep: float = absf(size.dot(dir))
	var wide: float = size.x if absf(dir.z) > 0.5 else size.z
	var row := {"leaves": [], "signs": [], "open": false, "t": -1.0, "pos": pos, "dir": dir}
	var faces: Array[float] = [-1.0, 1.0]
	for s: float in faces:
		var n: Vector3 = dir * s                     # looks out of the gap into a room
		var yaw: float = atan2(n.x, n.z)
		var foot: Vector3 = pos + n * (deep * 0.5 if not d["thin"] else 0.0)
		if not d.thin:
			foot.y = g.floor_at(foot + n * 0.5 + Vector3(0, 1.2, 0))
		var room: String = g.room_at(foot + n * 0.6 + Vector3(0, 0.3, 0))
		var kit: String = shell.theme_of(room if room != "" else str(d.get("a", "")))["kit"]
		var k: float = wide / 4.0
		shell.bin.room = shell.room_ix(room)
		if not d["thin"] or s > 0.0:
			# Keep the crest below the next floor. The lintel covers the top of the leaves.
			var frame := WorldKit.mesh(kit, "doorframe")
			var sy := minf(1.0, 3.62 / frame.get_aabb().end.y)
			shell.bin.put(kit, "doorframe", foot, yaw, Vector3(k, sy, 1.0))
			var side := Vector3(n.z, 0, -n.x)
			var leaf := WorldKit.mesh(kit, "leaf")
			if leaf:
				# Stop inside the width of the opening. Choose the flat landing for
				# the swing when one face leads directly down a flight of stairs.
				var swing := PI * 0.5
				var half := wide * 0.45
				if d.thin:
					# Sample the leaf tips against the threshold itself. The floor
					# half a metre beyond the threshold can already be a step.
					var back := absf(g.floor_at(foot - n * half + Vector3.UP) - foot.y)
					var front := absf(g.floor_at(foot + n * half + Vector3.UP) - foot.y)
					if back > front + 0.1:
						swing = -swing
					elif front < 0.1:
						for other: Dictionary in g.doors.values():
							var gap: Vector3 = other.pos - foot
							if absf(gap.y) < 2.8 and n.dot(other.dir) == 0 and absf(gap.dot(side)) < wide + 0.5 and gap.dot(n) < 0 and gap.dot(n) > -wide:
								swing = -swing
								break
				shell.reserve(foot - n * signf(swing) * half * 0.5 + Vector3.UP * 1.45, Vector3(2 * half, 2.9, half), yaw)
				var box := leaf.get_aabb()
				for hand: int in [-1, 1]:
					var angle := yaw if hand < 0 else yaw + PI
					var hinge := foot + side * hand * half - n * (0.0 if d.thin else 0.12)
					var panel := _leaf(leaf, hinge, angle)
					panel.scale = Vector3((half - 0.006) / box.end.x, 2.96 / box.end.y, 1.0)
					row.leaves.append([panel, angle - hand * swing, 0.07 if hand > 0 else 0.0])
		row["signs"].append(_door_sign(d, foot + n * 0.42, yaw))
		_room_name(d, room, foot, n, yaw, wide)
	_doors[id] = row

func _door_sign(d: Dictionary, foot: Vector3, yaw: float) -> Label3D:
	var l := WorldText.label(str(Rules.price(float(d.get("cost", 0)), ctx.G)), 0.37, Color("#ffe7b8"), false, 26.0)
	l.position = foot + Vector3(0, 1.9, 0)
	l.rotation.y = yaw
	l.set_meta("door", d)
	add_child(l)
	return l

## Over every door, for good: the name of the room behind it. Part of the wall, so it costs nothing.
func _room_name(d: Dictionary, room: String, foot: Vector3, n: Vector3, yaw: float, wide: float) -> void:
	if room == "" or g.ceil_at(foot + n * 0.6 + Vector3(0, 0.3, 0)) - foot.y < 3.6:
		return
	var text: String = g.door_destination(d, foot + n * 0.6).trim_prefix("The ").trim_prefix("the ")
	var size := Vector2(minf(wide, 4.0) - 0.4, 0.46)
	# A bright low fixture can obscure the name from several metres back.
	var reach := 3.0 if g.ceil_at(foot + n * 0.6 + Vector3.UP) - foot.y < 4.0 else 1.1
	shell.reserve(foot + n * (reach * 0.5) + Vector3.UP * 3.33, Vector3(size.x, 0.6, reach), yaw)
	var at := Transform3D(Basis(Vector3.UP, yaw), foot + n * 0.43 + Vector3(0, 3.33, 0))
	var h: float = minf(0.3, 0.3 * (size.x - 0.3) / maxf(WorldText.width(text) * 0.3, 0.1))
	shell.bin.stamp(WorldKit.mesh("landmarks", "board"), at * Transform3D(Basis.from_scale(Vector3(minf(size.x, WorldText.width(text) * h + 0.4), size.y, 1.0)), Vector3.ZERO))
	WorldText.stamp(shell.bin, text, h, at.translated_local(Vector3(0, 0, 0.07)), Color("#ffe2a8"), 1.02)

func _open_door(id: String, instant: bool) -> void:
	var d: Dictionary = _doors.get(id, {})
	if d.is_empty() or d["open"]:
		return
	d["open"] = true
	d["t"] = 9.0 if instant else 0.0
	for s: Label3D in d["signs"]:
		s.visible = false
	if not instant and ctx.fx:
		var p: Vector3 = d["pos"] + Vector3(0, 1.4, 0)
		if ctx.fx.has_method("smoke"):
			ctx.fx.smoke(p, Color("#b8a890"), 14, 1.4, 1.2)
		if ctx.fx.has_method("burst"):
			ctx.fx.burst(p, Color("#9c7a55"), 26, 6.0, 0.2)
		if ctx.fx.has_method("rubble"):
			ctx.fx.rubble(p, 3.8, Color("bd8354"), 10)

## Bangs open, bounces, settles. The second one is a little lazier than the first.
static func swing(t: float) -> float:
	if t <= 0.0:
		return 0.0
	if t < 0.28:
		return pow(t / 0.28, 1.7)
	return 1.0 - 0.11 * exp(-(t - 0.28) * 4.2) * absf(sin((t - 0.28) * 11.0))

# ---- windows

func _window(id: String, w: Dictionary) -> void:
	var n: Vector3 = w["dir"]
	var yaw: float = atan2(n.x, n.z)
	var face: Vector3 = w["face"]
	var kit: String = shell.theme_of(w["room"])["kit"]
	shell.bin.room = shell.room_ix(w["room"])
	shell.bin.put(kit, "window", face, yaw)
	_win_ix[id] = _windows.size()
	_windows.append({"id": id, "pos": face, "basis": Basis(Vector3.UP, yaw), "n": BOARDS})
	if w.has("pocket"):
		_alcove(w["pocket"], n, face)
		if shell.sea.get(w.room, -1) == WorldShell.DIRS.find(Vector2i(-int(n.x), -int(n.z))):
			shell.bin.put("sets", "boathouse", face, yaw, Vector3(1, 1, w.pocket))

## Drop the baked light to zero behind the jamb. A passing zombie and its
## eyes should be the first things visible through a gap in the boards.
func _alcove(deep: float, n: Vector3, face: Vector3) -> void:
	var side := Vector3(n.z, 0, -n.x)
	var half: float = 1.0
	var h: float = 2.5
	var a: Vector3 = face - side * half
	var b: Vector3 = face + side * half
	var back: Vector3 = -n * deep
	var up := Vector3(0, h, 0)
	var wall := Color("#252636")
	var layer := WorldMats.layer("concrete")
	var bin: MeshBin = shell.bin
	var lane: Array[Vector2] = [Vector2(0, 0), Vector2(deep, 0), Vector2(deep, h), Vector2(0, h)]
	var fade: Array[float] = [0.25, 0, 0, 0.25]
	bin.quad([a, a + back, a + back + up, a + up], side, wall, layer, fade, lane)
	bin.quad([b + up, b + back + up, b + back, b], -side, wall, layer, fade, lane)
	bin.quad([b, b + back, a + back, a], Vector3.UP, wall, layer, fade, lane)
	bin.quad([a + up, a + up + back, b + up + back, b + up], Vector3.DOWN, wall, layer, fade, lane)
	bin.quad([a + back, b + back, b + back + up, a + back + up], n, Color.BLACK, layer, [0, 0, 0, 0], lane, 1.0)

func _board_meshes() -> void:
	for b: int in BOARDS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = WorldKit.mesh("common", "board%d" % b)
		mm.instance_count = _windows.size()
		_boards.append(mm)
		var mi := MultiMeshInstance3D.new()
		mi.name = "boards%d" % b
		mi.multimesh = mm
		mi.material_override = mats.world
		add_child(mi)
		for w: int in _windows.size():
			mm.set_instance_transform(w, _rest(w, b))

func _rest(w: int, b: int) -> Transform3D:
	var row: Dictionary = _windows[w]
	var tilt: float = (WorldShell.hash01(w * 7 + b, 3) - 0.5) * 0.24
	var push: float = 0.12 + (b % 3) * 0.028
	var basis: Basis = (row["basis"] as Basis)
	return Transform3D(basis * Basis(Vector3.BACK, tilt), row["pos"] + basis * Vector3((WorldShell.hash01(w, b) - 0.5) * 0.1, BOARD_Y + b * BOARD_STEP, push))

func _hide_board(w: int, b: int) -> void:
	_boards[b].set_instance_transform(w, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), _windows[w]["pos"] - Vector3(0, 40, 0)))

func _on_board(e: Dictionary) -> void:
	if _win_ix.has(str(e.get("id", ""))):
		_set_boards(_win_ix[str(e["id"])], clampi(int(e.get("n", BOARDS)), 0, BOARDS), true)

func _set_boards(w: int, n: int, show: bool) -> void:
	var row: Dictionary = _windows[w]
	var was: int = row["n"]
	if n == was:
		return
	row["n"] = n
	for b: int in range(mini(n, was), maxi(n, was)):
		_moving = _moving.filter(func(m: Dictionary) -> bool: return m["w"] != w or m["b"] != b)
		if show:
			_moving.append({"w": w, "b": b, "t": -0.05 * absi(b - (n if n < was else was)), "off": n < was})
		elif n < was:
			_hide_board(w, b)
		else:
			_boards[b].set_instance_transform(w, _rest(w, b))
	if show and n < was and ctx.fx and ctx.fx.has_method("burst"):
		ctx.fx.burst(row["pos"] + Vector3(0, BOARD_Y + n * BOARD_STEP, 0), Color("#a58a6c"), 7, 3.0, 0.1)

func _board_frame(m: Dictionary, t: float) -> bool:
	var rest: Transform3D = _rest(m["w"], m["b"])
	var basis: Basis = _windows[m["w"]]["basis"]
	var spin: float = -1.0 if (int(m["b"]) + int(m["w"])) % 2 else 1.0
	if m["off"]:
		if t > 0.9:
			_hide_board(m["w"], m["b"])
			return false
		var fly: Vector3 = basis * Vector3(spin * 0.7 * t, 1.5 * t - 6.0 * t * t, 3.4 * t)
		rest.origin += fly
		rest.origin.y = maxf(rest.origin.y, float(_windows[m["w"]]["pos"].y) + 0.06)
		rest.basis = basis * Basis(Vector3.RIGHT, minf(t * 7.0, PI * 0.5)) * Basis(Vector3.BACK, spin * t * 5.0)
		if t > 0.7:
			rest.basis = rest.basis.scaled(Vector3.ONE * (0.9 - t) * 5.0)
	else:
		var k: float = clampf(t / 0.16, 0.0, 1.0)
		var knock: float = sin(clampf((t - 0.16) / 0.12, 0.0, 1.0) * PI) * 0.05
		rest.origin += basis * Vector3(0, 0, (1.0 - k * k) * 1.1 - knock)
		rest.basis = rest.basis * Basis(Vector3.BACK, (1.0 - k) * 0.7 * spin)
		if t > 0.3:
			_boards[m["b"]].set_instance_transform(m["w"], _rest(m["w"], m["b"]))
			return false
	_boards[m["b"]].set_instance_transform(m["w"], rest)
	return true

# ---- blockers

const LOOKS := {"bricks": "rubble_large", "rubble": "rubble_large", "barricade": "barricade_large", "flood": "rubble_medium"}

## Fills the cells of a blocker with rows of rubble or barricade across the way.
func _blocker(id: String, b: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "block_" + id
	add_child(holder)
	var size: Vector3 = b["size"]
	var dir: Vector3 = b["dir"]
	var wide: float = size.x if absf(dir.z) > 0.5 else size.z
	var deep: float = size.x if absf(dir.x) > 0.5 else size.z
	var look: String = str(b.get("look", "barricade"))
	if b.get("door", false):
		# A layout-locked route is a solid wall. Dress both exposed faces,
		# including the two ends of a thick passage.
		for hand: int in [-1, 1]:
			var n := dir * hand
			var yaw := atan2(n.x, n.z)
			var face: Vector3 = b.pos + n * (MapGrid.WALL_HALF if b.thin else deep * 0.5)
			var room := g.room_at(face + n * 0.5 + Vector3.UP)
			var kit: String = shell.theme_of(room).kit
			shell.bin.room = shell.room_ix(room)
			shell.reserve(face + Vector3.UP * 1.65, Vector3(wide, 3.3, 1.2), yaw)
			var at := Transform3D(Basis(Vector3.UP, yaw), face)
			shell.bin.put(kit, "doorframe", face, yaw, Vector3(wide / 4, 1, 1))
			var leaf := WorldKit.mesh(kit, "leaf")
			for side: int in [-1, 1]:
				var hinge := at * Vector3(side * wide * 0.45, 0, 0.12)
				shell.bin.put(kit, "leaf", hinge, yaw + (PI if side > 0 else 0.0), Vector3(wide * 0.45 / leaf.get_aabb().end.x, 2.96 / leaf.get_aabb().end.y, 1))
				var board := at.translated_local(Vector3(0, 1.5, 0.3 + side * 0.05)).rotated_local(Vector3.BACK, side * atan2(2, wide))
				shell.bin.stamp(WorldKit.find("board0"), board.scaled_local(Vector3(Vector2(wide, 2).length() / 2.2, 1, 1)))
			var sign_at := at.translated_local(Vector3(0, 1.55, 0.44))
			shell.bin.stamp(WorldKit.find("boardwood"), sign_at.scaled_local(Vector3(2.1, 0.6, 1)))
			WorldText.stamp(shell.bin, "CLOSED", 0.36, sign_at.translated_local(Vector3(0, 0, 0.08)), Color("#ffcc79"), 1.1)
	var model: String = str(LOOKS.get(look, "barricade_large" if look.begins_with("barric") or not WorldKit.has_prop(look) else look))
	var mesh: ArrayMesh = null if look == "slide_duck" else WorldKit.prop(model)      # client/slide_view.gd draws that one
	if mesh:
		var w: float = mesh.get_aabb().size.x
		var across: int = maxi(1, roundi(wide / w))
		var yaw: float = atan2(dir.x, dir.z)
		var side := Vector3(dir.z, 0, -dir.x)
		var rows := PackedFloat32Array([-deep * 0.5 + 0.35, deep * 0.5 - 0.35]) if deep > 1.0 else PackedFloat32Array([0.0])
		for r: float in rows:
			for level: int in (2 if look in ["bricks", "rubble"] else 1):
				for k: int in across:
					var mi := MeshInstance3D.new()
					mi.mesh = mesh
					mi.material_override = mats.world
					mi.position = b["pos"] + dir * r + side * ((k + 0.5) / across - 0.5) * wide + Vector3(0, level * 0.95, 0)
					mi.rotation.y = yaw + (PI if r < 0.0 else 0.0)
					mi.scale = Vector3(wide / across / w * (1.0 - level * 0.12), 1.0 + level * 0.1, 1.0)
					holder.add_child(mi)
	_blocks[id] = {"node": holder, "open": false, "pos": b["pos"]}

func show_rooms(sight: RoomSight, from: int) -> void:
	for id: String in _doors:
		var d: Dictionary = g.doors[id]
		var on: bool = sight.sees(from, shell.room_ix(str(d.get("a", "")))) or sight.sees(from, shell.room_ix(str(d.get("b", ""))))
		for l: Array in _doors[id]["leaves"]:
			(l[0] as Node3D).visible = on
		for s: Label3D in _doors[id]["signs"]:
			s.visible = on and not _doors[id]["open"]

# ---- running

## Brings everything in line with the state, without a show: late joiners, a new round.
func sync(_e: Dictionary = {}) -> void:
	var doors: Dictionary = ctx.G.get("doors", {})
	for id: String in _doors:
		if doors.get(id, false) or g.open.has(id):
			if not _doors[id]["open"]:
				_open_door(id, ctx.time < 1.0)
		elif not _doors[id]["open"]:
			for s: Label3D in _doors[id]["signs"]:
				var d: Dictionary = s.get_meta("door")
				s.text = str(Rules.price(float(d.get("cost", 0)), ctx.G))
	var boards: Dictionary = ctx.G.get("boards", {})
	for id: String in _win_ix:
		var w: int = _win_ix[id]
		if boards.has(id) and not _moving.any(func(m: Dictionary) -> bool: return m["w"] == w):
			_set_boards(w, clampi(int(boards[id]), 0, BOARDS), false)
	for id: String in _blocks:
		if g.open.has(id) and not _blocks[id]["open"]:
			_blocks[id]["open"] = true
			_blocks[id]["node"].visible = false
			if ctx.fx and ctx.fx.has_method("smoke"):
				ctx.fx.smoke(_blocks[id]["pos"] + Vector3(0, 1, 0), Color("#b8a890"), 18, 1.6, 1.4)

func tick(dt: float) -> void:
	for id: String in _doors:
		var d: Dictionary = _doors[id]
		if d["t"] < 0.0:
			continue
		d["t"] += dt
		for l: Array in d["leaves"]:
			var leaf: MeshInstance3D = l[0]
			if not leaf.has_meta("shut"):
				leaf.set_meta("shut", leaf.rotation.y)
			var k: float = swing(d["t"] - l[2])
			leaf.rotation.y = lerpf(leaf.get_meta("shut"), l[1], k)
		if d["t"] > 2.0:
			d["t"] = -1.0
	var i: int = 0
	while i < _moving.size():
		_moving[i]["t"] += dt
		if _moving[i]["t"] <= 0.0 or _board_frame(_moving[i], _moving[i]["t"]):
			i += 1
		else:
			_moving.remove_at(i)
