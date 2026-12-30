class_name SurgeZone
extends RefCounted
## The room a surge clears, and the shape of the water in it. Pure: the sim kills by it, the client draws and dives by it.

const DIRS: Array[Vector2] = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]

var id: String
var item: Dictionary
var row: Dictionary            # data/surges.json
var rect: Rect2                # x and z in metres
var y: float                   # floor of the room
var dir: Vector2               # where the wave runs
var long: float                # metres from end to end

static func of(g: MapGrid, it: Dictionary) -> SurgeZone:
	var z := SurgeZone.new()
	z.id = str(it["id"])
	z.item = it
	z.row = Data.row("surges", str(it.get("surge", "")))
	var a: Dictionary = it.get("zone", {})
	z.rect = Rect2(float(a.get("x0", 0)) * 2.0, float(a.get("z0", 0)) * 2.0, (float(a.get("x1", 0)) - float(a.get("x0", 0)) + 1.0) * 2.0, (float(a.get("z1", 0)) - float(a.get("z0", 0)) + 1.0) * 2.0)
	z.y = float((g.rooms.get(str(a.get("room", "")), {}) as Dictionary).get("h", 0.0))
	z.dir = DIRS[clampi(int(a.get("dir", 1)) - 1, 0, 3)]
	z.long = absf(z.rect.size.dot(z.dir))
	return z

static func all(g: MapGrid) -> Array[SurgeZone]:
	var out: Array[SurgeZone] = []
	for it: Dictionary in g.items_of("surge"):
		out.append(of(g, it))
	return out

func holds(p: Vector3, height: float) -> bool:
	return rect.has_point(Vector2(p.x, p.z)) and p.y < y + height and p.y > y - 4.0

## Metres from the end where the wave starts.
func along(p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	return (q - rect.position).dot(dir) if dir.x + dir.y > 0.0 else (q - rect.end).dot(dir)

func point(u: float, side: float) -> Vector3:
	var from: Vector2 = rect.position if dir.x + dir.y > 0.0 else rect.end
	var q: Vector2 = from + dir * u
	return Vector3(q.x if dir.x != 0.0 else rect.position.x + side * rect.size.x, y, q.y if dir.y != 0.0 else rect.position.y + side * rect.size.y)

## Height of the water above the floor of the room, `since` seconds after the front came past. The same everywhere, only later.
func level(since: float) -> float:
	var rise: float = row["rise"]
	var fall: float = row["fall"]
	var crest: float = row["crest"]
	var flood: float = row["flood"]
	if since <= 0.0:
		return 0.0
	if since < rise:
		return crest * since / rise
	if since < rise + fall:
		return lerpf(crest, flood, (since - rise) / fall)
	return flood * pow(maxf(0.0, 1.0 - (since - rise - fall) / float(row["drain"])), 1.5)

## Seconds from the start until everything is dry again.
func total() -> float:
	if row["shape"] == "cloud":
		return row["secs"]
	return long / float(row["speed"]) + float(row["rise"]) + float(row["fall"]) + float(row["drain"])
