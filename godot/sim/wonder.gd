extends SimModule
## The wonder guns: gust, freeze, shrink, black hole and bee clouds. Port of ../server/wonder.js.
## The impact arrives as {t:'boom', w, pos} like any projectile; combat code may also call fire() itself.

var fields: Array = []   # black holes and bee clouds that are still out
var _next_f: int = 0

func reset(_phase: String) -> void:
	fields.clear()

func on_round_start(_n: int) -> void:
	fields.clear()

func end_all() -> void:
	fields.clear()

func world_state(g: Dictionary) -> void:
	if fields.is_empty():
		return
	var live: Array = []
	for a: Dictionary in fields:
		if a["end"] > sim.now:
			live.append({"f": a["f"], "fx": a["fx"], "pid": a["p"].id, "pos": a["pos"], "r": a["r"], "target": a["target"], "dur": a["end"] - sim.now})
	g["fields"] = live

func _cfg(key: String) -> Dictionary:
	return Data.t("wonder")[key]

func is_wonder(id: String) -> bool:
	return Guns.def(id).has("fx")

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "boom" or not m.get("w") is String or not is_wonder(m["w"]):
		return false
	if sim.G["phase"] != "play" or p.dead:
		return true
	var id: String = m["w"]
	var def: Dictionary = Guns.def(id)
	var w: Dictionary = p.owned(id, sim.now)
	var at: Variant = m.get("pos")
	var c: Dictionary = _cfg("shot")
	if w.is_empty() or not at is Vector3 or not (at as Vector3).is_finite():
		return true
	var rate: float = float(def["rpm"]) / 60.0 * float(c["rate_mult"]) * _stat(p, w, "fire_rate", 1.0)
	if not sim.bucket(p, "boom_" + id, rate, float(c["burst"])):
		return true
	if Vector2((at as Vector3).x - p.pos.x, (at as Vector3).z - p.pos.z).length() > float(def["range"]) * float(c["reach_mult"]) + float(c["reach_add"]):
		return true
	Hooks.shot(sim, p, w)
	fire(p, at, w)
	_impact(p, at, w)
	return true

func _impact(p: SimPlayer, at: Vector3, w: Dictionary) -> void:
	var tags: PackedStringArray = Guns.tags(w)
	Hooks.fire(sim, "impact", p, {"pos": at, "weapon": w, "tags": tags, "amount": Damage.full(p, w, float(Guns.def(w["id"])["dmg"]), tags)})

## A stat from the player and from the gun itself, the same way combat.gd reads it.
func _stat(p: SimPlayer, w: Dictionary, key: String, base: float) -> float:
	var tags: PackedStringArray = Guns.tags(w)
	var v: float = p.stats.value(key, base, tags)
	var own: Stats = p.wstats.get(w["id"])
	return own.value(key, v, tags) if own != null else v

## One shot landed. w = the weapon instance.
func fire(p: SimPlayer, at: Vector3, w: Dictionary) -> void:
	var def: Dictionary = Guns.def(w["id"])
	var fx: String = str(def["fx"])
	var r: float = _stat(p, w, "blast_radius", float(def["radius"]))
	var ev: Dictionary = {"pid": p.id, "pos": at, "fx": fx, "r": r}
	if fx == "gust": # it blows out of the player, not out of the impact
		at = p.pos + Vector3(0.0, float(_cfg("gust")["eye"]), 0.0)
		ev["pos"] = at
		ev["dir"] = Vector3(-sin(p.yaw), 0.0, -cos(p.yaw))
		r = float(def["range"])
		ev["r"] = r
	if fx == "hole" or fx == "bees":
		var secs: float = float(_cfg(fx)["secs"])
		_next_f += 1
		ev["dur"] = secs
		ev["f"] = _next_f
		if fx == "bees":
			var mine: Array = fields.filter(func(q: Dictionary) -> bool: return q["fx"] == "bees" and q["p"] == p)
			if mine.size() >= int(_cfg("bees")["max"]):
				mine[0]["end"] = 0.0
		fields.append({"fx": fx, "f": _next_f, "p": p, "w": w, "pos": at, "r": r, "end": sim.now + secs, "next": sim.now, "sting": 0.0, "look": 0.0, "target": -1})
		sim.ev("wonder", ev)
		return
	sim.ev("wonder", ev)
	if fx == "freeze" and sim.module("surfaces") != null:
		sim.module("surfaces").call("touch", at, r, "ice", p)
	var dmg: float = float(def["dmg"])
	for z: Zom in sim.near(at, r * 1.5 + 1.0):
		if z.gone:
			continue
		var h: float = Vector2(z.pos.x - at.x, z.pos.z - at.z).length()
		var gap: float = maxf(0.0, maxf(z.pos.y - at.y, at.y - z.pos.y - z.height))
		if Vector2(h, gap).length() > r + z.radius:
			continue
		if fx == "gust":
			_gust(z, p, w, at, ev["dir"], h, dmg)
		elif z.status.has("frozen") or z.tiny:
			sim.hit(_hit(z, p, w, dmg, "boom"))
		elif fx == "freeze":
			_freeze(z, p)
		elif not z.big and z.ty != "brute" and sim.status != null:
			sim.status.call("add", z, "tiny", float(_cfg("shrink")["secs"]), 1.0, p)
			z.atk = {}
			z.knock_t = 0.0

func _hit(z: Zom, p: SimPlayer, w: Dictionary, amount: float, how: String) -> Hit:
	var h: Hit = Hit.make(z, p, amount, Guns.tags(w), how)
	h.weapon = w
	if how == "gust":
		h.tags.append("gust")
	return h

## Takes everything it has: no weapon multiplier or boss rule needed, it just dies.
func _end(z: Zom, p: SimPlayer, w: Dictionary, how: String, dir: Vector3) -> void:
	var h: Hit = _hit(z, p, w, z.hp, how)
	h.instakill = true
	h.dir = dir
	sim.hit(h)

func _freeze(z: Zom, p: SimPlayer) -> void:
	if sim.status == null:
		return
	var c: Dictionary = _cfg("freeze")
	if z.big:
		sim.status.call("add", z, "chilled", float(c["heavy_chill"]), 1.0, p)
		return
	sim.status.call("add", z, "frozen", float(c["secs"]), 1.0, p)
	z.atk = {}
	z.knock_t = 0.0

func _gust(z: Zom, p: SimPlayer, w: Dictionary, at: Vector3, face: Vector3, h: float, dmg: float) -> void:
	var c: Dictionary = _cfg("gust")
	var flat := Vector3(z.pos.x - at.x, 0.0, z.pos.z - at.z)
	if flat.dot(face) < h * float(c["cone"]) or absf(z.chest().y - at.y) > float(c["dy"]) or not _visible(at, z):
		return
	var dir: Vector3 = flat.normalized()
	if z.big or z.ty == "brute":
		var hit: Hit = _hit(z, p, w, dmg * (float(c["heavy"]) if z.big else 1.0), "gust")
		hit.dir = dir
		sim.hit(hit)
	else:
		_end(z, p, w, "gust", dir)

func _visible(from: Vector3, z: Zom) -> bool:
	var v: Vector3 = z.chest() - from
	var d: float = v.length()
	return d < 0.1 or sim.grid.ray(from, v / d, d) >= d

## Not behind a window, on a ledge or still rising.
static func _free(z: Zom) -> bool:
	return z.state != E.ZS.SPAWN and z.win.is_empty() and z.hop.is_empty() and z.climb.is_empty()

## A cloud of bees: it flies to the thickest crowd nearby and stings everybody inside, the whole time.
func _swarm(a: Dictionary, dt: float) -> void:
	var c: Dictionary = _cfg("bees")
	var pos: Vector3 = a["pos"]
	var r: float = a["r"]
	var b: Zom = sim.zombies.get(a["target"])
	if b == null or not _visible(pos, b) or sim.now >= float(a["look"]):
		a["look"] = sim.now + float(c["look"])
		b = null
		var best: float = -1e9
		var near: Array = []
		var seek: float = float(c["seek"])
		for z: Zom in sim.bodies():
			var d: float = z.chest().distance_to(pos)
			if d < seek:
				near.append([z, d])
		for one: Array in near:
			var z: Zom = one[0]
			var n: int = int(c["heavy_bonus"]) if z.big else 0
			for other: Array in near:
				var q: Zom = other[0]
				if Vector2(q.pos.x - z.pos.x, q.pos.z - z.pos.z).length() < r * 0.8:
					n += 1
			var score: float = minf(n, float(c["crowd_cap"])) - float(one[1]) * float(c["dist_cost"])
			if score > best and _visible(pos, z):
				best = score
				b = z
		var target: int = b.id if b != null else -1
		if target != int(a["target"]):
			a["target"] = target
			sim.ev("swarm", {"f": a["f"], "pos": pos, "id": target, "dur": float(a["end"]) - sim.now})
	if b != null:
		var v: Vector3 = b.chest() - pos
		var length: float = v.length()
		pos += v * minf(1.0, dt * float(c["speed"]) / (length if length > 0.0 else 1.0))
		a["pos"] = pos
	if float(a["sting"]) > sim.now:
		return
	a["sting"] = sim.now + float(c["sting"])
	var paid: bool = false
	var p: SimPlayer = a["p"]
	var w: Dictionary = a["w"]
	var dmg: float = float(Guns.def(w["id"])["dmg"])
	for z: Zom in sim.near(pos, r * 1.5 + 2.0):
		var h: float = Vector2(z.pos.x - pos.x, z.pos.z - pos.z).length()
		if z.gone or h > r + z.radius or absf(z.chest().y - pos.y) > float(c["dy"]) or (h > 1.0 and not _visible(pos, z)):
			continue
		var base: float = dmg * float(c["flat"])
		var hit: Hit
		if z.big:
			hit = _hit(z, p, w, base, "sting")
		else:
			var share: float = z.max_hp * float(c["brute_share"] if z.ty == "brute" else c["share"])
			var gun: float = base * (float(c["pap_mult"]) if w.get("pap", false) else 1.0)
			hit = _hit(z, p, w, base if gun >= share else share, "sting")
			if gun < share:
				hit.no_tier = true # the gun stays on the hit: its mods and its signature hear about the kill
		hit.no_points = paid # one "hit" per sting of the whole cloud
		if not sim.hit(hit):
			paid = true

func _vortex(a: Dictionary, dt: float) -> void:
	var c: Dictionary = _cfg("hole")
	var pos: Vector3 = a["pos"]
	var r: float = a["r"]
	var pulse: bool = sim.now >= float(a["next"])
	if pulse:
		a["next"] = sim.now + float(c["pulse"])
	var p: SimPlayer = a["p"]
	var w: Dictionary = a["w"]
	var dmg: float = float(Guns.def(w["id"])["dmg"])
	for z: Zom in sim.near(pos, r + 6.0):
		if z.gone or not _free(z):
			continue
		var v := Vector3(pos.x - z.pos.x, 0.0, pos.z - z.pos.z)
		var h: float = v.length()
		if h > r or absf(z.chest().y - pos.y) > float(c["dy"]) or not _visible(pos, z):
			continue
		if pulse and (h < float(c["crush_r"]) or z.big or z.status.has("frozen") or z.tiny):
			if z.big or z.ty == "brute":
				if sim.hit(_hit(z, p, w, dmg * float(c["heavy"] if z.big else c["brute"]), "crush")):
					continue
			else:
				_end(z, p, w, "crush", Vector3.ZERO)
				if z.gone:
					a["kills"] = int(a.get("kills", 0)) + 1
					continue
		if z.big or z.held or h < 0.01:
			continue
		var to: Vector3 = z.pos + v * minf(1.0, dt * float(c["pull"]) / h)
		if sim.nav != null and not sim.nav.clear(z.pos, to, minf(float(c["body"]), z.radius)):
			continue
		to.y = sim.grid.floor_at(to)
		z.pos = to
		z.ok_pos = to
		var node: int = sim.grid.node_at(to)
		if node >= 0:
			z.node = node
		z.knock_t = 0.0
		z.stun_t = sim.now + float(c["stun"])
		z.aim_t = 0.0

func tick(dt: float) -> void:
	for i: int in range(fields.size() - 1, -1, -1):
		var a: Dictionary = fields[i]
		if float(a["end"]) <= sim.now:
			fields.remove_at(i)
			Hooks.fire(sim, "expire", a["p"], {"pos": a["pos"], "weapon": a["w"], "tags": Guns.tags(a["w"]), "kills": int(a.get("kills", 0))})
			continue
		if a["fx"] == "hole":
			_vortex(a, dt)
		elif sim.now >= float(a["next"]):
			_swarm(a, minf(0.15, sim.now - float(a["next"]) + 0.1))
			a["next"] = sim.now + float(_cfg("bees")["every"])
	_stomp()

## Small ones can be stepped on.
func _stomp() -> void:
	var c: Dictionary = _cfg("shrink")
	var standing: Array[SimPlayer] = sim.standing()
	for z: Zom in sim.bodies():
		if not z.tiny or not _free(z):
			continue
		for p: SimPlayer in standing:
			if absf(p.pos.y - z.pos.y) < float(c["stomp_dy"]) and Vector2(p.pos.x - z.pos.x, p.pos.z - z.pos.z).length() < float(c["stomp_r"]):
				var h: Hit = Hit.make(z, p, z.hp, ["stomp"], "stomp")
				h.instakill = true
				sim.hit(h)
				break
