class_name SlideBuild
extends RefCounted
## Compile step for the `slides` of a map: the tube as something solid from outside, its posts, and the two ways through it for the nav.
## Bodies stop at it, shots do not: it is thin plastic. Used by MapCompiler only.

const PIECE := 4                      # samples per solid box: 1 m

static var _table: Dictionary = {}

## data/slides.json, also without autoloads: the map tools compile maps too.
static func table() -> Dictionary:
	if _table.is_empty():
		_table = MapLoader.table("res://data/slides.json")
	return _table

## Before the prims are stored.
static func solids(c: MapCompiler) -> void:
	for q: SlidePath in SlidePath.read(c.g):
		c.g.slides.append(q)
		var out: float = q.r + SlidePath.WALL
		var last: int = q.spots.size() - 1 - roundi(SlidePath.LIP / SlidePath.DS)
		for i: int in range(roundi(1.0 / SlidePath.DS), last, PIECE):
			var a: Vector3 = q.spots[i]
			var b: Vector3 = q.spots[mini(i + PIECE, last)]
			var mid: Vector3 = (a + b) * 0.5
			var way := Vector2(b.x - a.x, b.z - a.z)
			var bend: float = absf(q.bends[i])
			# two boxes make the round tube a little less square: a wide one round the middle, a slim one over the full height
			_box(c, mid, way, out, bend, minf(a.y, b.y) - out * 0.62, maxf(a.y, b.y) + out * 0.62)
			_box(c, mid, way, out * 0.6, bend, minf(a.y, b.y) - out, maxf(a.y, b.y) + out)
		if q.is_jammed(c.g):
			_jam(c, q)
		for p: Dictionary in posts(c.g, q):
			_post(c, p)

## The ordinary shell stops short of both mouths to let a rider board.
## Plug those gaps and give the protruding float and beak round bodies.
## As on machines, shots stop at the real height but bodies cannot Blip
## onto the prop. All shapes disappear with the layout blocker.
static func _jam(c: MapCompiler, q: SlidePath) -> void:
	var block: int = c.g.block_ix[q.jam]
	var mid := q.duck_center()
	var front := mid - q.flat_dir(0.0) * q.r
	var base := q.floor_at(0.0).y - 0.1
	var top := base + 2.0 * q.r + 0.2
	for p: Vector3 in [mid, front]:
		var r := q.r + SlidePath.WALL if p == mid else q.r * 0.5
		var cells := c.cells_in(p.x - r, p.z - r, p.x + r, p.z + r)
		for flag: int in [MapGrid.PF_BODY, MapGrid.PF_SHOT]:
			var height := maxf(top, base + 4.0) if flag == MapGrid.PF_BODY else top
			c.add_prim(MapGrid.P_CYL, flag | MapGrid.PF_FREE, MapGrid.K_PROP, block, [p.x, p.z, r, 0, 0, 0, base, height], cells)
	for end: float in [0.0, q.length]:
		var a := q.at(end)
		var b := q.at(SlidePath.LIP if end == 0.0 else q.length - SlidePath.LIP)
		_box(c, (a + b) * 0.5, Vector2(b.x - a.x, b.z - a.z), q.r + SlidePath.WALL, 0.0, minf(a.y, b.y) - q.r - 0.1, maxf(a.y, b.y) + q.r + 0.1, block)

static func _box(c: MapCompiler, mid: Vector3, way: Vector2, half: float, bend: float, y0: float, y1: float, block: int = -1) -> void:
	var hx: float = way.length() * 0.5 * (1.0 + bend * half)        # the outer side of a bend is longer
	var u: Vector2 = way.normalized()
	var ex: float = absf(u.x) * hx + absf(u.y) * half
	var ez: float = absf(u.y) * hx + absf(u.x) * half
	c.add_prim(MapGrid.P_OBB, MapGrid.PF_BODY | MapGrid.PF_FREE, MapGrid.K_PROP, block, [mid.x, mid.z, hx, half, u.x, -u.y, y0, y1], c.cells_in(mid.x - ex, mid.z - ez, mid.x + ex, mid.z + ez))

static func _post(c: MapCompiler, p: Dictionary) -> void:
	var at: Vector3 = p["at"]
	var r: float = p["r"]
	c.add_prim(MapGrid.P_CYL, MapGrid.PF_BODY | MapGrid.PF_SHOT | MapGrid.PF_FREE, MapGrid.K_PROP, -1, [at.x, at.z, r, 0, 0, 0, at.y, p["top"]], c.cells_in(at.x - r, at.z - r, at.x + r, at.z + r))

## {at (foot), top, r, mast}: a mast in the middle of every corkscrew, and the posts of the row ([x, y of the floor, z]) up to the tube over them.
static func posts(g: MapGrid, q: SlidePath) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a: Dictionary in q.axes:
		var foot := Vector3(a["at"].x, 0.0, a["at"].y)
		foot.y = _floor(g, Vector3(foot.x, float(a["y0"]), foot.z))
		out.append({"at": foot, "top": float(a["y1"]) + q.r * 2.0 + 0.5, "r": 0.24, "mast": true})
	for p: Array in q.row.get("posts", []):
		var foot := Vector3(p[0], p[1], p[2])
		var over: float = INF
		for i: int in q.spots.size():
			if Vector2(q.spots[i].x - foot.x, q.spots[i].z - foot.z).length() < 0.45 and q.spots[i].y > foot.y:
				over = minf(over, q.spots[i].y)
		if over < INF:
			out.append({"at": foot, "top": over - q.r - SlidePath.WALL, "r": 0.14, "mast": false})
	return out

static func _floor(g: MapGrid, p: Vector3) -> float:
	var best: float = INF
	var i: int = floori(p.z * 0.5) * g.width + floori(p.x * 0.5)
	for s: int in range(g.cell_first[i], g.cell_first[i] + g.cell_count[i]):
		if g.span_floor[s] <= p.y + 0.6:
			best = minf(best, g.span_floor[s])
	return best if best < INF else p.y

## After the grid stands: down for everybody, up only for zombies. Nobody else gets a grip.
static func ways(g: MapGrid) -> void:
	for q: SlidePath in g.slides:
		q.top_node = g.node_at(q.top_at + Vector3.UP * 0.1)
		q.foot_node = g.node_at(q.foot_at + Vector3.UP * 0.1)
		var t: Dictionary = table()["zombies"]
		var top: Vector3 = Vector3(q.top_at.x, g.floor_at(q.top_at), q.top_at.z)
		var foot: Vector3 = Vector3(q.foot_at.x, g.floor_at(q.foot_at), q.foot_at.z)
		for down: bool in [true, false]:
			var secs: float = q.length / float(t["down" if down else "up"])
			var l: Dictionary = {"id": q.id + (".down" if down else ".up"), "kind": "slide", "slide": q.id, "both": false, "secs": secs,
				"from": top if down else foot, "to": foot if down else top, "a": q.top_node if down else q.foot_node, "b": q.foot_node if down else q.top_node}
			if not down:
				l["who"] = "zombies"
			if q.jam != "":
				l["needs"] = q.jam
			g.links.append(l)
