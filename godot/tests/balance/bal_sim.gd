extends Sim
## The real Sim without the post office: no snapshots, no copies of events. Everything the rules do stays the same.
## What a client would hear about itself goes straight to its bot (tests/balance/bal_bot.gd).

const HEARD: Array[String] = ["ammo", "tp"]   # events for everybody that a bot must know about

var bots: Dictionary = {}       # player id -> bot
var meter: SimModule

static var try_out: Dictionary = {}    # {preset: {...}} tried on top of data/difficulty.json, which core/difficulty.gd reads by itself

var also: Dictionary = {}       # one more item on the map, only for the bots

## As in Sim, with that item on the map.
func load_world(_ready_grid: MapGrid = null) -> void:
	if also.is_empty():
		return super()
	var map: Dictionary = Data.map(map_id)
	map["items"].append(also)
	layout = Layout.roll(map, game_seed if game_seed != 0 else rng.randi() % 1000000000, layout_picks)
	grid = MapGrid.new()
	layout.apply(grid)
	nav = Nav.new()
	nav.setup(grid)

func load_difficulty() -> void:
	super()
	for id: String in ["normal", difficulty]:
		diff.data = Difficulty._merge(diff.data, try_out.get(id, {}))
		if difficulty == "normal":
			break

func ev(k: String, data: Dictionary = {}, _except: SimPlayer = null) -> void:
	for mod: SimModule in on_event:
		mod.on_event(k, data)
	if k in HEARD and bots.has(data.get("pid")):
		bots[data["pid"]].heard(k, data)
	elif k == "llama" or k == "dmg":
		for b: RefCounted in bots.values():
			b.heard(k, data)

func send_to(p: SimPlayer, m: Dictionary) -> void:
	if p != null and bots.has(p.id) and m.get("t") == "e":
		bots[p.id].heard(m["k"], m)

func send_state() -> void:
	_dirty = 0
	_last_g = now

func _flush() -> void:
	for b: Array in _pts.values():
		ev("pts", {"pid": b[0], "n": b[2], "why": b[1]})
	_pts.clear()
	_zhits.clear()
	outbox.clear()
