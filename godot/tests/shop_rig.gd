extends RefCounted
## A real Sim with the real players module and the shop modules on a hand made map. Used by tests/test_shop_*.gd.

const MODULES: Array[String] = ["players", "silly", "shop", "box", "drops", "crates", "offers"]

class Grid extends MapGrid:
	func floor_at(_pos: Vector3, _step: float = 0.6) -> float: return 0.0
	func node_at(_pos: Vector3) -> int: return 0
	func set_open(id: String, on: bool = true) -> void: open[id] = on

class NoNav extends Nav:
	var refreshed: int = 0
	func refresh() -> void: refreshed += 1

const ITEMS := {
	"box0": ["box", 0, 0], "box1": ["box", 40, 0], "box2": ["box", 80, 0],
	"wb_smg": ["wallbuy", 0, 20, {"weapon": "smg", "cost": 1200}], "wb_shotgun": ["wallbuy", 4, 20, {"weapon": "shotgun", "cost": 1000}],
	"power": ["power", 0, 30], "perk_jug": ["perk", 0, 40, {"perk": "jug"}], "perk_revive": ["perk", 4, 40, {"perk": "revive"}],
	"case0": ["case", 0, 50, {"crate": "stash"}],
	"chair": ["chair", 0, 60], "goose": ["goose", 0, 70], "toilet": ["toilet", 0, 80], "pap": ["pap", 0, 90], "banana0": ["banana", 0, 100],
}

var sim: Sim
var p: SimPlayer
var grid: Grid

func _init() -> void:
	sim = Sim.new()
	grid = Grid.new()
	for id: String in ITEMS:
		var row: Array = ITEMS[id]
		var item := {"id": id, "kind": row[0], "pos": Vector3(row[1], 0, row[2])}
		if row.size() > 3:
			item.merge(row[3])
		grid.items[id] = item
	grid.doors = {"d_court": {"id": "d_court", "cost": 750, "label": "Court", "pos": Vector3(100, 0, 0), "dir": Vector3.FORWARD, "size": Vector3(4, 2.8, 4)}}
	grid.windows = {"w1": {"id": "w1", "pos": Vector3(120, 0, 0)}, "w2": {"id": "w2", "pos": Vector3(130, 0, 0)}}
	grid.map = {"start_boxes": ["box0"]}
	grid.quest = {"ducks": [{"id": "duck0"}, {"id": "duck1"}, {"id": "duck2"}]}
	sim.grid = grid
	sim.nav = NoNav.new()
	sim.rng.seed = 12345
	for key: String in MODULES:
		sim.add_module((load("res://sim/%s.gd" % key) as GDScript).new(), key)
	sim.reset("play")
	sim.G["round"] = 1
	p = add_player()

func module(key: String) -> SimModule:
	return sim.module(key)

func add_player() -> SimPlayer:
	var q: SimPlayer = sim.module("players").call("_new_player")
	q.online = true
	q.name = "P%d" % q.id
	sim.touch_standing()
	return q

## Stand next to a thing.
func go(id: String, who: SimPlayer = null) -> void:
	var at: Vector3 = (grid.items.get(id, grid.doors.get(id, grid.windows.get(id, {}))) as Dictionary)["pos"]
	(who if who != null else p).pos = at + Vector3(1, 0, 0)

## Press F, after enough time for the cooldown.
func use(id: String, who: SimPlayer = null) -> void:
	var q: SimPlayer = who if who != null else p
	advance(0.6)
	sim.message(q, {"t": "use", "id": id})

func advance(seconds: float) -> void:
	var left: float = seconds
	while left > 0.0001:
		var d: float = minf(0.05, left)
		left -= d
		sim.now += d
		sim.call("_run_fx")
		for m: SimModule in sim.modules:
			if m != sim.module("players"):
				m.tick(d)

func events(kind: String) -> Array:
	var out: Array = []
	for row: Array in sim.outbox:
		if row[2].get("t") == "e" and row[2].get("k") == kind:
			out.append(row[2])
	return out

func clear() -> void:
	sim.outbox.clear()

func gun(id: String, extra: Dictionary = {}) -> Dictionary:
	var w: Dictionary = Guns.fresh(id)
	w.merge(extra, true)
	return w

func close() -> void:
	sim.dispose()
