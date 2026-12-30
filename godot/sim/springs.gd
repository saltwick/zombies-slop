extends SimModule
## Springboards. The jump itself happens in the jumper's own machine (client/fun/map_motion.gd), this tells the others so they see the board bend and
## hear it, and throws whoever stood on it at the wrong moment. Message {t: "spring", id, k: how far out 0..1, l: jumps in rhythm} -> event spring{pid, id, k, l, n}.

var boards: Array[Springboards.Board] = []
var _c: Dictionary

func setup() -> void:
	_c = Data.row("attractions", "springboard")

func reset(_phase: String) -> void:
	boards = Springboards.read(sim.grid)

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "spring":
		return false
	for b: Springboards.Board in boards:
		if b.id != str(m.get("id", "")) or not p.alive() or not (m.get("k") is float or m.get("k") is int):
			continue
		var gap: Vector3 = Vector3(clampf(p.pos.x, b.rect.position.x, b.rect.end.x), p.pos.y, clampf(p.pos.z, b.rect.position.y, b.rect.end.y)) - p.pos
		if gap.length() > float(_c["reach"]) or p.pos.y < b.y - 1.0 or not sim.bucket(p, "spring", float(_c["rate"]), float(_c["rate"])):
			break
		var level: int = clampi(int(m.get("l", 0)) if m.get("l") is int else 0, 0, int(_c["levels"]))
		sim.ev("spring", {"pid": p.id, "id": b.id, "k": snappedf(clampf(float(m["k"]), 0.0, 1.0), 0.01), "l": level, "n": _toss(b)})
		break
	return true

## Everybody else on the board goes for a swim.
func _toss(b: Springboards.Board) -> int:
	var t: Dictionary = _c["toss"]
	var n: int = 0
	for z: Zom in sim.near(b.root + Vector3(b.dir.x, 0.0, b.dir.y) * b.len * 0.5, b.len):
		var k: float = b.along(z.pos)
		if n >= int(t["most"]) or k < float(_c["from"]) or z.big or z.gone or z.held or not AiCrowd.loose(z):
			continue
		var to: Vector3 = _landing(b, z.pos, float(t["far"]) * k)
		if not to.is_finite():
			continue
		z.atk = {}
		z.climb = {"link": "toss", "a": z.pos, "b": to, "n": sim.grid.node_at(to), "t": 0.0, "secs": float(t["secs"]), "up": float(t["up"])}
		z.state = E.ZS.CLIMB
		n += 1
	return n

func _landing(b: Springboards.Board, from: Vector3, far: float) -> Vector3:
	var d: float = far
	while d > 1.0:
		var q := Vector3(b.root.x + b.dir.x * (b.len + d), b.y - 1.0, from.z if b.dir.y == 0.0 else b.root.z + b.dir.y * (b.len + d))
		if b.dir.y != 0.0:
			q.x = from.x
		if sim.grid.node_at(q) >= 0:
			q.y = sim.grid.floor_at(q)
			if not sim.grid.blocked(q, 0.4):
				return q
		d -= 1.0
	return Vector3.INF
