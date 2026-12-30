extends MapPreview
## The map preview of world/map_preview.gd with layers that can be switched off.

const LAYERS: Array[String] = ["items", "windows", "zombie spawns", "player spawns", "quest", "links", "loop", "water", "names"]

var on: Dictionary = {}

## One picture per level of an already patched map. Also hands back the preview (its grid lists the items).
static func render(map: Dictionary, layers: Dictionary) -> Array:
	var p: MapPreview = (load("res://ui/dev/dev_map.gd") as GDScript).new()
	p.set("on", layers)
	p._setup(map)
	var out: Array[Image] = []
	for l: int in p.levels:
		out.append(p._draw(l))
	return [out, p]

func _draw(level: int) -> Image:
	var img := Image.create_empty(grid.width * PX, grid.depth * PX, false, Image.FORMAT_RGB8)
	img.fill(SOLID)
	for n: int in grid.node_count():
		if level_of[grid.span_room[n]] == level:
			_cell(img, n)
	if on.get("water", true):
		for w: Dictionary in grid.waters:
			_blend(img, Rect2i(int(w["x0"]) * PX, int(w["z0"]) * PX, int(w["x1"] - w["x0"] + 1) * PX, int(w["z1"] - w["z0"] + 1) * PX), Color(0.2, 0.55, 1.0, 0.45))
	_edges(img, level)
	if on.get("loop", true):
		for r: int in grid.room_ids.size():
			if level_of[r] == level:
				_ring(img, r)
	if on.get("windows", true):
		for w: Dictionary in grid.windows.values():
			if _on(level, w["into"]):
				_box(img, w["face"], 5, Color("#ffd23f"))
	if on.get("zombie spawns", true):
		for s: Dictionary in grid.spawns["ground"]:
			if _on(level, s["pos"]):
				_box(img, s["pos"], 3, Color("#ff3b30"))
	if on.get("player spawns", true):
		for p: Vector3 in grid.spawns["players"]:
			if _on(level, p):
				_box(img, p, 3, Color("#7dff6b"))
	if on.get("quest", true):
		for key: String in grid.quest:
			if grid.quest[key] is Array:
				for q: Variant in grid.quest[key]:
					if q is Dictionary and q.has("pos") and _on(level, q["pos"]):
						_say(img, "+", _px(q["pos"]), Color("#ffa0c8"))
	if on.get("links", true):
		for l: Dictionary in grid.links:
			for end: String in ["from", "to"]:
				if _on(level, l[end]):
					_box(img, l[end], 4, Color("#00e5c8"))
	if on.get("items", true):
		for it: Dictionary in grid.items.values():
			if _on(level, it["stand"]):
				var look: Array = ITEM.get(it["kind"], ["*", Color("#bbbbbb")])
				_box(img, it["pos"], 5, look[1])
				_say(img, look[0], _px(it["pos"]), Color.BLACK)
	if on.get("names", true):
		_names(img, level)
	return img
