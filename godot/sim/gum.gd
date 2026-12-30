extends SimModule
## The Elastic Pickle: who is rubber, what a punch may hit and how hard. Port of ../server/gum.js.
## The end time sits in p.mem, so it survives a reconnect.

const CODE := {"p": "pistol", "g": "gatling", "b": "bazooka", "r": "rocket"}

var round_gums: int = 0
var chance_override: float = -1.0

func _rules() -> Dictionary:
	return GumRules.cfg()["rules"]

func _mem(p: SimPlayer) -> Dictionary:
	return p.mem.get_or_add("gum", {"t": 0.0, "fists": 1, "v": float(_rules()["budget"]), "vt": sim.now, "big": 0.0})

func is_gum(p: SimPlayer) -> bool:
	return p.mem.has("gum") and float(p.mem["gum"]["t"]) > sim.now

func left(p: SimPlayer) -> float:
	return snappedf(float(p.mem["gum"]["t"]) - sim.now, 0.1) if is_gum(p) else 0.0

## Eat one. A second one while rubber starts the clock again.
func give(p: SimPlayer, secs: float = -1.0) -> void:
	var again: bool = is_gum(p)
	var m: Dictionary = _mem(p)
	m["t"] = sim.now + (secs if secs >= 0.0 else float(_rules()["dur"]))
	m["fists"] = 1
	m["v"] = float(_rules()["budget"])
	m["vt"] = sim.now
	m["big"] = 0.0
	sim.touch_state()
	sim.toast(p, "toys.gum_again" if again else "toys.gum_eat")

func end(p: SimPlayer) -> void:
	if not p.mem.has("gum") or float(p.mem["gum"]["t"]) <= 0.0:
		return
	p.mem["gum"]["t"] = 0.0
	sim.touch_state()

func reset(_phase: String) -> void:
	round_gums = 0
	for p: SimPlayer in sim.players.values():
		p.mem.erase("gum")

func on_round_start(_n: int) -> void:
	round_gums = 0

func on_player_death(p: SimPlayer) -> void:
	end(p)

func on_event(k: String, data: Dictionary) -> void:
	if k == "powerup" and str(data.get("kind", "")) == "gum":
		var p: SimPlayer = sim.players.get(data.get("by"))
		if p != null:
			give(p)

func tick(_dt: float) -> void:
	for p: SimPlayer in sim.players.values():
		if p.mem.has("gum"):
			var t: float = float(p.mem["gum"]["t"])
			if t > 0.0 and (t <= sim.now or p.dead):
				end(p)

## Rubber shrugs off part of every swing.
func on_player_damage(p: SimPlayer, amount: float, _from: Vector3, tags: PackedStringArray) -> float:
	return amount * float(_rules()["armor"]) if tags.has("melee") and is_gum(p) else amount

## Rolled per kill. At most a few fruits in the world: eaten ones and ones still lying around count.
func roll_drop(roll: float) -> bool:
	var r: Dictionary = _rules()
	var chance: float = chance_override if chance_override >= 0.0 else float(r["chance"])
	if int(sim.G["round"]) < int(r["min_round"]) or round_gums >= int(r["per_round"]) or roll >= chance:
		return false
	var n: int = 0
	for d: Dictionary in sim.G.get("drops", []):
		if d.get("kind", "") == "gum":
			n += 1
	for p: SimPlayer in sim.active():
		if is_gum(p):
			n += 1
	if n >= int(r["max_active"]):
		return false
	round_gums += 1
	return true

func on_kill(z: Zom, p: SimPlayer, h: Hit) -> void:
	if p == null or (h != null and h.quiet) or sim.hold_rounds or not roll_drop(sim.rng.randf()):
		return
	var at: Vector3 = z.pos
	if not z.win.is_empty(): # killed outside: the fruit lands inside the window
		var inside: Variant = z.win.get("into")
		if inside != null:
			at = WorldState.vec(inside)
	sim.drop_at("gum", at)

## One budget pays for every attack, so nobody punches with everything at once.
func _pay(p: SimPlayer, a: String) -> bool:
	var r: Dictionary = _rules()
	var m: Dictionary = _mem(p)
	var cd: float = float(GumRules.cfg()[a]["cd"])
	var cost: float = float(r["bazooka_cost"]) if a == "bazooka" else float(r["rocket_cost"]) if a == "rocket" else cd
	var big: bool = a == "bazooka" or a == "rocket"
	m["v"] = minf(float(r["budget"]), float(m["v"]) + (sim.now - float(m["vt"])) * float(r["refill"]))
	m["vt"] = sim.now
	if float(m["v"]) < cost or (big and sim.now < float(m["big"])):
		return false
	if big:
		m["big"] = sim.now + cd * 0.9
	m["v"] = float(m["v"]) - cost
	return true

## {t:'gum', a:'p'|'g'|'b'|'r', d: aim, l: metres drawn, ids: [zombies]} and {a:'o', on} for fists away or out.
func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "gum":
		return false
	if sim.G["phase"] != "play" or p.dead:
		return true
	if str(m.get("a", "")) == "o":
		var on: int = 1 if m.get("on", false) else 0
		if is_gum(p) and int(_mem(p)["fists"]) != on and sim.bucket(p, "fists", 5.0, 10.0):
			_mem(p)["fists"] = on
			sim.touch_state()
		return true
	var a: String = CODE.get(str(m.get("a", "")), "")
	var d: Variant = m.get("d")
	var ids: Variant = m.get("ids", [])
	if a == "" or p.down or not is_gum(p) or not d is Vector3 or not (d as Vector3).is_finite() or not ids is Array:
		return true
	var length: float = (d as Vector3).length()
	if length < 0.9 or length > 1.1 or not _pay(p, a):
		return true
	var u: Vector3 = (d as Vector3) / length
	var reach: float = float(GumRules.cfg()[a]["range"])
	var drawn: Variant = m.get("l")
	sim.ev("gum", {"pid": p.id, "a": str(m["a"]), "d": u, "l": clampf(float(drawn), 0.0, reach + 2.0) if (drawn is float or drawn is int) else reach}, p)
	if a != "rocket": # flying is up to the player's own body, like every jump
		_punch(p, a, u, ids)
	return true

func _punch(p: SimPlayer, a: String, u: Vector3, ids: Array) -> void:
	var c: Dictionary = GumRules.cfg()[a]
	var r: Dictionary = _rules()
	var most: int = int(c["max"])
	var eye: Vector3 = p.pos + Vector3(0.0, float(r["eye"]), 0.0)
	var n: int = 0
	var seen: Dictionary = {}
	for i: int in mini(ids.size(), most * 2):
		if n >= most:
			break
		var id: Variant = ids[i]
		if not id is int or seen.has(id):
			continue
		var z: Zom = sim.zombies.get(id)
		if z == null:
			continue
		seen[id] = true
		var h: float = z.height * (float(r["tiny"]) if z.tiny else 1.0)
		if not GumRules.in_reach(a, eye, u, z.pos, z.radius, h, float(r["lag_slack"])) or not GumRules.sees(sim.grid, eye, z.pos, z.radius, h):
			continue
		n += 1
		var to := Vector3(z.pos.x - p.pos.x, 0.0, z.pos.z - p.pos.z).normalized()
		var f: Vector3 = Vector3(u.x, 0.0, u.z).normalized() if a == "pistol" else to
		var dmg: float = GumRules.damage(a, int(sim.G["round"]), z.ty, z.max_hp, sim.diff)
		var hit: Hit = Hit.make(z, p, dmg, ["melee", "knife", "gum"], "melee")
		hit.dir = f
		hit.extra = {"gum": float(c["fling"])}
		# a flurry is not a money printer
		if a == "gatling":
			hit.no_points = not sim.bucket(p, "gumpts", float(r["gatling_points_rate"]), float(r["gatling_points_burst"]))
		if sim.hit(hit):
			var heal: float = p.stats.value("knife_heal", 0.0)
			if heal > 0.0:
				sim.module("players").call("heal", p, heal)
			continue
		if z.gone or z.big or z.outside() or z.state == E.ZS.SPAWN:
			continue
		var brute: bool = z.ty == "brute"
		z.atk = {}
		var stun: float = float(c["stun"]) * (0.5 if brute else 1.0) if (not brute or a == "bazooka") else 0.0
		sim.shove(z, f, float(c["kick"]) * (0.4 if brute else 1.0), float(c["t"]), stun)

func player_row(p: SimPlayer, row: Dictionary) -> void:
	row["gum"] = left(p)
	row["fists"] = int(p.mem["gum"]["fists"]) if p.mem.has("gum") else 1

## {cmd:'gum', n:0 = over, v = seconds} and {cmd:'gumrate', v}
func dev(p: SimPlayer, m: Dictionary) -> bool:
	match str(m.get("cmd", "")):
		"gum":
			if int(m.get("n", 1)) == 0:
				end(p)
			else:
				give(p, clampf(float(m["v"]), 0.1, 600.0) if m.get("v") is float or m.get("v") is int else -1.0)
		"gumrate":
			chance_override = float(m["v"]) if m.get("v") is float or m.get("v") is int else -1.0
		_:
			return false
	return true
