class_name IceBlocks
extends RefCounted
## Ice Wall on this machine: makes the blocks solid in my own grid, lets them rise there and takes them out again, so walking, standing on top, bullets and
## Blip see them without knowing. The rules are core/ice_wall_rules.gd, the same the host uses. How it looks: ice_wall.gd.

class Wall:
	var pid: int
	var rise: float
	var age: float
	var rows: Dictionary = {}     # block number -> its row
	var prims: Dictionary = {}    # block number -> prim
	var all: PackedInt32Array
	var grid: MapGrid

var ctx
var walls: Dictionary[int, Wall] = {}

func setup(c) -> void:
	ctx = c
	ctx.on("wall", _on_wall)

func reset() -> void:
	for id: int in walls.keys():
		_drop(id)

## The id of a wall somebody has standing, 0 = none.
func mine(pid: int) -> int:
	for id: int in walls:
		if walls[id].pid == pid:
			return id
	return 0

func _on_wall(e: Dictionary) -> void:
	var id: int = int(e.get("id", 0))
	match str(e.get("a", "")):
		"add": _add(e)
		"list":
			reset()
			for row: Dictionary in e.get("list", []):
				_add(row)
		"break":
			var w: Wall = walls.get(id)
			var i: int = int(e.get("i", -1))
			if w and w.prims.has(i):
				IceWallRules.gone(w.grid, w.prims[i])
				w.prims.erase(i)
				w.rows.erase(i)
				if w.prims.is_empty():
					_drop(id)
		"fall": _drop(id)

func _add(e: Dictionary) -> void:
	var id: int = int(e["id"])
	_drop(id)
	var w := Wall.new()
	w.pid = int(e.get("pid", 0))
	w.rise = float(e.get("rise", 0.5))
	w.age = float(e.get("age", 0.0))
	w.grid = ctx.grid
	var rows: Array = e.get("blocks", [])
	w.all = IceWallRules.put(w.grid, float(e.get("yaw", 0.0)), float(e.get("thick", 0.8)), rows)
	for k: int in rows.size():
		w.rows[int(rows[k]["i"])] = rows[k]
		w.prims[int(rows[k]["i"])] = w.all[k]
	walls[id] = w
	_lift(w)

func _drop(id: int) -> void:
	var w: Wall = walls.get(id)
	if w == null:
		return
	walls.erase(id)
	if w.grid == ctx.grid:
		w.grid.free_prims(w.all)

func _lift(w: Wall) -> void:
	for i: int in w.prims:
		IceWallRules.lift(w.grid, w.prims[i], w.rows[i], IceWallRules.risen(i, w.age, w.rise))

func tick(dt: float) -> void:
	for id: int in walls:
		var w: Wall = walls[id]
		if w.age < w.rise + 0.1:
			w.age += dt
			_lift(w)
