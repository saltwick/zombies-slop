extends SimModule
## Counts what happens in a balance game, per round. Added to the sim after its own modules (balance_game.gd), changes nothing.

const DEEP: Array[String] = ["walker", "runner", "brute"]

var rounds: Array[Dictionary] = []
var row: Dictionary = {}
var held: float = 0.0            # seconds the last zombie was kept alive to go shopping
var stuck: Dictionary = {}       # where bots hang
var failed: Dictionary = {}      # what they could not buy
var bots: Array = []
var hits: Dictionary = {}        # zombie id -> [first hit, number of gun hits]
var downs: Dictionary = {}       # what put people down: zombie type or tag
var firsts: Dictionary = {}      # first time of something: {what: [round, second]}
var by_source: Dictionary = {}   # damage of the whole game per gun / spell / effect
var hurt_by: Dictionary = {}     # damage taken per kind of zombie
var frozen: Dictionary = {}    # distinct zombies frozen this round, including those shattered before tick
var ended: bool = false

func on_round_start(n: int) -> void:
	_close()
	frozen.clear()
	row = {"r": n, "t0": sim.now, "secs": 0.0, "n": int((sim.module("rounds").get("queue") as Array).size()), "downs": 0, "deaths": 0, "earned": 0, "spent": 0, "alive_max": 0, "alive_sum": 0.0, "ticks": 0,
		"kills": 0, "spell_kills": 0, "gun": 0.0, "spell": 0.0, "effect": 0.0, "melee": 0.0, "nade": 0.0, "wasted": 0.0, "ttk": {}, "dry": 0.0, "ran": 0.0, "held": held, "shots": 0, "special": sim.G["special"], "hurt": 0.0}
	for b: RefCounted in bots:
		b.round_start()
		row["dry"] -= float(b.stats["dry"])
		row["ran"] -= b.legs.ran
		row["shots"] -= int(b.stats["shots"])

func _close() -> void:
	if row.is_empty():
		return
	row["secs"] = snappedf(sim.now - float(row["t0"]) - (0.0 if ended else float(row.get("break", 0.0))), 0.1)
	row["held"] = snappedf(held - float(row["held"]), 0.1)
	row["alive_avg"] = snappedf(float(row["alive_sum"]) / maxi(1, int(row["ticks"])), 0.1)
	var purse: Array = []
	for b: RefCounted in bots:
		row["dry"] += float(b.stats["dry"])
		row["ran"] += b.legs.ran
		row["shots"] += int(b.stats["shots"])
		purse.append(b.p.points)
	row["unspent"] = purse
	for k: String in ["dry", "ran", "gun", "spell", "effect", "melee", "nade", "wasted", "hurt"]:
		row[k] = snappedf(float(row[k]), 0.1)
	row["frozen"] = frozen.size()
	row.erase("t0")
	row.erase("alive_sum")
	row.erase("ticks")
	rounds.append(row)
	row = {}

func on_round_end(_n: int) -> void:
	if not row.is_empty():
		row["break_at"] = sim.now

func finish() -> void:
	ended = true
	_close()

func tick(_dt: float) -> void:
	if row.is_empty():
		return
	if row.has("break_at"):
		row["break"] = sim.now - float(row["break_at"])
		return
	row["alive_max"] = maxi(row["alive_max"], sim.zombies.size())
	row["alive_sum"] += sim.zombies.size()
	row["ticks"] += 1
	for z: Zom in sim.bodies():
		if z.status.has("frozen"):
			frozen[z.id] = true

func on_event(k: String, m: Dictionary) -> void:
	match k:
		"pts":
			if not row.is_empty():
				row["earned" if int(m["n"]) > 0 else "spent"] += absi(int(m["n"]))
		"dmg":
			if not row.is_empty():
				row["hurt"] += float(m["amt"])
				for z: Zom in sim.near(m["from"], 0.6):
					hurt_by[z.ty] = int(hurt_by.get(z.ty, 0)) + int(m["amt"])
					break
				row["blows"] = int(row.get("blows", 0)) + 1
		"door", "poweron":
			first(k)
		"buy":
			first(str(m["kind"]))
			if m["kind"] in ["wallbuy", "altar"]:
				first("%s:%s" % [m["kind"], m["what"]])
		"perk":
			first("perk")
		"tier", "mod", "wash":
			first(k)

func first(what: String) -> void:
	if not firsts.has(what):
		firsts[what] = [int(sim.G["round"]), snappedf(sim.now, 1.0)]

func on_down(p: SimPlayer) -> void:
	if not row.is_empty():
		row["downs"] += 1
	for b: RefCounted in bots:
		if b.p == p:
			var k: String = "near%d" % mini(b.near5, 9) + ("+run" if b.legs.fleeing else "") + ("+dry" if not b.has_ammo(p.weapon()) else "")
			downs[k] = int(downs.get(k, 0)) + 1
	var near: Dictionary = {}
	for z: Zom in sim.near(p.pos, 3.0):
		near[z.ty] = int(near.get(z.ty, 0)) + 1
	var who: String = "by "
	for ty: String in near:
		if who == "by " or near[ty] > near[who.trim_prefix("by ")]:
			who = "by " + ty
	downs[who] = int(downs.get(who, 0)) + 1

func on_player_death(_p: SimPlayer) -> void:
	if not row.is_empty():
		row["deaths"] += 1

func _add(h: Hit, dealt: float) -> void:
	if row.is_empty() or h.p == null:
		return
	var part: String = "effect" if h.linked else "spell" if h.has_tag("ability") else "melee" if h.how in ["melee", "blade"] else "nade" if h.has_tag("grenade") or h.weapon.is_empty() and h.how == "boom" else "gun"
	if h.linked and h.has_tag("ability"):
		part = "spell"
	row[part] += dealt
	row["wasted"] += h.over
	var src: String = part
	if h.cast is Dictionary:
		src = "spell:" + str(h.cast.get("spell", ""))
	elif part == "gun" and not h.weapon.is_empty():
		src = "gun:" + str(h.weapon["id"])
	elif part == "effect" or part == "spell":
		src = part + ":" + h.how
	by_source[src] = float(by_source.get(src, 0.0)) + dealt / Hooks.rh(sim)

func _mark(h: Hit) -> void:
	var a: Array = hits.get_or_add(h.z.id, [sim.now, 0])
	if not h.linked and h.has_tag("gun"):
		a[1] += 1

func on_hurt(h: Hit, dealt: float) -> void:
	_add(h, dealt)
	_mark(h)

func on_kill(z: Zom, p: SimPlayer, h: Hit) -> void:
	if h == null or p == null:
		hits.erase(z.id)
		return
	if not row.is_empty():
		if z.status.has("frozen"):
			frozen[z.id] = true
		row.kills += 1
		if h.has_tag("ability"):
			row.spell_kills += 1
	_add(h, h.dealt)
	_mark(h)
	var a: Array = hits[z.id]
	hits.erase(z.id)
	if not row.is_empty() and z.ty in DEEP:
		var t: Array = row["ttk"].get_or_add(z.ty, [0, 0.0, 0])
		t[0] += 1
		t[1] = snappedf(t[1] + sim.now - float(a[0]), 0.01)
		t[2] += a[1]
