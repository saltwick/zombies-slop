extends SimModule
## Violet Behavior: a cone of purple fire. The client only says where it points, this decides what burns.
## Port of ../server/flame.js. Numbers: data/weapons.json violet and data/flame.json.

const WEAPON := "violet"

var fires: Dictionary = {} # zombie id -> {z, pid, w, gen, next, told}
var lit: Array[int] = []

func reset(_phase: String) -> void:
	fires.clear()
	lit.clear()

func _cfg(key: String) -> Dictionary:
	return Data.t("flame")[key]

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "flame":
		return false
	if sim.G["phase"] != "play" or p.dead or p.down:
		return true
	var id: Variant = m.get("w", WEAPON)
	if not id is String or id not in [WEAPON, "freezer"]:
		return true
	var cold: bool = id == "freezer"
	var w: Dictionary = p.weapon() if cold else p.owned(WEAPON, sim.now)
	if cold and (w.get("id") != "freezer" or p.kout):
		return true
	var d: Variant = m.get("d")
	if w.is_empty() or not d is Vector3 or not (d as Vector3).is_finite():
		return true
	var length: float = (d as Vector3).length()
	var c: Dictionary = _cfg("stream")
	if length < 0.5 or length > 2.0 or not sim.bucket(p, "flame", float(c["rate"]), float(c["burst"])):
		return true
	if cold:
		sim.module("cold_ray").aim(p, w, (d as Vector3) / length)
		return true
	Hooks.shot(sim, p, w)
	_burn_cone(p, w, (d as Vector3) / length)
	return true

func _burn_cone(p: SimPlayer, w: Dictionary, u: Vector3) -> void:
	var c: Dictionary = _cfg("stream")
	var def: Dictionary = Guns.def(WEAPON)
	var reach: float = float(def["range"])
	var cone: float = float(def["cone"])
	var dmg: float = float(def["dmg"])
	var eye: Vector3 = p.pos + Vector3(0.0, float(c["eye"]), 0.0)
	var mem: Dictionary = _mem(p)
	if sim.now >= float(mem["shown"]):
		mem["shown"] = sim.now + float(c["event_every"])
		sim.ev("flame", {"pid": p.id, "pap": w.get("pap", false), "d": u}, p)
	for z: Zom in sim.near(eye, reach + 1.0):
		if z.gone or (z.state == E.ZS.SPAWN and z.win.is_empty()):
			continue
		var h: float = Vector2(z.pos.x - eye.x, z.pos.z - eye.z).length()
		if h - z.radius > reach:
			continue
		var cy: float = clampf(eye.y + u.y * h, z.pos.y + 0.1, z.pos.y + z.height)
		var v := Vector3(z.pos.x - eye.x, cy - eye.y, z.pos.z - eye.z)
		var along: float = v.dot(u)
		var dist: float = maxf(0.01, v.length())
		if along < -float(c["behind"]) or dist - z.radius > reach:
			continue
		if sqrt(maxf(0.0, dist * dist - along * along)) > float(c["width"]) + maxf(0.0, along) * cone + z.radius:
			continue
		if dist > 1.0 and sim.grid.ray(eye, v / dist, dist) < dist - z.radius - 0.1:
			continue # walls stop fire
		var hit: Hit = _hit(z, p, w, dmg)
		hit.no_points = not sim.bucket(p, "flamepts", float(c["points_rate"]), float(c["points_burst"]))
		if sim.hit(hit):
			_spread(z, p.id, w, 0)
		elif not z.gone:
			ignite(z, p.id, w, 0)
	_touch_ground(p, eye, u, reach)

func _hit(z: Zom, p: SimPlayer, w: Dictionary, amount: float) -> Hit:
	var h: Hit = Hit.make(z, p, amount, Guns.tags(w), "flame")
	h.weapon = w
	var v := Vector3(z.pos.x - p.pos.x, 0.0, z.pos.z - p.pos.z) if p != null else Vector3.ZERO
	h.dir = v.normalized()
	return h

func _mem(p: SimPlayer) -> Dictionary:
	return p.mem.get_or_add("flame", {"shown": 0.0, "spot": Vector3.INF, "since": 0.0, "last": -9.0, "lay": 0.0, "touch": 0.0})

## Where the stream meets the floor: ice there melts at once, and a stream resting on one spot leaves a small fire.
func _touch_ground(p: SimPlayer, eye: Vector3, u: Vector3, reach: float) -> void:
	var surfaces: SimModule = sim.module("surfaces")
	if surfaces == null:
		return
	var hit: Dictionary = sim.grid.ray_hit(eye, u, reach)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.5:
		return
	var at: Vector3 = hit["pos"]
	var c: Dictionary = _cfg("ground")
	var mem: Dictionary = _mem(p)
	if at.distance_to(mem["spot"]) > float(c["drift"]) or sim.now - float(mem["last"]) > float(c["gap"]):
		mem["spot"] = at
		mem["since"] = sim.now
	mem["last"] = sim.now
	if sim.now >= float(mem["touch"]):
		mem["touch"] = sim.now + float(c["touch_every"])
		surfaces.call("touch", at, float(c["r"]), "fire", p)
	if sim.now - float(mem["since"]) >= float(c["rest"]) and sim.now >= float(mem["lay"]):
		mem["lay"] = sim.now + float(c["lay_every"])
		surfaces.call("add", "fire", mem["spot"], {"r": float(c["r"]), "ttl": float(c["ttl"]), "by": p})

func ignite(z: Zom, pid: int, w: Dictionary, gen: int) -> void:
	var c: Dictionary = _cfg("burn")
	var burn: float = float(Guns.def(WEAPON)["burn"])
	var f: Dictionary = fires.get(z.id, {})
	z.flame_end = sim.now + burn
	# the status is what other things see (reactions, visuals); the damage is ticked here
	if sim.status != null:
		sim.status.call("add", z, "burning", burn, 0.0, sim.players.get(pid))
	if not f.is_empty():
		f["pid"] = pid
		f["w"] = w
		f["gen"] = mini(int(f["gen"]), gen)
		if sim.now < float(f["told"]):
			return
		f["told"] = sim.now + float(c["told"])
	else:
		fires[z.id] = {"z": z, "pid": pid, "w": w, "gen": gen, "next": sim.now + float(c["tick"]), "told": sim.now + float(c["told"])}
	lit.append(z.id)

## It jumps from the dead to the nearly dead.
func _spread(z: Zom, pid: int, w: Dictionary, gen: int) -> void:
	if z.big:
		return
	var c: Dictionary = _cfg("spread")
	var r: float = float(c["r"])
	var n: int = 0
	for q: Zom in sim.near(z.pos, r + 1.0):
		if n >= int(c["n"]):
			return
		if q == z or q.gone or q.big or fires.has(q.id) or q.state == E.ZS.SPAWN:
			continue
		if Vector2(q.pos.x - z.pos.x, q.pos.z - z.pos.z).length() >= r or absf(q.pos.y - z.pos.y) >= float(c["dy"]):
			continue
		n += 1
		ignite(q, pid, w, gen + 1)

func tick(_dt: float) -> void:
	var c: Dictionary = _cfg("burn")
	for id: int in fires.keys():
		var f: Dictionary = fires[id]
		var z: Zom = f["z"]
		if z.gone:
			fires.erase(id)
			if int(f["gen"]) < int(_cfg("spread")["gens"]) and z.hp <= 0.0:
				_spread(z, f["pid"], f["w"], f["gen"])
			continue
		if sim.now >= z.flame_end:
			z.status_bits &= ~Snapshot.VIOLET
			fires.erase(id)
			continue
		if sim.now < float(f["next"]):
			continue
		f["next"] = sim.now + float(c["tick"])
		var p: SimPlayer = sim.players.get(f["pid"])
		var w: Dictionary = f["w"]
		var base: float = float(Guns.def(WEAPON)["dmg"])
		var hit: Hit
		if z.big:
			hit = _hit(z, p, w, base * float(c["heavy"]))
		else:
			# a share of its life when that is more than the gun does; the share must not be multiplied by the machine
			var share: float = z.max_hp * float(c["brute_share"] if z.ty == "brute" else c["share"])
			var gun: float = base * (float(c["pap_mult"]) if w.get("pap", false) else 1.0)
			hit = _hit(z, p, w, base if gun >= share else share)
			if gun < share:
				hit.no_tier = true # the gun stays on the hit: its mods and its signature hear about the kill
		hit.tags.append("dot") # burning fires `kill`, never `hit`
		sim.hit(hit)
	if not lit.is_empty():
		sim.ev("ignite", {"i": lit.duplicate()})
		lit.clear()
