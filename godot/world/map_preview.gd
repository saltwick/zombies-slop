class_name MapPreview
extends RefCounted
## Top view of a map as pictures, one per storey, drawn without a GPU: for docs/maps/*.png and the dev panel.
## MapPreview.images(patched_map) -> Array[Image]. ascii(patched_map) gives the same as text.

const PX := 16                   # per 2 m cell
const FOOT := 44                 # room for the legend
const SOLID := Color("#14121f")
const ITEM := {
	"grenades": ["F", Color("#e8e2d0")], "wallbuy": ["G", Color("#e8e2d0")], "perk": ["P", Color("#5be37d")], "altar": ["A", Color("#c07bff")], "tutor": ["T", Color("#c07bff")],
	"bench": ["B", Color("#ffb347")], "machine": ["M", Color("#ff6ad5")], "power": ["!", Color("#fff04d")], "box": ["?", Color("#4fc3ff")],
	"portal": ["O", Color("#ff6ad5")], "exit": ["X", Color("#ff6ad5")], "shrine": ["S", Color("#ff8080")], "dial": ["D", Color("#9fb4ff")],
	"case": ["C", Color("#4fc3ff")], "banana": ["$", Color("#ffe14d")],
}
const LEGEND := "G GUN  F GRENADES  P PERK  A ALTAR  T TUTOR  B BENCH  M MACHINE  ! POWER  ? BOX  O PORTAL  C CASE  $ BANANA  + QUEST"
const GLYPHS := {
	"A": "757550", "B": "656560", "C": "344430", "D": "655560", "E": "746470", "F": "746440", "G": "345530", "H": "557550", "I": "722270", "J": "111520", "K": "556550", "L": "444470", "M": "577550", "N": "655550",
	"O": "255520", "P": "656440", "Q": "255730", "R": "656550", "S": "342160", "T": "722220", "U": "555570", "V": "555520", "W": "557750", "X": "552550", "Y": "552220", "Z": "712470",
	"0": "255520", "1": "262270", "2": "612470", "3": "612160", "4": "557110", "5": "746160", "6": "347570", "7": "711220", "8": "757570", "9": "757160",
	"!": "222020", "?": "612020", "$": "363620", "+": "027200", "-": "007000", ".": "000020", "'": "220000", "&": "252530", "/": "112440", ":": "020200",
}

var walk: MapWalk
var grid: MapGrid
var level_of: PackedInt32Array   # room index -> level
var levels: int = 1

static func images(map: Dictionary) -> Array[Image]:
	var p := MapPreview.new()
	p._setup(map)
	var out: Array[Image] = []
	for l: int in p.levels:
		out.append(p._draw(l))
	return out

static func ascii(map: Dictionary) -> String:
	var p := MapPreview.new()
	p._setup(map)
	var out: String = ""
	for l: int in p.levels:
		out += "level %d\n%s\n" % [l, p._text(l)]
	return out

func _setup(map: Dictionary) -> void:
	walk = MapWalk.new()
	walk.setup(map)
	grid = walk.grid
	level_of.resize(grid.room_ids.size())
	level_of.fill(0)
	var ys: Array = []                            # storeys: rooms whose floors are less than 2.5 m apart are drawn together
	for id: String in grid.room_ids:
		if not ys.has(float(grid.rooms[id]["h"])):
			ys.append(float(grid.rooms[id]["h"]))
	ys.sort()
	var storey: Dictionary = {}
	for i: int in ys.size():
		levels += 1 if i > 0 and ys[i] - storey.keys()[-1] >= 2.5 else 0
		storey[ys[i]] = levels - 1
	for i: int in grid.room_ids.size():
		level_of[i] = storey[float(grid.rooms[grid.room_ids[i]]["h"])]

func _on(level: int, pos: Vector3) -> bool:
	var n: int = grid.node_at(pos)
	return n < 0 or level_of[grid.span_room[n]] == level

func _draw(level: int) -> Image:
	var img := Image.create_empty(grid.width * PX, grid.depth * PX + FOOT, false, Image.FORMAT_RGB8)
	img.fill(SOLID)
	for n: int in grid.node_count():
		if level_of[grid.span_room[n]] == level:
			_cell(img, n)
	for w: Dictionary in grid.waters:
		if not _on(level, Vector3(float(w["x0"]) * 2.0 + 1.0, float(w["level"]) + 0.3, float(w["z0"]) * 2.0 + 1.0)):
			continue
		_blend(img, Rect2i(int(w["x0"]) * PX, int(w["z0"]) * PX, int(w["x1"] - w["x0"] + 1) * PX, int(w["z1"] - w["z0"] + 1) * PX), Color(0.2, 0.55, 1.0, 0.45))
	_edges(img, level)
	for r: int in grid.room_ids.size():
		if level_of[r] == level:
			_ring(img, r)
	for w: Dictionary in grid.windows.values():
		if _on(level, w["into"]):
			_box(img, w["face"], 5, Color("#ffd23f"))
	for s: Dictionary in grid.spawns["ground"]:
		if _on(level, s["pos"]):
			_box(img, s["pos"], 3, Color("#ff3b30"))
	for p: Vector3 in grid.spawns["players"]:
		if _on(level, p):
			_box(img, p, 3, Color("#7dff6b"))
	for key: String in grid.quest:
		if grid.quest[key] is Array:
			for q: Variant in grid.quest[key]:
				if q is Dictionary and q.has("pos") and _on(level, q["pos"]):
					_say(img, "+", _px(q["pos"]), Color("#ffa0c8"))
	for l: Dictionary in grid.links:
		for end: String in ["from", "to"]:
			if _on(level, l[end]):
				_box(img, l[end], 4, Color("#00e5c8"))
	for it: Dictionary in grid.items.values():
		if _on(level, it["stand"]):
			var look: Array = ITEM.get(it["kind"], ["*", Color("#bbbbbb")])
			_box(img, it["pos"], 5, look[1])
			_say(img, look[0], _px(it["pos"]), Color.BLACK)
	_names(img, level)
	_foot(img, level)
	return img

func _cell(img: Image, n: int) -> void:
	var i: int = grid.span_cell[n]
	var at := Vector2i(i % grid.width, i / grid.width) * PX
	var room: Dictionary = grid.rooms[grid.node_room(n)]
	var c := Color.from_hsv(fposmod(str(room.get("theme", grid.node_room(n))).hash() * 0.000137, 1.0), 0.28, 0.42)
	var h: float = grid.node_center(n).y - float(room["h"])
	c = c.lightened(clampf(h * 0.1, 0.0, 0.45)) if h >= 0.0 else c.darkened(clampf(-h * 0.12, 0.0, 0.4))
	if grid.span_block[n] >= 0:
		c = Color("#e07b1a") if grid.doors.has(grid.block_ids[grid.span_block[n]]) else Color("#5a3b30")
	img.fill_rect(Rect2i(at, Vector2i(PX, PX)), c)
	img.fill_rect(Rect2i(at, Vector2i(PX, 1)), c.darkened(0.15))
	img.fill_rect(Rect2i(at, Vector2i(1, PX)), c.darkened(0.15))
	if grid.span_dir[n]:                      # steps, brighter towards the top
		var along_x: bool = grid.span_dir[n] <= 2
		var up: bool = (grid.span_dir[n] % 2 == 1) == (grid.span_rise[n] > 0.0)
		for k: int in 4:
			var shade: Color = c.lightened(0.12 * (k if up else 3 - k))
			img.fill_rect(Rect2i(at + (Vector2i(k * 4, 0) if along_x else Vector2i(0, k * 4)), Vector2i(3, PX) if along_x else Vector2i(PX, 3)), shade)
	elif grid.span_flags[n] & MapGrid.SPAN_PROP:
		img.fill_rect(Rect2i(at + Vector2i(3, 3), Vector2i(PX - 6, PX - 6)), Color("#8d6e4a"))
	elif not walk.there[n] and not room.get("apart", false) and grid.span_block[n] < 0:
		var paint: Color = Color("#8a5cff") if walk.blip()[n] else Color("#ff2020")      # violet: Blip only, red: nobody
		for k: int in PX / 4:
			img.fill_rect(Rect2i(at + Vector2i(k * 4, k * 4), Vector2i(3, 3)), paint)

func _edges(img: Image, level: int) -> void:
	for p: int in grid.prim_type.size():
		var o: int = p * 8
		var y: float = grid.prim_f[o + 6]
		var mid := Vector3(grid.prim_f[o], y + 0.4, grid.prim_f[o + 1])
		if grid.prim_type[p] == MapGrid.P_BOX:
			var a := Vector2i(roundi(grid.prim_f[o] * PX * 0.5), roundi(grid.prim_f[o + 1] * PX * 0.5))
			var b := Vector2i(roundi(grid.prim_f[o + 2] * PX * 0.5), roundi(grid.prim_f[o + 3] * PX * 0.5))
			mid.x = (grid.prim_f[o] + grid.prim_f[o + 2]) * 0.5
			mid.z = (grid.prim_f[o + 1] + grid.prim_f[o + 3]) * 0.5
			if not (_on(level, mid + Vector3(0.6, 0, 0.6)) or _on(level, mid - Vector3(0.6, 0, 0.6))) or absf(y - _height(level, mid)) > 1.5:
				continue
			var c: Color = [Color("#f4f0ff"), Color.WHITE, Color.WHITE, Color("#ff9a3d"), Color("#9be7ff"), Color("#ffd23f"), Color("#5a3b30")][grid.prim_kind[p]]
			img.fill_rect(Rect2i(a, (b - a).max(Vector2i(2, 2))), c)
		elif _on(level, mid):
			_box(img, mid, 5, Color("#8d6e4a"))

func _height(level: int, near: Vector3) -> float:
	for d: Vector3 in [Vector3(0.6, 0, 0.6), Vector3(-0.6, 0, -0.6)]:
		var n: int = grid.node_at(near + d)
		if n >= 0 and level_of[grid.span_room[n]] == level:
			return grid.node_center(n).y
	return near.y

func _ring(img: Image, room: int) -> void:
	if grid.rooms[grid.room_ids[room]].get("apart", false):
		return
	var r: Rect2i = walk.ring(room)
	if r.size == Vector2i.ZERO:
		return
	var a: Vector2i = r.position * PX + Vector2i(PX, PX) / 2
	var b: Vector2i = (r.end - Vector2i.ONE) * PX + Vector2i(PX, PX) / 2
	for x: int in range(a.x, b.x, 6):
		img.fill_rect(Rect2i(x, a.y, 3, 2), Color("#36f0ff"))
		img.fill_rect(Rect2i(x, b.y, 3, 2), Color("#36f0ff"))
	for z: int in range(a.y, b.y, 6):
		img.fill_rect(Rect2i(a.x, z, 2, 3), Color("#36f0ff"))
		img.fill_rect(Rect2i(b.x, z, 2, 3), Color("#36f0ff"))

func _names(img: Image, level: int) -> void:
	for r: int in grid.room_ids.size():
		if level_of[r] != level:
			continue
		var row: Dictionary = grid.rooms[grid.room_ids[r]]
		var a: Array = row["rects"][0] if row.has("rects") else [row["x0"], row["z0"], row["x1"], row["z1"]]
		var at := Vector2i(roundi((float(a[0]) + float(a[2]) + 1.0) * PX * 0.5), roundi((float(a[1]) + float(a[3]) + 1.0) * PX * 0.5) - PX)
		var name: String = str(row.get("name", grid.room_ids[r])).to_upper()
		_blend(img, Rect2i(at - Vector2i(name.length() * 2 + 2, 4), Vector2i(name.length() * 4 + 4, 9)), Color(0, 0, 0, 0.6))
		_say(img, name, at, Color.WHITE)

func _foot(img: Image, level: int) -> void:
	var y: int = grid.depth * PX
	var title: String = "%s  LEVEL %d  %s" % [str(grid.map.get("name", grid.map.get("id", ""))).to_upper(), level, str(grid.map.get("layout", {}).get("picks", {})).to_upper()]
	var width_: int = grid.width * PX / 4 - 2
	var line: int = 0
	for t: String in [title, LEGEND, "YELLOW WINDOW  RED GROUND SPAWN  GREEN PLAYERS  ORANGE DOOR  CYAN DOTS LOOP  VIOLET BLIP ONLY"]:
		while t != "" and line < 5:
			_say(img, t.left(width_), Vector2i(4 + mini(t.length(), width_) * 2, y + 7 + line * 8), Color("#cfc8e8"))
			t = t.substr(width_)
			line += 1

func _px(pos: Vector3) -> Vector2i:
	return Vector2i(roundi(pos.x * PX * 0.5), roundi(pos.z * PX * 0.5))

func _box(img: Image, pos: Vector3, half: int, c: Color) -> void:
	img.fill_rect(Rect2i(_px(pos) - Vector2i(half, half), Vector2i(half * 2 + 1, half * 2 + 1)), Color.BLACK)
	img.fill_rect(Rect2i(_px(pos) - Vector2i(half - 1, half - 1), Vector2i(half * 2 - 1, half * 2 - 1)), c)

func _blend(img: Image, r: Rect2i, c: Color) -> void:
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			img.set_pixel(x, y, img.get_pixel(x, y).lerp(Color(c, 1.0), c.a))

## 3 x 5 letters, centred. Each octal digit of a glyph is one row.
func _say(img: Image, t: String, mid: Vector2i, c: Color) -> void:
	var x: int = mid.x - t.length() * 2
	for ch: String in t:
		var rows: String = GLYPHS.get(ch, "")
		for r: int in mini(rows.length(), 5):
			for b: int in 3:
				var p := Vector2i(x + b, mid.y - 2 + r)
				if rows[r].to_int() & (4 >> b) and Rect2i(Vector2i.ZERO, img.get_size()).has_point(p):
					img.set_pixelv(p, c)
		x += 4

func _text(level: int) -> String:
	var rows: Array[PackedStringArray] = []
	for z: int in grid.depth:
		var row := PackedStringArray()
		for x: int in grid.width:
			var c: String = "#"
			var i: int = z * grid.width + x
			for n: int in range(grid.cell_first[i], grid.cell_first[i] + grid.cell_count[i]):
				if level_of[grid.span_room[n]] == level:
					c = "." if walk.there[n] else ("^" if walk.blip()[n] else "x")
					if grid.span_block[n] >= 0:
						c = "D"
					elif grid.span_dir[n]:
						c = "/"
					elif grid.span_flags[n] & MapGrid.SPAN_PROP:
						c = "p"
			row.append(c)
		rows.append(row)
	var put := func(pos: Vector3, c: String) -> void:
		if _on(level, pos):
			rows[floori(pos.z * 0.5)][floori(pos.x * 0.5)] = c
	for w: Dictionary in grid.windows.values():
		if _on(level, w["into"]):
			rows[int(w["z"])][int(w["x"])] = "W"
	for s: Dictionary in grid.spawns["ground"]:
		put.call(s["pos"], "g")
	for it: Dictionary in grid.items.values():
		put.call(it["stand"], ITEM.get(it["kind"], ["*"])[0])
	var out: String = ""
	for row: PackedStringArray in rows:
		out += "".join(row) + "\n"
	return out
