extends SimModule
## The rhythm of a game: intermission, a queue of zombies, spawning at the pace of the difficulty curves, round end, game over.
## Where a zombie appears is sim/spawner.gd. While sim.hold_rounds is set (boss fight) this module does nothing.

var queue: Array[String] = []   # types still to come this round
var spawn_t: float = 0.0
var cfg: Dictionary

func setup() -> void:
	cfg = Data.row("combat", "rounds")

func reset(_phase: String) -> void:
	queue.clear()
	spawn_t = 0.0

func on_start() -> void:
	sim.G["inter"] = float(cfg["first_wait"])

## Makes the current break at least this long (glow-up picks).
func stretch(seconds: float) -> void:
	if sim.G["inter"] > 0.0:
		sim.G["inter"] = maxf(sim.G["inter"], seconds)
		sim.touch_state()

func tick(dt: float) -> void:
	if sim.calm or sim.hold_rounds or sim.module("players").call("all_loading"):
		return
	var G: Dictionary = sim.G
	if G["inter"] > 0.0:
		G["inter"] = float(G["inter"]) - dt
		if G["inter"] <= 0.0:
			start_round(int(G["round"]) + 1)
		return
	var n: int = maxi(1, sim.active().size())
	if not queue.is_empty() and sim.now >= spawn_t and not sim.fx_on("time") and sim.zombies.size() < sim.diff.alive_cap(int(G["round"]), n):
		_spawn(int(G["round"]), n)
	if queue.is_empty() and sim.zombies.is_empty() and _pending() == 0:
		_round_over()

func _spawn(r: int, n: int) -> void:
	var gap: float = sim.diff.spawn_interval(r, n) * (float(cfg["hound_pace"]) if sim.G["special"] == "hound" else 1.0)
	# late rounds spawn faster than the clock ticks: several per tick then
	var most: int = maxi(1, ceili(sim.dt / gap))
	for i: int in most:
		if queue.is_empty() or sim.now < spawn_t:
			break
		if sim.spawn_one(queue[0]) == null:
			spawn_t = sim.now + gap # nowhere to put it right now (everybody is down in the machine room)
			return
		queue.pop_front()
		spawn_t = maxf(spawn_t, sim.now - sim.dt) + gap

func _pending() -> int:
	var n: int = 0
	for m: SimModule in sim.pending:
		n += m.pending()
	return n

func start_round(r: int) -> void:
	var G: Dictionary = sim.G
	Trail.mark("sim: round %d" % r)
	G["round"] = r
	G["inter"] = 0.0
	G["special"] = null
	if sim.diff.special(r) != "":
		G["special"] = sim.diff.special(r)
	spawn_t = sim.now + 1.0
	build_queue(r, maxi(1, sim.active().size()))
	for m: SimModule in sim.modules:
		m.on_round_start(r)
	count_left()
	sim.touch_state()
	sim.ev("round", {"n": r, "special": G["special"]})

func build_queue(r: int, n: int) -> void:
	queue.clear()
	if sim.diff.special(r) == "hound":
		for i: int in roundi(sim.diff.hounds(r, n) * float(sim.grid.flags.get("hounds_mul", 1.0))):
			queue.append("hound")
	else:
		var mix: Dictionary = sim.diff.mix(r, n)
		for i: int in sim.diff.count(r, n):
			queue.append(sim.weighted(mix))
		for i: int in mini(sim.diff.brutes(r, n), queue.size() / 2): # not among the first, they are the crescendo
			queue[int(queue.size() * sim.rng.randf_range(0.3, 0.9))] = "brute"
	var idiots: int = sim.diff.dummies(r)
	var early: int = ceili(queue.size() * float(cfg["dummy_part"]))
	for i: int in 40:
		if idiots <= 0:
			break
		var at: int = sim.rng.randi() % early
		if queue[at] != "brute" and queue[at] != "dummy":
			queue[at] = "dummy"
			idiots -= 1

func _round_over() -> void:
	var G: Dictionary = sim.G
	var r: int = int(G["round"])
	sim.ev("roundend", {"n": r})
	G["inter"] = float(cfg["intermission"])
	G["special"] = null
	G["left"] = 0
	sim.touch_state()
	for m: SimModule in sim.modules:
		m.on_round_end(r)

## Zombies taken out of the round without dying (left behind down below) come again.
func give_back(ty: String) -> void:
	queue.append(ty)
	count_left()

## One more, and it comes next.
func cut_in(ty: String) -> void:
	queue.push_front(ty)
	count_left()

func count_left() -> void:
	if not sim.hold_rounds:
		sim.G["left"] = queue.size() + sim.zombies.size() + _pending()

func on_kill(_z: Zom, _p: SimPlayer, _h: Hit) -> void:
	count_left()

func over() -> void:
	if sim.G["phase"] != "play":
		return
	sim.G["phase"] = "over"
	var stats: Array = []
	for p: SimPlayer in sim.active():
		var row: Dictionary = {"id": p.id, "name": p.name, "color": p.color, "points": p.points, "kills": p.kills, "heads": p.heads, "downs": p.downs, "revives": p.revives, "reactions": int(p.mem.get("reactions", 0)), "ping": p.ping}
		for m: SimModule in sim.modules:
			m.player_row(p, row)
		stats.append(row)
	# Keep the finishers even when someone leaves or joins at the results screen.
	sim.G["result"] = {"round": int(sim.G["round"]), "stats": stats, "won": int(sim.G["quest"].get("step", 0)) == 6}
	if sim.G.get("tested", false):
		sim.G.result["tested"] = true
	sim.send_state()
	sim.ev("over", sim.G["result"])

func dev(_p: SimPlayer, m: Dictionary) -> bool:
	match str(m.get("cmd", "")):
		"over" when _p.id == sim.module("players").get("host_id"): over()
		"round":
			if sim.hold_rounds:
				return true
			for z: Zom in sim.zombies.values():
				sim.remove_zombie(z)
			start_round(clampi(int(m.get("n", 1)), 1, 200))
		"break": # {n}: the round is over, this many seconds until the next one
			for z: Zom in sim.zombies.values():
				sim.remove_zombie(z)
			queue.clear()
			if float(sim.G["inter"]) <= 0.0:
				_round_over()
			sim.G["inter"] = clampf(float(m.get("n", 10.0)), 0.1, 600.0)
		"spawn" when m.get("pos") is Vector3: # right there, for picture scenarios
			sim.add_zombie(str(m.get("ty", "walker")), m["pos"], 0.2)
			count_left()
		"spawn":
			for i: int in mini(maxi(int(m.get("n", 1)), 1), 250 - sim.zombies.size()):
				if sim.spawn_one(str(m.get("ty", "walker"))) == null:
					break
			count_left()
		_:
			return false
	return true
