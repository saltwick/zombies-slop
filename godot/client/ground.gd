class_name GroundPatches
extends RefCounted
## What lies on the floor (ice, water, fire ...), as far as my own movement cares. Fed by the server's `surf` events; the pictures are made elsewhere.
## data/movement.json "surfaces": "speed" (factor on walking speed) and "grip" (factor on acceleration, below 1 = slippery).

const FLAT := {}
var patches: Dictionary = {}          # id -> {kind, pos, r, len, yaw, row}

func clear() -> void:
	patches.clear()

func on_surf(e: Dictionary) -> void:
	match str(e.get("a", "")):
		"add":
			if e.get("pos") is Vector3 and not e.has("n"): # what burns on a wall is not under anybody's feet
				patches[int(e.get("id", 0))] = {"kind": str(e.get("kind", "")), "pos": e["pos"], "r": float(e.get("r", 1.0)), "len": float(e.get("len", 0.0)), "yaw": float(e.get("yaw", 0.0)),
					"clip": e.get("clip", Rect2()), "reload": float(e.get("reload", 1.0)), "gift": float(e.get("speed", 0.0)), "row": _row(str(e.get("kind", "")), float(e.get("speed", 0.0)))}
		"end":
			for id: Variant in e.get("ids", []):
				patches.erase(int(id))
		"morph":
			var p: Dictionary = patches.get(int(e.get("id", 0)), {})
			if not p.is_empty():
				p["kind"] = str(e.get("kind", ""))
				p["gift"] = float(e.get("speed", 0.0))
				p["reload"] = float(e.get("reload", 1.0))
				p["row"] = _row(p["kind"], p["gift"])
				p["pos"] = e.get("pos", p["pos"])
				p["r"] = float(e.get("r", p["r"]))
		"list":
			clear()
			for row: Dictionary in e.get("list", []):
				var one: Dictionary = row.duplicate()
				one["a"] = "add"
				on_surf(one)

## gift = what the owner's upgrades add to everybody's walking factor on it.
static func _row(kind: String, gift: float = 0.0) -> Dictionary:
	var row: Dictionary = (Data.row("surfaces", kind) as Dictionary).merged(Data.t("movement")["surfaces"].get(kind, {}), true)
	if gift != 0.0:
		row["speed"] = float(row.get("speed", 1.0)) + gift
	return row

## Factor on the reload time here, from the owner's upgrades. The best one counts.
func reload_at(pos: Vector3) -> float:
	var best: float = 1.0
	for id: int in patches:
		var p: Dictionary = patches[id]
		if float(p.get("reload", 1.0)) < best and inside(p, pos):
			best = p["reload"]
	return best

## The row of the patch under these feet, {} for plain floor. The fastest one wins.
func at(pos: Vector3) -> Dictionary:
	if patches.is_empty():
		return FLAT
	var best: Dictionary = FLAT
	for id: int in patches:
		var p: Dictionary = patches[id]
		if inside(p, pos) and float(p["row"].get("speed", 1.0)) >= float(best.get("speed", 0.0)):
			best = p["row"]
	return best

static func inside(p: Dictionary, pos: Vector3) -> bool:
	var c: Vector3 = p["pos"]
	if absf(pos.y - c.y) > 0.8:
		return false
	var clip: Rect2 = p.get("clip", Rect2()) # ice on a pool ends where the pool ends
	if clip.has_area() and not clip.has_point(Vector2(pos.x, pos.z)):
		return false
	var d := Vector2(pos.x - c.x, pos.z - c.z)
	var half: float = p["len"] * 0.5
	if half > 0.0: # a strip: distance to its middle line
		var along := Vector2(-sin(p["yaw"]), -cos(p["yaw"]))
		d -= along * clampf(d.dot(along), -half, half)
	return d.length_squared() <= p["r"] * p["r"]
