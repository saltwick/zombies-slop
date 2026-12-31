extends RefCounted
## One balance game: a sim, its bots, a meter. play() runs it to the end and returns everything that was counted.
## opts: map, difficulty, seed, players, skill, plans [one per player], rounds (stop after), from (start at this round, with a purse), purse, picks

const BalSim := preload("res://tests/balance/bal_sim.gd")
const Ways := preload("res://tests/balance/bal_ways.gd")
const Bot := preload("res://tests/balance/bal_bot.gd")
const Counter := preload("res://tests/balance/bal_meter.gd")

const UPSTAIRS := {"classic": {"room": "asylum", "cx": 41, "cz": 14, "fx": -1, "fz": 0}, "big": {"room": "fish", "cx": 38, "cz": 10, "fx": 0, "fz": 1},
	"resort": {"room": "laundry", "cx": 7, "cz": 19, "fx": 0, "fz": 1}} # bots do not take the trip down to the Boiler Room: they alone get a Gun Wash upstairs
const DT := 0.05
const TOO_LONG := 420.0          # seconds of one round: something is wrong, stop

var sim: BalSim
var bots: Array = []
var meter: Counter
var team: Dictionary = {}
var opts: Dictionary

func _init(o: Dictionary) -> void:
	opts = o
	sim = BalSim.new()
	sim.layout_picks = {"rules": []}
	if UPSTAIRS.has(o["map"]):
		sim.also = {"id": "pap_x", "kind": "machine"}.merged(UPSTAIRS[o["map"]])
	sim.layout_picks.merge(o.get("picks", {}), true)
	sim.setup({"map": o["map"], "difficulty": o["difficulty"], "seed": int(o["seed"])})
	meter = Counter.new()
	sim.add_module(meter, "bal_meter")
	for i: int in int(o["players"]):
		var p: SimPlayer = sim.module("players").call("_new_player")
		p.online = true
		p.name = "P%d" % p.id
	sim.touch_standing()
	sim.start()
	team = {"bots": bots, "ways": Ways.new(sim), "meter": meter}
	var i: int = 0
	for p: SimPlayer in sim.active():
		var b: Bot = Bot.new(sim, p, o["skill"], int(o["seed"]), team)
		var plan: String = o["plans"][i % (o["plans"] as Array).size()]
		b.purse.plan = "school" if Data.t("schools").has(plan) else plan
		b.purse.school = plan
		b.purse.stabs = plan == "toys"
		if plan == "pistol":
			b.purse.main = "pistol"
		bots.append(b)
		sim.bots[p.id] = b
		i += 1
	meter.bots = bots
	for b: Bot in bots:
		for w: Dictionary in b.p.weapons:
			b._fill(w)
		p_ready(b.p)
	if o.has("from"):
		sim.G["round"] = int(o["from"]) - 1
		for b: Bot in bots:
			b.p.points = int(o.get("purse", 0))

func p_ready(p: SimPlayer) -> void:
	p.load_t = 0.0

func play() -> Dictionary:
	var most: int = int(opts.get("rounds", 60))
	var t0: int = Time.get_ticks_msec()
	var why: String = "over"
	while sim.G["phase"] == "play":
		team["ways"].sync()
		for b: Bot in bots:
			b.tick(DT)
		sim.step(DT)
		if int(sim.G["round"]) > most:
			why = "limit"
			break
		if not meter.row.is_empty() and not meter.row.has("break_at") and sim.now - float(meter.row["t0"]) > TOO_LONG:
			why = "stuck"
			for z: Zom in sim.zombies.values():
				meter.failed["left: %s at %s room %s state %d outside %s held %s node %d" % [z.ty, z.pos.snapped(Vector3.ONE * 0.1), sim.grid.room_at(z.pos), z.state, z.outside(), z.held, z.node]] = 1
			for b: Bot in bots:
				meter.failed["bot %d at %s goal %s place %s path %d held %s threats %d" % [b.p.id, b.p.pos.snapped(Vector3.ONE * 0.1), b.legs.goal_key, b.purse.place.get("kind", ""), b.legs.path.size(), b.held_fire, b.threats.size()]] = 1
			break
	meter.finish()
	var people: Array = []
	for b: Bot in bots:
		people.append({"plan": opts["plans"][bots.find(b) % (opts["plans"] as Array).size()], "main": b.purse.gun(b.purse.main), "perks": b.p.perks, "schools": b.p.schools, "glow": b.p.glow, "points": b.p.points, "kills": b.p.kills,
			"downs": b.p.downs, "spent": b.purse.spent, "log": b.purse.log, "casts": b.magic.casts, "no": b.magic.refusals, "nades": b.stats.get("nades", 0), "reactions": int(b.p.mem.get("reactions", 0))})
	var out: Dictionary = {"opts": opts, "why": why, "round": int(sim.G["round"]), "secs": snappedf(sim.now, 1.0), "ms": Time.get_ticks_msec() - t0, "ticks": sim.ticks, "rounds": meter.rounds, "people": people,
		"firsts": meter.firsts, "downs": meter.downs, "hurt_by": meter.hurt_by, "stuck": meter.stuck, "failed": meter.failed, "source": meter.by_source}
	return out

## The shooting range: a finished build against a crowd that never gets smaller, for some seconds. Nobody dies, bullets in the bag never end.
## opts.lab = {round, secs, crowd}, opts.build = {guns: [{id, tier, pap, el, mods}], perks, schools: {id: {spells, ups}}, glow, still}
func lab() -> Dictionary:
	var l: Dictionary = opts["lab"]
	var t0: int = Time.get_ticks_msec()
	for id: String in sim.grid.doors:
		sim.grid.set_open(id)
		sim.G["doors"][id] = true
	sim.nav.refresh()
	sim.G["power"] = true
	sim.hold_rounds = true
	sim.G["inter"] = 0.0
	sim.G["round"] = int(l["round"])
	team["ways"].sync()
	for b: Bot in bots:
		_dress(b, opts["build"])
		b.plain = true
		b.p.pos = team["ways"].mid[team["ways"].camp] + Vector3(0.3 * b.p.id, 0.0, 0.0)
		sim.module("players").call("set_node", b.p)
	var mix: Dictionary = sim.diff.mix(int(l["round"]), bots.size())
	mix["brute"] = 0.06
	mix.erase("hound")
	var warm: float = 12.0
	var end: float = sim.now + warm + float(l["secs"])
	var start: float = sim.now + warm
	var hurts: int = 0
	var from: Dictionary = {}
	while sim.now < end:
		if from.is_empty() and sim.now >= start:
			meter.on_round_start(int(l["round"]))
			meter.by_source.clear()
			from = {"kills": bots[0].p.kills, "ran": bots[0].legs.ran, "reactions": int(bots[0].p.mem.get("reactions", 0))}
		if sim.zombies.size() < int(l["crowd"]):
			sim.spawn_one(sim.weighted(mix))
		for b: Bot in bots:
			var p: SimPlayer = b.p
			if p.down:
				hurts += 1
				sim.get_up(p, p)
			p.hp = p.max_hp
			for w: Dictionary in p.weapons:
				b.bag(w)["reserve"] = b.reserve_of(w)
				if w.id == "freezer" and p.mem.has(w.id):
					p.mem[w.id].reserve = b.reserve_of(w)
			b.tick(DT)
		sim.step(DT)
	var out: Dictionary = {"opts": opts, "ms": Time.get_ticks_msec() - t0, "kills": bots[0].p.kills - int(from["kills"]), "ran": bots[0].legs.ran - float(from["ran"]), "hp": bots[0].p.max_hp, "downs": hurts,
		"reactions": int(bots[0].p.mem.get("reactions", 0)) - int(from["reactions"]), "casts": bots[0].magic.casts, "no": bots[0].magic.refusals}
	meter.finish()
	out["row"] = meter.rounds[-1]
	out["source"] = meter.by_source
	return out

func _dress(b: Bot, build: Dictionary) -> void:
	var p: SimPlayer = b.p
	p.points = 0
	for g: Dictionary in build.get("guns", []):
		sim.give_weapon(p, g["id"], int(g.get("tier", -1)))
		var w: Dictionary = b.purse.gun(g["id"])
		w["pap"] = bool(g.get("pap", false))
		w["el"] = str(g.get("el", ""))
		for m: String in g.get("mods", []):
			(w["mods"] as Array).append(m)
		b.purse.main = g["id"]
	for k: String in build.get("perks", []):
		p.perks.append(k)
	for s: String in build.get("schools", {}):
		var row: Dictionary = build["schools"][s]
		p.schools[s] = {"ups": (row.get("ups", []) as Array).duplicate()}
		for id: String in row["spells"]:
			Loadout.put(sim, p, id)
	sim.refresh_stats(p)
	b._hold_main()
	for id: String in build.get("glow", []):
		sim.module("glowups").call("take", p, id)
	for id: String in p.mem.get("quests", {}):
		p.mem["quests"][id]["done"] = true
	sim.refresh_stats(p)
	b.purse._best()
	for w: Dictionary in p.weapons:
		b._fill(w)

func done() -> void:
	bots.clear()
	team.clear()
	sim.bots.clear()
	meter.bots = []
	sim.dispose()
