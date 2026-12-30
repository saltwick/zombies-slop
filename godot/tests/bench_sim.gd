extends Node
## Run headless. The optional profiler lives only in this scene. All times include callees.
## Keep the builds and cast rotation in sync with test_fx_game and test_magic_speed.

const SPELLS := preload("res://tests/test_magic_speed.gd").SPELLS
const WARM := 100

class TickMeter:
	static var costs: Dictionary[String, int] = {}
	static var calls: Dictionary[String, int] = {}

	static func charge(key: String, start: int) -> void:
		costs[key] = costs.get(key, 0) + Time.get_ticks_usec() - start
		calls[key] = calls.get(key, 0) + 1

class Ticker extends SimModule:
	var target: SimModule
	var label: String

	func tick(dt: float) -> void:
		var start: int = Time.get_ticks_usec()
		target.tick(dt)
		TickMeter.charge(label, start)

class Grid extends MapGrid:
	func ray(from: Vector3, dir: Vector3, max_dist: float) -> float:
		var start: int = Time.get_ticks_usec()
		var result: float = super(from, dir, max_dist)
		TickMeter.charge("grid.ray", start)
		return result

class Actions extends SimActions:
	func explode(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
		var start: int = Time.get_ticks_usec()
		super(sim, p, ctx, e)
		TickMeter.charge("actions.explode", start)

	func chain(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
		var start: int = Time.get_ticks_usec()
		super(sim, p, ctx, e)
		TickMeter.charge("actions.chain", start)

class Combat extends "res://sim/combat.gd":
	func blast(p: SimPlayer, pos: Vector3, r: float, amount: float, opts: Dictionary = {}) -> Array[Zom]:
		var start: int = Time.get_ticks_usec()
		var result: Array[Zom] = super(p, pos, r, amount, opts)
		TickMeter.charge("combat.blast", start)
		return result

	func chain(p: SimPlayer, from: Vector3, n: int, reach: float, amount: float, opts: Dictionary = {}) -> int:
		var start: int = Time.get_ticks_usec()
		var result: int = super(p, from, n, reach, amount, opts)
		TickMeter.charge("combat.chain", start)
		return result

class Profile extends Sim:
	var in_hit: bool = false

	func load_world(ready_grid: MapGrid = null) -> void:
		super(ready_grid)
		grid = Grid.new()
		layout.apply(grid)
		nav = Nav.new()
		nav.setup(grid)

	func add_module(m: SimModule, key: String) -> void:
		super(Combat.new() if key == "combat" else m, key)

	func wrap() -> void:
		for i: int in tickers.size():
			var meter := Ticker.new()
			meter.target = tickers[i]
			meter.label = "tick." + str(_by_name.find_key(meter.target))
			tickers[i] = meter

	func near(pos: Vector3, r: float) -> Array[Zom]:
		var start: int = Time.get_ticks_usec()
		var result: Array[Zom] = super(pos, r)
		TickMeter.charge("sim.near", start)
		return result

	func hit(h: Hit) -> bool:
		if in_hit:
			return super(h)
		in_hit = true
		var start: int = Time.get_ticks_usec()
		var result: bool = super(h)
		TickMeter.charge("sim.hit", start)
		in_hit = false
		return result

	func _flush() -> void:
		var start: int = Time.get_ticks_usec()
		super()
		TickMeter.charge("sim.flush", start)

	func rehash() -> void:
		var start: int = Time.get_ticks_usec()
		super()
		TickMeter.charge("sim.rehash", start)

func _ready() -> void:
	if Args.has("profile"):
		SimActions._me = Actions.new()
	var modes: Array[String] = ["late", "all", "magic", "roaming"]
	var wanted: String = Args.text("case")
	if wanted != "" and not modes.has(wanted):
		push_error("Unknown case: " + wanted)
		get_tree().quit(1)
		return
	for mode: String in modes:
		if wanted == "" or wanted == mode:
			_run(mode, Args.has("profile"), maxi(1, Args.num("ticks", 400)))
	get_tree().quit()

func _setup(sim: Sim, mode: String) -> void:
	var magic: bool = mode == "magic"
	sim.setup({"map": "big" if magic else "classic", "seed": 4 if magic else 11, "dev": true})
	for i: int in 4:
		if magic:
			sim.join({"t": "join", "name": "P%d" % i, "color": i})
		else:
			sim.add_bot()
	sim.module("bots").set("alone", true)
	sim.module("bots").set("aim", 1.0)
	sim.start()
	if not magic:
		sim.step(0.05)
	sim.G["round"] = 20 if magic else 25 if mode == "all" else 50
	sim.G["inter"] = 9999.0
	if mode == "roaming":
		for id: String in sim.grid.doors:
			sim.grid.set_open(id)
			sim.G["doors"][id] = true
		sim.nav.refresh()
	var glow: Glowups = sim.module("glowups")
	for p: SimPlayer in sim.active():
		p.god = true
		if magic:
			p.spells.assign(SPELLS[p.id - 1])
			continue
		p.weapons.clear()
		sim.give_weapon(p, "ak", 5)
		p.cur = 0
		p.weapon()["pap"] = true
		p.weapon()["mods"] = ["ricochet", "fifth_bang", "headbanger", "crowd_pleaser", "puddle"]
	for p: SimPlayer in sim.active():
		if mode == "late" or mode == "roaming":
			for id: String in ["jug", "dtap", "speed", "magnet", "luck"]:
				sim.module("perks").call("give", p, id)
			for i: int in 10:
				var rarity: String = sim.weighted(Progress.odds(i, 1.0))
				glow.take(p, glow.deal(p, rarity)[0])
		elif mode == "all":
			for id: String in Data.t("perks"):
				if Data.row("perks", id).has("effects"):
					p.perks.append(id)
			for id: String in Data.t("glowups"):
				if Data.row("glowups", id).has("effects"):
					glow.take(p, id)
	for p: SimPlayer in sim.active():
		for q: String in p.mem.get("quests", {}):
			(sim.module("quests") as Quests)._finish(q, p)
		sim.refresh_stats(p)

func _cast(sim: Sim, t: int) -> void:
	var magic: Abilities = sim.module("abilities")
	for i: int in 4:
		var p: SimPlayer = sim.active()[i]
		var spell: String = SPELLS[i][(t / 6) % 3]
		var z: Zom = sim.zombies.values()[(t * 7 + i * 31) % sim.zombies.size()]
		var o: Vector3 = SpellKit.eye(p)
		p.yaw = atan2(o.x - z.pos.x, o.z - z.pos.z)
		if t % 3 == i % 3 and magic.refuses(p, spell) == "":
			sim.message(p, {"t": "cast", "spell": spell, "a": "press", "o": o, "d": (z.chest() - o).normalized(), "at": z.pos, "id": z.id})
		elif magic.run_of(p, "firewall") != null:
			sim.message(p, {"t": "cast", "spell": "firewall", "a": "hold", "o": o, "d": (z.chest() - o).normalized(), "at": z.pos})
		p.buckets.erase("cast")

# Linux updates thread runtime on context switch. Yield outside the wall timer to
# sample both boundaries. Includes a small amount of accounting overhead.
func _cpu_usec() -> int:
	OS.delay_usec(1)
	var stat := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	return int(stat.get_line().get_slice(" ", 0)) / 1000

func _run(mode: String, profile: bool, count: int) -> void:
	var cpu: bool = Args.has("cpu") and FileAccess.file_exists("/proc/thread-self/schedstat")
	var sim: Sim = Profile.new() if profile else Sim.new()
	_setup(sim, mode)
	sim.take_outbox() # discard random reconnect tokens from welcome messages
	if profile:
		(sim as Profile).wrap()
	var home: Vector3 = sim.active()[0].pos
	var samples: Dictionary = {"total": PackedInt64Array()}
	var digest: int = 0
	var n: int = 150 if mode == "magic" else 200
	for t: int in WARM + count:
		var attempts: int = 0
		while sim.zombies.size() < n:
			attempts += 1
			if attempts > n * 100:
				push_error("No spawn available in " + mode)
				get_tree().quit(1)
				return
			if mode == "magic":
				var at: Vector3 = home + Vector3(sim.rng.randf_range(-14, 14), 0, sim.rng.randf_range(-14, 14))
				if sim.grid.node_at(at) >= 0:
					sim.add_zombie(["walker", "runner", "walker", "brute"][sim.zombies.size() % 4], at, 0.0)
			elif mode == "roaming":
				var node: int = sim.rng.randi() % sim.grid.node_count()
				var at: Vector3 = sim.grid.node_center(node)
				if sim.nav.reachable(node) and not sim.grid.in_arena(at) and at.distance_to(home) > 8.0:
					sim.add_zombie(["runner", "runner", "walker", "spitter", "brute"][sim.zombies.size() % 5], at, 0.0)
			else:
				sim.spawn_one("runner")
		TickMeter.costs.clear()
		if t == WARM:
			TickMeter.calls.clear()
		var before: int = _cpu_usec() if cpu else 0
		var start: int = Time.get_ticks_usec()
		if mode == "magic":
			_cast(sim, t)
			if profile:
				TickMeter.charge("cast", start)
		sim.step(0.05)
		TickMeter.costs["total"] = Time.get_ticks_usec() - start
		if cpu:
			TickMeter.costs["cpu"] = _cpu_usec() - before
		digest = hash([digest, sim.take_outbox(), sim.rng.state])
		if t < WARM:
			continue
		if profile:
			var parts: Vector3i = (sim.module("zombies") as ZombiesModule).part_usec
			TickMeter.costs["ai.fields"] = parts.x
			TickMeter.costs["ai.think"] = parts.y
			TickMeter.costs["ai.crowd"] = parts.z
		for key: String in TickMeter.costs:
			if not samples.has(key):
				samples[key] = PackedInt64Array()
			if samples[key].is_empty():
				samples[key].resize(count)
				samples[key].fill(0)
			samples[key][t - WARM] = TickMeter.costs[key]
	print("%s n=%d ticks=%d profile=%s digest=%d" % [mode, n, count, profile, digest])
	print("ms/tick                   mean      p95      p99      max    tick    calls")
	for key: String in samples:
		var values: PackedInt64Array = samples[key]
		var worst: int = 0
		var sum: int = 0
		for i: int in count:
			if values[i] > values[worst]:
				worst = i
			sum += values[i]
		values.sort()
		print("%-21s %8.3f %8.3f %8.3f %8.3f %7d %8d" % [key, sum / 1000.0 / count, values[ceili(count * 0.95) - 1] / 1000.0, values[ceili(count * 0.99) - 1] / 1000.0, values[-1] / 1000.0, worst, TickMeter.calls.get(key, count)])
	sim.dispose()
