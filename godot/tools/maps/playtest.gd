extends Node
## Bots play a map without a screen and leave traces: godot --headless --path . res://tools/maps/playtest.tscn -- <map> --seed=3 [--rounds=12] [--bots=4] [--mortal] [--poor] [--open] [--from=20] [--group=option]
## --mortal: bots can die. --poor: no gifts, prints what they earn. --open: every door open at once. --from: starts with that round.
## Writes .shots/playtest/<map>_<seed>.json (counts per nav node) for tools/maps/heat.py, prints a summary.
## Bots roam and shoot, they do not think: this finds holes in the map, not whether it is fun.

const DT := 0.05
var stand: Dictionary = {}               # node -> ticks a zombie stood there
var walk: Dictionary = {}                # node -> ticks a bot was there
var jams: Dictionary = {}                # node -> zombies that gave up and came back out of another hole
var downs: Dictionary = {}               # node -> bots that went down
var opened: Dictionary = {}              # door -> round
var rooms: Dictionary = {}               # room -> kills
var hang: Dictionary = {}                # node -> zombies that stood in the air there for more than 1.5 seconds (falling 8 m takes 0.9)
var air: Dictionary = {}                 # zombie id -> since when
var fresh: Dictionary = {}               # zombie id -> when it was in a window

func _ready() -> void:
	var id: String = "resort"
	var seed_: int = 1
	var most: int = 12
	var bots: int = 4
	var mortal: bool = false
	var how: Dictionary = {"poor": false, "open": false, "from": 1}
	var picks: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--seed": seed_ = int(v)
			"--rounds": most = int(v)
			"--bots": bots = int(v)
			"--mortal": mortal = true
			"--poor", "--open": how[a.trim_prefix("--")] = true
			"--from": how["from"] = int(v)
			_:
				if a.begins_with("--"):
					picks[a.trim_prefix("--").get_slice("=", 0)] = v
				else:
					id = a
	_play(id, seed_, most, bots, mortal, picks, how)
	get_tree().quit()

func _play(id: String, seed_: int, most: int, bots: int, mortal: bool, picks: Dictionary, how: Dictionary) -> void:
	var opts: Dictionary = {"map": id, "seed": seed_, "dev": true}
	if not picks.is_empty():
		opts["layout"] = picks
	var sim := Sim.new().setup(opts)
	for i: int in bots:
		sim.add_bot()
	sim.module("bots").set("alone", true)
	sim.start()
	for p: SimPlayer in sim.players.values():
		p.god = not mortal
	var g: MapGrid = sim.grid
	var first: SimPlayer = sim.players.values()[0]
	if how["open"]:
		sim.message(first, {"t": "dev", "cmd": "doors"})
		sim.message(first, {"t": "dev", "cmd": "power"})
	if int(how["from"]) > 1:
		sim.module("rounds").call("start_round", int(how["from"]))
	var purse: Dictionary = {}               # player id -> points of the last tick
	var earned: float = 0.0
	var income: Array = []
	var down: Dictionary = {}
	var t0: int = Time.get_ticks_msec()
	var oldest: float = 0.0
	var old_at: String = ""
	var alive: int = 0
	var ticks: int = 0
	var round_: int = 0
	var begun: Array = []
	var worst: int = 0
	var far: int = 0
	while int(sim.G["round"]) <= most and sim.G["phase"] == "play" and Time.get_ticks_msec() - t0 < 100000:
		if int(sim.G["round"]) != round_:
			round_ = int(sim.G["round"])
			begun.append(roundi(sim.now))
			income.append(roundi(earned / bots))
			var gun: String = ["pistol", "smg", "ak", "m60"][mini(round_ / 3, 3)]
			for p: SimPlayer in (sim.players.values() if not how["poor"] else []):    # what a team would have by now
				sim.give_weapon(p, gun, clampi(round_ / 4, 0, 4))
				p.points += 1200
				if round_ >= 8:
					p.weapon()["pap"] = true
		var before: Dictionary = {}
		for z: Zom in sim.zombies.values():
			before[z.id] = [z.node, z.pos, z.state, sim.now - z.stuck_t]
		var t: int = Time.get_ticks_usec()
		sim.step(DT)
		worst = maxi(worst, Time.get_ticks_usec() - t)
		ticks += 1
		for o: Array in sim.take_outbox():
			var m: Dictionary = o[2]
			if m.get("t") == "e" and m.get("k") == "zdie" and m.get("pos") is Vector3:
				var r: String = g.room_at(m["pos"])
				rooms[r] = rooms.get(r, 0) + 1
		alive = maxi(alive, sim.zombies.size())
		for z: Zom in sim.zombies.values():
			if z.state == E.ZS.CLIMB and not z.hop.is_empty():
				fresh[z.id] = sim.now        # just climbed in through a window: not a place where it got stuck
			elif fresh.has(z.id) and sim.now - fresh[z.id] > 1.0:
				fresh.erase(z.id)
			if z.node < 0:
				continue
			if z.state == E.ZS.CHASE and z.pos.y > g.floor_at(z.pos, 0.5) + 0.4:
				if sim.now - float(air.get_or_add(z.id, sim.now)) > 1.5:
					hang[z.node] = hang.get(z.node, 0) + 1
					air[z.id] = INF              # once each
			else:
				air.erase(z.id)
			stand[z.node] = stand.get(z.node, 0) + 1
			if before.has(z.id) and before[z.id][2] == E.ZS.CHASE and before[z.id][1].distance_to(z.pos) > 4.0 and not fresh.has(z.id):
				if before[z.id][3] > 4.0:
					jams[before[z.id][0]] = jams.get(before[z.id][0], 0) + 1
				else:
					far += 1                     # everybody left, it walks a shorter way: not a jam
			if sim.now - z.born > oldest:
				oldest = sim.now - z.born
				old_at = "%s round %d in %s at %s" % [z.ty, round_, g.node_room(z.node), z.pos.round()]
		for p: SimPlayer in sim.players.values():
			if p.node < 0:
				continue
			walk[p.node] = walk.get(p.node, 0) + 1
			if p.down and not down.get(p.id, false):
				downs[p.node] = downs.get(p.node, 0) + 1
			down[p.id] = p.down
			earned += maxi(0, p.points - int(purse.get(p.id, p.points)))
			purse[p.id] = p.points
		for d: String in g.doors:
			if g.is_open(d) and not opened.has(d):
				opened[d] = round_
	var lost: int = 0
	for n: int in jams:
		lost += jams[n]
	print("%s seed %d: round %d after %d s of game time (%d s real), most alive %d, tick %.1f ms worst %.0f, oldest zombie %.0f s (%s), %d jams, %d sent after a team that left, %d downs" % [
		id, seed_, sim.G["round"], int(sim.now), (Time.get_ticks_msec() - t0) / 1000, alive, (Time.get_ticks_msec() - t0) / float(ticks), worst / 1000.0, oldest, old_at, lost, far, downs.values().reduce(func(a: int, b: int) -> int: return a + b, 0)])
	print("  layout %s" % sim.layout.picks if "layout" in sim else "")
	if how["poor"]:
		print("  points earned per player at the start of each round (without the starting money) %s" % [income])
	print("  rounds began %s\n  doors %s\n  kills %s" % [begun, opened, rooms])
	print("  jams at %s" % [_places(g, jams)])
	print("  hanging in the air at %s" % [_places(g, hang)])
	print("  downs at %s" % [_places(g, downs)])
	DirAccess.make_dir_recursive_absolute("res://.shots/playtest")
	var out: Array = []
	for n: int in g.node_count():
		if not g.rooms[g.node_room(n)].get("apart", false):
			var c: Vector3 = g.node_center(n)
			out.append([g.span_cell[n] % g.width, g.span_cell[n] / g.width, snappedf(c.y, 0.1), g.node_room(n), stand.get(n, 0), walk.get(n, 0), jams.get(n, 0), downs.get(n, 0)])
	FileAccess.open("res://.shots/playtest/%s_%d.json" % [id, seed_], FileAccess.WRITE).store_string(JSON.stringify({"size": [g.width, g.depth], "nodes": out}))
	sim.dispose()

func _places(g: MapGrid, d: Dictionary) -> Array:
	var keys: Array = d.keys()
	keys.sort_custom(func(a: int, b: int) -> bool: return d[a] > d[b])
	return keys.slice(0, 14).map(func(n: int) -> String: return "%s(%d,%d) %d" % [g.node_room(n), g.span_cell[n] % g.width, g.span_cell[n] / g.width, d[n]])
