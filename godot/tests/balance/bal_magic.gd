extends RefCounted
## A bot's spells and Blips. Keeps mana and cooldowns the way the client does and casts by simple rules of thumb:
## damage spells at crowds, ground spells between me and them, the emergency ones when it gets tight.
## Not played: Ice Slide (the ride), painting tricks with a second spell, holes with a chosen exit.

var bot: RefCounted
var sim: Sim
var p: SimPlayer
var mana: float = 100.0
var ready: Dictionary = {}       # spell -> time
var busy_t: float = 0.0          # hands are busy until
var think_t: float = 0.0
var blip_t: float = 0.0
var hold: Dictionary = {}        # spell that is held: {spell, end}
var dash_end: float = 0.0        # a spell runs with me
var dash_dir: Vector3
var dash_v: float = 0.0
var crowd_n: int = 0
var casts: Dictionary = {}
var refusals: Dictionary = {}

func _init(b: RefCounted) -> void:
	bot = b
	sim = b.sim
	p = b.p

func tick(dt: float) -> void:
	mana = minf(AbilityRules.mana_max(p.stats), mana + AbilityRules.mana_regen(p.stats) * dt)
	if not hold.is_empty() and sim.now >= float(hold["end"]):
		_say(hold["spell"], "release", _dir(), Vector3.INF, 0)
		hold = {}

func refused(m: Dictionary) -> void:
	mana = float(m["mana"])
	var k: String = "%s:%s" % [m["spell"], m["why"]]
	refusals[k] = int(refusals.get(k, 0)) + 1
	if m["why"] == "cooldown":
		ready[m["spell"]] = sim.now + 0.5

func sooner(what: String, m: Dictionary) -> void:
	for id: String in ready:
		if AbilityRules.cut_applies(what, id) and float(ready[id]) > sim.now:
			var left: float = float(ready[id]) - sim.now
			ready[id] = sim.now + maxf(0.0, left - float(m.get("n", 0.0)) - float(m.get("secs", 0.0)) - AbilityRules.cooldown(p.stats, id) * float(m.get("frac", 0.0)))

func steers() -> bool:
	if sim.now >= dash_end:
		return false
	var step: Vector3 = dash_dir * dash_v * sim.dt
	var next: Vector3 = sim.grid.slide(p.pos, step, 0.3, 1.8, 0.8)
	next.y = sim.grid.floor_at(next, 0.8)
	if next.y < p.pos.y - 1.5:
		dash_end = 0.0
		return false
	p.pos = next
	sim.module("players").call("set_node", p)
	bot.legs.flags |= int(E.F["SPRINT"])
	if not hold.is_empty():
		_say(hold["spell"], "hold", dash_dir, Vector3.INF, 0)
	return true

func on_patch(what: String) -> float:
	if what == "speed":
		if not hold.is_empty() and hold["spell"] == "mini_nuke":
			return float(Data.row("spells", "mini_nuke")["charge_move"])
		if not hold.is_empty() and hold["spell"] == "return_to_sender":
			return float(Data.row("spells", "return_to_sender")["move"])
	return 1.0

func bad_ground() -> Array:
	return []

func has(id: String) -> bool:
	return AbilityRules.knows(p.spells, id)

func can(id: String) -> bool:
	if not has(id) or sim.now < float(ready.get(id, 0.0)):
		return false
	return mana >= AbilityRules.mana_cost(p.stats, id, p.airborne(), sim.fx_on("zoomies"))

func _dir() -> Vector3:
	return AbilityRules.look(p.yaw, p.pitch)

func _say(id: String, a: String, d: Vector3, at: Vector3, target: int) -> void:
	var m: Dictionary = {"t": "cast", "spell": id, "a": a, "o": bot.eye(), "d": d, "mana": mana}
	if at.is_finite():
		m["at"] = at
	if target > 0:
		m["id"] = target
	bot.say(m)

## The densest spot: its middle. crowd_n = how many are within r. INF = nobody in reach.
func crowd(r: float, near: float, far: float, sight: bool = true) -> Vector3:
	crowd_n = 0
	var best := Vector3.INF
	var n: int = 0
	for t: RefCounted in bot.threats:
		if n >= 12:
			break
		if t.z.gone or t.d > far or t.d < near or (sight and not t.seen) or t.z.outside():
			continue
		n += 1
		var c: int = 0
		var mid := Vector3.ZERO
		for u: RefCounted in bot.threats:
			if not u.z.gone and absf(u.pos.y - t.pos.y) < 2.0 and Vector2(u.pos.x - t.pos.x, u.pos.z - t.pos.z).length() < r:
				c += 1
				mid += u.pos
		if c > crowd_n:
			crowd_n = c
			best = mid / c if c > 0 else t.pos
	if best.is_finite():
		best.y = sim.grid.floor_at(best + Vector3.UP * 0.5)
	return best

func _within(r: float) -> int:
	var n: int = 0
	for t: RefCounted in bot.threats:
		n += int(t.d < r and not t.z.gone and not t.z.outside())
	return n

func _cast(id: String, at: Vector3 = Vector3.INF, target: Zom = null, secs: float = 0.35) -> void:
	var to: Vector3 = target.chest() if target != null else at + Vector3.UP * 0.6 if at.is_finite() else bot.eye() + _dir()
	var d: Vector3 = (to - bot.eye()).normalized()
	bot._aim_at(to)
	_say(id, "press", d, at, target.id if target != null else 0)
	if Data.row("spells", id).get("channel", false):
		_say(id, "release", d, Vector3.INF, 0) # tap, keep mana for an escape
	var cost: float = AbilityRules.mana_cost(p.stats, id, p.airborne(), sim.fx_on("zoomies"))
	mana = maxf(0.0, mana - cost)
	ready[id] = sim.now + AbilityRules.cooldown(p.stats, id)
	busy_t = sim.now + secs
	bot.shot_t = maxf(bot.shot_t, busy_t)
	casts[id] = int(casts.get(id, 0)) + 1

func num(id: String, key: String) -> float:
	return float(AbilityRules.numbers(p.stats, id).get(key, 0.0))

func think() -> void:
	if sim.now < think_t or bot.plain and bot.purse.no_spells:
		return
	think_t = sim.now + 0.2 * bot.rng.randf_range(0.7, 1.3)
	var close: int = _within(3.2)
	var panic: bool = minf(bot.ttc, bot.fast) < 0.45 and close >= 2 or p.hp < p.max_hp * 0.4 and close >= 1
	if panic and bot.chance(float(bot.skill["panic"]) * 0.6):
		if _emergency(close):
			return
	if p.spells.count("") == p.spells.size() or not bot.chance(float(bot.skill["cast"])) or bot.held_fire:
		return
	var keep: float = 0.0 if bot.skill_id == "new" else AbilityRules.mana_cost(p.stats, "blip") # good players keep one Blip
	if _round_is_small():
		return
	_attack(keep)

func _round_is_small() -> bool:
	return bot.threats.size() < 3 and (bot.threats.is_empty() or not bot.threats[0].z.heavy)

func _emergency(close: int) -> bool:
	if can("thunderclap") and close >= 3:
		_cast("thunderclap")
		return true
	if can("bubble") and _within(4.0) >= 3:
		_cast("bubble")
		return true
	if can("ward") and close >= 2:
		_cast("ward")
		hold = {"spell": "ward", "end": sim.now + 2.5}
		return true
	if can("return_to_sender") and close >= 2:
		_cast("return_to_sender")
		hold = {"spell": "return_to_sender", "end": sim.now + 2.4}
		return true
	if can("guardian_angel") and p.hp < p.max_hp * 0.6:
		_cast("guardian_angel", Vector3.INF, null)
		return true
	if can("boxing_glove") and bot.foe != null:
		_cast("boxing_glove", Vector3.INF, bot.foe)
		return true
	return blip()

## Away from them, as far as it goes.
func blip() -> bool:
	if sim.now < blip_t or not _blip_ready():
		return false
	blip_t = sim.now + 0.6
	var reach: float = num("blip", "range")
	var eye: Vector3 = AbilityRules.blip_eye(p.pos, p.pos.y + 1.6)
	var best := Vector3.INF
	var look := Vector3.ZERO
	var score: float = 2.0
	var turn: float = bot.rng.randf() * TAU
	for i: int in (12 if bot.skill_id == "good" else 7):
		var a: float = turn + i * TAU / (12.0 if bot.skill_id == "good" else 7.0)
		var d := Vector3(cos(a), -0.08, sin(a)).normalized()
		var q: Dictionary = AbilityRules.blip_target(sim.grid, eye, d, reach)
		if not q["ok"]:
			continue
		var at: Vector3 = q["pos"]
		var gap: float = 14.0
		for t: RefCounted in bot.threats:
			if t.v > 0.0:
				gap = minf(gap, t.pos.distance_to(at))
		var n: int = sim.grid.node_at(at)
		var s: float = gap + minf(float(bot.team["ways"].wide.get(sim.nav.standing(n), 25.0)) if n >= 0 else 0.0, 90.0) * 0.05
		if s > score + 1.0:
			score = s
			best = at
			look = d
	if not best.is_finite():
		return false
	_go_blip(best, look, eye)
	return true

func _blip_ready() -> bool:
	return sim.now >= float(ready.get("blip", 0.0)) and mana >= AbilityRules.mana_cost(p.stats, "blip", p.airborne(), sim.fx_on("zoomies"))

func _go_blip(at: Vector3, look: Vector3, eye: Vector3) -> void:
	bot.say({"t": "blip", "from": p.pos, "to": at, "o": eye, "d": look})
	mana = maxf(0.0, mana - AbilityRules.mana_cost(p.stats, "blip", p.airborne(), sim.fx_on("zoomies")))
	ready["blip"] = sim.now + AbilityRules.cooldown(p.stats, "blip")
	casts["blip"] = int(casts.get("blip", 0)) + 1
	bot.legs.stop()
	bot.look_t = 0.0

func _attack(keep: float) -> void:
	for id: String in ["mini_nuke", "halo", "firewall", "pocket_hole", "snowball", "ice_lance", "shove_it", "lightning_sprint", "boxing_glove", "thunder", "toon_trouble", "chain_lightning", "fireball", "smite", "anvil", "frost_shot", "ice_wall", "guardian_angel", "bubble"]:
		if can(id) and mana - AbilityRules.mana_cost(p.stats, id) >= keep * 0.99 and _try(id):
			return

func _try(id: String) -> bool:
	match id:
		"mini_nuke":
			if _within(num(id, "r") * 0.8) >= 6 and bot.ttc > 0.3:
				_cast(id)
				hold = {"spell": id, "end": sim.now + num(id, "charge") + 0.05}
				busy_t = 0.0
				return true
		"halo":
			if _within(6.0) >= 5:
				var at: Vector3 = crowd(num(id, "r"), 0.0, 12.0)
				if crowd_n >= 4:
					_cast(id, at)
					return true
		"firewall":
			var at: Vector3 = crowd(3.0, 3.0, 10.0)
			if crowd_n >= 4:
				_cast(id, at)
				hold = {"spell": id, "end": sim.now + 1.0}
				busy_t = sim.now + 0.9
				return true
		"pocket_hole":
			var at: Vector3 = crowd(num(id, "r") + 0.6, 2.5, 15.0)
			if crowd_n >= 4:
				_cast(id, at)
				return true
		"snowball":
			if _in_line(14.0, 1.4) >= 4:
				_cast(id, Vector3.INF, bot.foe)
				return true
		"ice_lance":
			if _in_line(24.0, 0.9) >= 3:
				_cast(id, Vector3.INF, bot.foe)
				return true
		"boxing_glove":
			if _in_line(12.0, 1.5) >= 3:
				_cast(id, Vector3.INF, bot.foe)
				return true
		"shove_it":
			if _in_line(10.0, 1.6) >= 4 and bot.foe != null:
				_cast(id, Vector3.INF, bot.foe)
				_dash(num(id, "speed"), num(id, "range") / num(id, "speed"), (bot.foe.pos - p.pos))
				return true
		"lightning_sprint":
			if _within(7.0) >= 5 and bot.foe != null:
				_cast(id, Vector3.INF, null)
				_dash(8.0 * num(id, "speed_mul"), 1.6, bot.foe.pos - p.pos)
				return true
		"chain_lightning":
			if bot.foe != null and _within(20.0) >= 3:
				_cast(id, Vector3.INF, bot.foe)
				return true
		"fireball", "frost_shot":
			var at: Vector3 = crowd(num(id, "r") if id == "fireball" else 3.0, 3.6 if id == "fireball" else 2.0, 24.0 if id == "fireball" else 10.0)
			if crowd_n >= (3 if id == "fireball" else 2):
				var z: Zom = _nearest_to(at)
				if z != null:
					_cast(id, Vector3.INF, z)
					if num(id, "charge") > 0.0: # it grows as long as it is held
						hold = {"spell": id, "end": sim.now + num(id, "charge") + 0.05}
						busy_t = hold["end"]
					return true
		"smite", "anvil":
			var at: Vector3 = crowd(num(id, "r"), 1.5, 24.0)
			if crowd_n >= 3:
				var z: Zom = _nearest_to(at)
				var lead: Vector3 = (p.pos - at).normalized() * z.speed * z.slow * num(id, "delay") * float(bot.skill["smart"]) if z != null else Vector3.ZERO
				lead.y = 0.0
				_cast(id, at + lead)
				return true
		"thunder":
			if bot.foe != null and _within(6.0) >= 4:
				_cast(id, bot.foe.pos)
				return true
		"toon_trouble":
			var at: Vector3 = crowd(num(id, "r"), 1.5, 24.0)
			if crowd_n >= 3:
				_cast(id, at)
				return true
		"ice_wall":
			var at: Vector3 = crowd(3.5, 5.0, 14.0)
			if crowd_n >= 5:
				_cast(id, p.pos.lerp(at, 0.5))
				return true
		"guardian_angel":
			for q: SimPlayer in sim.active():
				if q != p and q.down and not q.dead and q.pos.distance_to(p.pos) < 26.0 and sim.grid.ray(bot.eye(), (q.pos + Vector3.UP * 0.7 - bot.eye()).normalized(), q.pos.distance_to(p.pos)) > q.pos.distance_to(p.pos) - 1.5:
					var d: Vector3 = (q.pos + Vector3.UP * 0.7 - bot.eye()).normalized()
					p.yaw = atan2(-d.x, -d.z)
					_cast(id, Vector3.INF, null)
					return true
		"bubble":
			if _within(4.5) >= 6 and bot.near5 >= 5:
				_cast(id)
				return true
	return false

func _dash(v: float, secs: float, dir: Vector3) -> void:
	dir.y = 0.0
	dash_dir = dir.normalized()
	dash_v = v
	dash_end = sim.now + secs
	busy_t = 0.0
	bot.legs.stop()

func _nearest_to(at: Vector3) -> Zom:
	var best: Zom = null
	var d: float = INF
	for t: RefCounted in bot.threats:
		if t.seen and not t.z.gone and t.pos.distance_squared_to(at) < d:
			d = t.pos.distance_squared_to(at)
			best = t.z
	return best

func _in_line(reach: float, half: float) -> int:
	if bot.foe == null:
		return 0
	var d: Vector3 = bot.foe.pos - p.pos
	d.y = 0.0
	d = d.normalized()
	var n: int = 0
	for t: RefCounted in bot.threats:
		var v: Vector3 = t.pos - p.pos
		var along: float = v.x * d.x + v.z * d.z
		if along > 0.0 and along < reach and absf(v.x * d.z - v.z * d.x) < half + 0.4 and not t.z.gone:
			n += 1
	return n
