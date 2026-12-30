class_name SlideHoles
extends RefCounted
## Where a water slide goes through a wall: finds the places on the curve and cuts the painted wall faces of WorldShell there.
## Bodies in a slide never ask the grid, so its walls stay as they are.

const EDGE := 0.28                       # how much bigger than the tube the hole is

## {slide, at (centre line in the wall), n (along the slide), half (of the hole: sideways, up), off (its middle seen from `at`)}
static func find(g: MapGrid) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for q: SlidePath in g.slides:
		var last: int = -99
		for i: int in q.spots.size():
			var p: Vector3 = q.spots[i]
			if i - last < 12 or not _in_wall(g, p):
				continue
			last = i
			var d: Vector3 = q.flat_dir(i * SlidePath.DS)
			var n: Vector3 = Vector3(signf(d.x), 0, 0) if absf(d.x) > absf(d.z) else Vector3(0, 0, signf(d.z))
			var big: float = q.r + SlidePath.WALL + EDGE
			# faces are 2 m wide: the hole takes all of those it touches
			var mid: float = p.z if n.x != 0.0 else p.x
			var a: float = floorf((mid - q.r - SlidePath.WALL) * 0.5) * 2.0
			var b: float = ceilf((mid + q.r + SlidePath.WALL) * 0.5) * 2.0
			var plane: float = roundf((p.x if n.x != 0.0 else p.z) * 0.5) * 2.0
			var at := Vector3(plane, p.y, p.z) if n.x != 0.0 else Vector3(p.x, p.y, plane)
			var side: float = n.x if n.x != 0.0 else -n.z              # sideways = (-n.z, 0, n.x)
			out.append({"slide": q.id, "at": at, "n": n, "half": Vector2((b - a) * 0.5, big), "off": Vector2(((a + b) * 0.5 - mid) * side, 0.0)})
	return out

static func _in_wall(g: MapGrid, p: Vector3) -> bool:
	for dx: float in [-0.2, 0.2]:
		var i: int = floori(p.z * 0.5) * g.width + floori((p.x + dx) * 0.5)
		for k: int in range(g.cell_prim[i], g.cell_prim[i + 1]):
			var o: int = g.prim_ix[k]
			if g.prim_kind[o] == MapGrid.K_WALL and g.prim_type[o] == MapGrid.P_BOX:
				var f: int = o * 8
				if p.x > g.prim_f[f] - 0.05 and p.x < g.prim_f[f + 2] + 0.05 and p.z > g.prim_f[f + 1] - 0.05 and p.z < g.prim_f[f + 3] + 0.05 and p.y > g.prim_f[f + 6] and p.y < g.prim_f[f + 7]:
					return true
	return false

## Splits the wall rows of the shell that a hole touches into what is below and what is above it.
static func cut(shell: WorldShell) -> void:
	for h: Dictionary in find(shell.g):
		var at: Vector3 = h["at"]
		var n: Vector3 = h["n"]
		var along: int = 2 if n.x != 0.0 else 0
		var across: int = 0 if n.x != 0.0 else 2
		var half: Vector2 = h["half"]
		var mid: float = at[along] + float(h["off"].x) * (n.x if n.x != 0.0 else -n.z)
		var y0: float = at.y - half.y
		var y1: float = at.y + half.y
		var out: Array[Dictionary] = []
		for w: Dictionary in shell.walls:
			var p: Vector3 = w["pos"]
			if absf((w["n"] as Vector3).dot(n)) < 0.9 or absf(p[across] - at[across]) > 0.4 or absf(p[along] - mid) > half.x - 0.5 or float(w["hi"]) <= y0 or float(w["lo"]) >= y1:
				out.append(w)
				continue
			var y: Array = w["y"]
			if float(w["lo"]) < y0 - 0.05:
				var low: Dictionary = w.duplicate()
				low["y"] = [y[0], y[1], y0, y0]
				low["hi"] = y0
				if low["kind"] == WorldShell.FULL:
					low["kind"] = WorldShell.RISER
				out.append(low)
			if float(w["hi"]) > y1 + 0.05:
				var high: Dictionary = w.duplicate()
				high["y"] = [y1, y1, y[2], y[3]]
				high["lo"] = y1
				high["kind"] = WorldShell.HEADER
				out.append(high)
		shell.walls = out

## How much of a rail (2 m, middle `at`) is left beside a slide that crosses it: (shift along it, share of its length).
static func rail(g: MapGrid, at: Vector3, along_x: bool) -> Vector2:
	var axis: int = 0 if along_x else 2
	var out := Vector2(0.0, 1.0)
	for q: SlidePath in g.slides:
		if not q.box.grow(0.5).has_point(at + Vector3.UP):
			continue
		for i: int in q.spots.size():
			var c: Vector3 = q.spots[i]
			if absf(c[2 - axis] - at[2 - axis]) > 0.2 or c.y - q.r > at.y + 1.1 or c.y + q.r < at.y:
				continue
			var wide: float = q.r + SlidePath.WALL + 0.12
			var a: float = at[axis] - 1.0
			var b: float = at[axis] + 1.0
			if c[axis] - wide >= b or c[axis] + wide <= a:
				continue
			if c[axis] > at[axis]:
				b = maxf(a, c[axis] - wide)
			else:
				a = minf(b, c[axis] + wide)
			out = Vector2((a + b) * 0.5 - at[axis], (b - a) * 0.5)
	return out
