extends TestCase
## The shop against the shipped maps: every thing this code sells has a prompt and can be used from where a person stands.

const MODULES: Array[String] = ["players", "silly", "shop", "box", "drops", "crates", "offers"]
const MINE: Array[String] = ["wallbuy", "perk", "altar", "tutor", "bench", "machine", "pap", "power", "box", "goose", "chair", "toilet", "case", "banana"]

func test_every_item_and_door_of_the_maps() -> void:
	for map_id: String in ["classic", "big", "resort"]:
		var sim := Sim.new()
		sim.map_id = map_id
		sim.layout_picks = {"rules": []} # no double boxes: this test expects one
		sim.rng.seed = 7
		sim.load_world()
		ok(not sim.grid.items.is_empty(), map_id + " has interactables")
		for key: String in MODULES:
			sim.add_module((load("res://sim/%s.gd" % key) as GDScript).new(), key)
		sim.reset("play")
		var p: SimPlayer = sim.module("players").call("_new_player")
		p.online = true
		sim.touch_standing()
		var shop: SimModule = sim.module("shop")
		var reach: float = float(Data.row("economy", "use")["reach"])
		for id: String in sim.grid.items:
			var item: Dictionary = sim.grid.items[id]
			var kind: String = item["kind"]
			if not MINE.has(kind):
				continue
			var stand: Vector3 = item["stand"]
			var at: Vector3 = item["pos"]
			ok(Vector2(stand.x - at.x, stand.z - at.z).length() <= reach and absf(stand.y - at.y) <= 3.2, "%s %s reachable from its stand spot" % [map_id, id])
			p.points = 100000
			p.pos = stand
			sim.G["power"] = kind != "power"
			var full: Dictionary = item.duplicate()
			full["id"] = id
			var q: Dictionary = Rules.prompt(full, sim.G, shop.call("row_of", p), Data.tables)
			var hidden_box: bool = kind == "box" and str(sim.G["box"]["at"]) != id
			ok(q.is_empty() == hidden_box, "%s %s prompt: %s" % [map_id, id, q])
			if not q.is_empty():
				ok(Data.strings.has(q["key"]), "text for " + str(q["key"]))
		ok(sim.grid.items.has(str(sim.G["box"]["at"])), map_id + " box stands on a box spot")
		sim.G["power"] = false
		for id: String in sim.grid.doors:
			if sim.G["doors"].get(id, false):
				continue
			var door: Dictionary = sim.grid.doors[id]
			var at: Vector3 = door["pos"]
			var through: Vector3 = door["dir"]
			var size: Vector3 = door["size"]
			p.points = 100000
			p.pos = at + through * (absf(through.dot(size)) * 0.5 + 1.0)
			sim.now += 1.0
			shop.call("use", p, id)
			ok(sim.G["doors"].get(id, false), "%s door %s opens from one step away" % [map_id, id])
		sim.dispose()

## Every registered module together: nobody else may swallow a `use` or charge for it a second time.
func test_buying_in_the_whole_sim() -> void:
	var sim: Sim = Sim.new().setup({"map": "classic", "seed": 11})
	var p: SimPlayer = sim.join({"name": "Buyer"})
	sim.message(p, {"t": "start"})
	eq(sim.G["phase"], "play", "game started")
	eq(p.points, int(Data.row("economy", "points")["start"]), "start points")
	var bought: Array[String] = []
	for id: String in ["wb_shotgun", "power", "goose", "toilet", "chair", str(sim.G["box"]["at"])]:
		var item: Dictionary = sim.grid.items.get(id, {})
		if item.is_empty():
			continue
		p.points = 10000
		p.pos = item["stand"]
		for i: int in 12:
			sim.step(0.05)
		p.pos = item["stand"]
		var full: Dictionary = item.duplicate()
		full["id"] = id
		var q: Dictionary = Rules.prompt(full, sim.G, sim.module("shop").call("row_of", p), Data.tables)
		if q.is_empty() and item["kind"] == "power" and sim.G["power"]:
			continue # a house rule started this game with the power on
		ok(not q.is_empty(), "prompt for " + id)
		sim.message(p, {"t": "use", "id": id})
		if item["kind"] != "toilet": # it may pay out
			eq(p.points, 10000 - int(q.get("cost", 0)), "%s charged exactly once" % id)
		bought.append(id)
		if item["kind"] == "chair":
			eq(sim.G["chair"], p.id, "sitting")
			for i: int in 6:
				sim.step(0.05)
			sim.message(p, {"t": "use", "id": id})
			eq(sim.G["chair"], null, "stood up again")
	ok(bought.size() >= 4, "found the items: %s" % [bought])
	eq(p.weapons[p.cur]["id"], "shotgun", "bought the wall gun")
	ok(sim.G["power"], "power on")
	eq(sim.G["box"]["state"], "roll", "box rolling")
	var door: Dictionary = sim.grid.doors.values()[0]
	p.points = 10000
	p.pos = door["pos"] + (door["dir"] as Vector3) * (absf((door["dir"] as Vector3).dot(door["size"])) * 0.5 + 1.0)
	for i: int in 12:
		sim.step(0.05)
	sim.message(p, {"t": "use", "id": door["id"]})
	ok(sim.G["doors"].get(door["id"], false), "door open")
	eq(p.points, 10000 - int(door["cost"]), "door charged once")
	for i: int in 100:
		sim.step(0.05)
	eq(sim.errors, 0, "no sim errors")
	sim.dispose()
