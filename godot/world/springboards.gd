class_name Springboards
extends RefCounted
## The `springboards` of a map: {id, room, x0, z0, x1, z1, dir (1 +x, 2 -x, 3 +z, 4 -z: from the fixed end to the tip)}. The floor they lie on is an ordinary
## room of the map, so zombies walk on it by themselves. Pure data, used by the sim, the body and the view.

const DIRS: Array[Vector2] = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]

class Board:
	extends RefCounted
	var id: String
	var rect: Rect2            # x and z in metres
	var y: float               # top of the board at rest
	var dir: Vector2           # to the tip
	var root: Vector3          # middle of the fixed end
	var len: float
	var wide: float

	## 0 at the fixed end, 1 at the tip, -1 when these feet are not on it.
	func along(p: Vector3, slack: float = 0.35) -> float:
		if absf(p.y - y) > 0.35:
			return -1.0
		var u: float = (p.x - root.x) * dir.x + (p.z - root.z) * dir.y
		var side: float = absf((p.x - root.x) * dir.y - (p.z - root.z) * dir.x)
		return clampf(u / len, 0.0, 1.0) if u >= 0.0 and u <= len + slack and side <= wide * 0.5 + slack else -1.0

static func read(g: MapGrid) -> Array[Board]:
	var out: Array[Board] = []
	for r: Dictionary in g.map.get("springboards", []):
		var b := Board.new()
		b.id = str(r["id"])
		b.rect = Rect2(float(r["x0"]) * MapGrid.CELL, float(r["z0"]) * MapGrid.CELL, (float(r["x1"]) - float(r["x0"]) + 1.0) * MapGrid.CELL, (float(r["z1"]) - float(r["z0"]) + 1.0) * MapGrid.CELL)
		b.dir = DIRS[clampi(int(r.get("dir", 1)) - 1, 0, 3)]
		b.y = float((g.rooms.get(str(r.get("room", "")), {}) as Dictionary).get("h", 0.0))
		var mid: Vector2 = b.rect.get_center()
		var half: float = absf(b.rect.size.dot(b.dir)) * 0.5
		b.len = half * 2.0
		b.wide = absf(b.rect.size.x * b.dir.y) + absf(b.rect.size.y * b.dir.x)
		b.root = Vector3(mid.x - b.dir.x * half, b.y, mid.y - b.dir.y * half)
		out.append(b)
	return out
