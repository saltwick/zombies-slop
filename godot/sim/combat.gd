extends SimModule
## What the clients say they hit, checked and turned into Hits: guns, projectiles, grenades, thrown guns, knife, blade.
## Guns with an `fx` (wonder weapons) and kinds shield, cards, flame are answered by their own modules.

const ELEMENTS: Array[String] = ["fire", "ice", "shock", "holy", "wind", "water"]

var cfg: Dictionary

func setup() -> void:
	cfg = Data.t("combat")

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	match str(m["t"]):
		"fire":
			_fire(p, m)
		"hit":
			_hit(p, m)
		"boom":
			return _boom(p, m)
		"nade":
			_nade(p, m)
		"melee":
			_melee(p, m)
		"blade":
			_blade(p, m)
		"knife":
			_knife(p, m)
		_:
			return false
	return true

static func ok_vec(v: Variant, most: float = 1000.0) -> bool:
	return v is Vector3 and (v as Vector3).is_finite() and (v as Vector3).length() <= most

static func str_of(v: Variant) -> String:
	return v if v is String else ""

# ---- guns ----
func _fire(p: SimPlayer, m: Dictionary) -> void:
	var w: Dictionary = p.owned(str_of(m.get("w")), sim.now)
	if w.is_empty() or w.id in ["cards", "freezer"] or not ok_vec(m.get("o")) or not (m.get("d") is Array or m.get("d") is PackedVector3Array) or not sim.bucket(p, "fire", 30.0, 40.0):
		return
	var dirs: Array = []
	for d: Variant in m["d"]:
		if ok_vec(d, 3.5) and dirs.size() < 12:
			dirs.append(d)
	sim.ev("fire", {"pid": p.id, "w": w["id"], "pap": w["pap"], "tier": w["tier"], "el": w["el"], "o": m["o"], "d": dirs}, p)
	Hooks.shot(sim, p, w)
	if Guns.def(w["id"]).has("wear"):
		_wear(p, w)

## The golden gun: every shot past the safe ones is a bit more likely to be its last.
func _wear(p: SimPlayer, w: Dictionary) -> void:
	if not p.weapons.has(w):
		return
	w["shots"] = int(w.get("shots", 0)) + 1
	var c: float = Guns.break_chance(w, w["shots"]) * p.stats.value("wear", 1.0)
	if sim.chance(c):
		sim.module("players").call("take_weapon", p, w["id"])
		sim.ev("gunbreak", {"pid": p.id, "w": w["id"], "shots": w["shots"]})
	elif c >= 0.03 and not w.get("cracked", false):
		w["cracked"] = true
		sim.toast(p, "gun_cracking", {"name": Guns.display_name(w)})

func _hit(p: SimPlayer, m: Dictionary) -> void:
	var w: Dictionary = p.owned(str_of(m.get("w")), sim.now)
	if w.is_empty() or not m.get("h") is Array:
		return
	var d: Dictionary = Guns.def(w["id"])
	var insta: bool = d.get("instakill", false)
	if d["kind"] != "hitscan" or not sim.bucket(p, "hit_" + str(w["id"]), float(d["rpm"]) / 60.0 * 1.4 * stat(p, w, "fire_rate", 1.0, Guns.tags(w)), 2.0 if insta else 8.0):
		return
	var tags: PackedStringArray = tags_of(p, w)
	var most: int = 1 if insta else int(stat(p, w, "pellets", float(d["pellets"]), tags)) * int(stat(p, w, "pierce", float(d.get("pierce", 1)), tags)) * 2
	var head: float = Damage.head_mult(p, w, tags)
	var reach: float = float(d["range"]) * 1.15 + 6.0
	var sums: Dictionary = {} # zombie -> [amount before the head factor, any head, pellets]
	for h: Variant in (m["h"] as Array).slice(0, most):
		if not h is Array or (h as Array).size() < 2 or not h[0] is int:
			continue
		var z: Zom = sim.zombies.get(h[0])
		if z == null or flat(z.pos, p.pos) > reach:
			continue
		var a: Array = sums.get_or_add(z, [0.0, false, 0])
		var is_head: bool = h[1] if h[1] is bool else int(h[1]) != 0 if h[1] is int else false
		a[0] += head if is_head else 1.0
		a[1] = a[1] or is_head
		a[2] += 1
	var nth: int = -1
	var kills: int = 0
	for z: Zom in sums:
		nth += 1
		if z.gone:
			continue
		var a: Array = sums[z]
		# all pellets on one body are one hit; the resolver multiplies by the head factor again, so take it out here
		var h: Hit = Hit.make(z, p, float(d["dmg"]) * a[0] / (head if a[1] else 1.0), tags, "gun")
		h.weapon = w
		h.head = a[1]
		h.pellets = a[2]
		h.bodies = sums.size()
		h.nth = nth
		h.last_round = m.get("last", false) == true
		h.instakill = insta
		h.boss_dmg = float(d.get("bossDmg", 0.0))
		h.dir = Hooks.flat_dir(p.pos, z.pos)
		h.knock = stat(p, w, "bullet_knock", 0.0, tags)
		kills += 1 if sim.hit(h) else 0
	if nth < 0:
		return
	_touch(p, (sums.keys()[0] as Zom).pos, 0.5, tags) # sim/surfaces.gd limits bullets to a few a second
	if kills > 1:
		Hooks.fire(sim, "multikill", p, {"pos": p.pos, "weapon": w, "tags": tags, "n": kills})
	Hooks.shot_done(sim, p, w, tags, sums.size())

## Guns.tags plus the elements that effects add (`tag_fire` and friends).
static func tags_of(p: SimPlayer, w: Dictionary) -> PackedStringArray:
	var tags: PackedStringArray = Guns.tags(w)
	for el: String in ["fire", "ice", "shock"]:
		if not tags.has(el) and stat(p, w, "tag_" + el, 0.0, tags) > 0.0:
			tags.append(el)
	return tags

## Bullets and blasts with an element meet what lies on the ground.
func _touch(p: SimPlayer, pos: Vector3, r: float, tags: PackedStringArray) -> void:
	if sim.surfaces == null:
		return
	for tag: String in tags:
		if ELEMENTS.has(tag):
			sim.surfaces.call("touch", pos, r, tag, p)

## A stat from the player and from the gun itself, clamped.
static func stat(p: SimPlayer, w: Dictionary, key: String, base: float, tags: PackedStringArray = []) -> float:
	var v: float = p.stats.value(key, base, tags)
	var own: Stats = p.wstats.get(w.get("id", ""))
	if own != null:
		v = own.value(key, v, tags)
	return v if v == base else Stats.limit(key, v, base)

static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# ---- things that explode ----
func _boom(p: SimPlayer, m: Dictionary) -> bool:
	var pos: Variant = m.get("pos")
	var id: String = str_of(m.get("w"))
	if not ok_vec(pos):
		return true
	var opts: Dictionary = {}
	var amount: float
	var r: float
	if id == "grenade":
		if int(p.mem.get("in_air", 0)) <= 0:
			return true
		p.mem.in_air -= 1
		var g: Dictionary = cfg["grenade"]
		amount = float(g["dmg"]) * (1.0 + float(sim.G["round"]) * float(g["round_growth"]))
		r = float(g["radius"])
		opts["tags"] = PackedStringArray(g["tags"])
	else:
		var w: Dictionary = p.owned(id, sim.now)
		var d: Dictionary = Guns.def(id)
		if w.is_empty():
			return true
		opts["weapon"] = w
		opts["tags"] = tags_of(p, w)
		if d.has("toss"): # a thrown gun: the bullets left in it are the charge
			var t: Dictionary = d["toss"]
			if not sim.bucket(p, "toss", 2.2, 4.0) or flat(pos, p.pos) > float(t["speed"]) * float(t["fuse"]) + 8.0:
				return true
			var n: int = clampi(m["n"], 0, roundi(Guns.mag(w) * stat(p, w, "mag_size", 1.0))) if m.get("n") is int else 0
			amount = (float(t["dmg"]) + float(t["per"]) * n) * (1.0 + float(sim.G["round"]) * float(cfg["toss"]["round_growth"]))
			r = float(t["radius"])
			opts["tags"] = PackedStringArray(["explosive", "toss", d["class"]])
		else:
			if d["kind"] != "projectile":
				return false
			if d.has("fx"):
				return false # sim/wonder.gd
			var seek: bool = d.get("seek", false)
			if not sim.bucket(p, "boom_" + id, 3.2 if seek else float(d["rpm"]) / 60.0 * 1.4 * stat(p, w, "fire_rate", 1.0, Guns.tags(w)), 9.0 if seek else 5.0) or flat(pos, p.pos) > float(d["range"]) * 1.2 + 6.0:
				return true
			amount = float(d["dmg"])
			r = float(d["radius"])
			opts["chain"] = int(d.get("chain", 0))
	r *= stat(p, opts.get("weapon", {}), "blast_radius", 1.0, opts["tags"])
	sim.ev("boom", {"pos": pos, "r": r, "w": id, "by": p.id})
	var got: Array[Zom] = blast(p, pos, r, amount, opts)
	Hooks.fire(sim, "impact", p, {"pos": pos, "weapon": opts.get("weapon", {}), "tags": opts["tags"], "amount": Damage.full(p, opts.get("weapon", {}), amount, opts["tags"])})
	if opts.has("weapon"):
		Hooks.shot_done(sim, p, opts["weapon"], opts["tags"], got.size())
	_self_damage(p, pos, r)
	return true

## What blast() and chain() may be told about the hits they make: weapon, linked, no_points, statuses, raw, no_tier, boss_cap, cast (see sim/hit.gd).
static func _fill(h: Hit, opts: Dictionary) -> void:
	h.weapon = opts.get("weapon", Hit.EMPTY)
	h.linked = opts.get("linked", false)
	h.no_points = opts.get("no_points", h.linked)
	h.statuses = opts.get("statuses", Hit.NONE)
	h.raw = opts.get("raw", false)
	h.no_tier = opts.get("no_tier", false)
	h.boss_cap = opts.get("boss_cap", 0.0)
	h.cast = opts.get("cast")

## Damage to everything in a ball, less at the edge. opts: tags, knock, how, chain, skip (Zom), full (no falloff), edge (share lost at the rim), only (filter), and those of _fill.
## Returns the zombies that were in it.
func blast(p: SimPlayer, pos: Vector3, r: float, amount: float, opts: Dictionary = {}) -> Array[Zom]:
	var b: Dictionary = cfg["blast"]
	var tags: PackedStringArray = opts.get("tags", PackedStringArray(["explosive"]))
	var got: Array[Zom] = sim.near(pos, r)
	var kills: int = 0
	for z: Zom in got:
		if z == opts.get("skip") or z.gone or (opts.has("only") and not (opts["only"] as Callable).call(z)):
			continue
		var edge: float = 0.0 if opts.get("full", false) else float(opts.get("edge", b["edge_loss"])) * Sim.body_dist(z, pos) / r
		var h: Hit = Hit.make(z, p, amount * (1.0 - edge), tags, opts.get("how", "boom"))
		_fill(h, opts)
		h.dir = Hooks.flat_dir(pos, z.pos)
		h.knock = float(opts.get("knock", b["knock"]))
		h.bodies = got.size()
		kills += 1 if sim.hit(h) else 0
	if kills > 1 and p != null and not opts.get("linked", false) and opts.get("cast") == null: # casts are counted as a whole in hooks.gd
		Hooks.fire(sim, "multikill", p, {"pos": pos, "weapon": opts.get("weapon", {}), "tags": tags, "n": kills})
	_touch(p, pos, r * 0.7, tags)
	if int(opts.get("chain", 0)) > 0 and not got.is_empty():
		chain(p, pos, int(opts["chain"]), float(b["chain_range"]), amount * float(b["chain_damage"]), {"tags": tags, "weapon": opts.get("weapon", {}), "skip": got, "linked": opts.get("linked", false), "how": opts.get("how", "boom")})
	return got

## Jumps from body to body, always to the nearest one not hit yet. opts: tags, skip (Array), fade (factor per jump), how, and those of _fill.
func chain(p: SimPlayer, from: Vector3, n: int, reach: float, amount: float, opts: Dictionary = {}) -> int:
	var seen: Dictionary = {}
	for z: Variant in opts.get("skip", []):
		seen[z] = true
	var pts: Array = [from]
	var at: Vector3 = from
	for i: int in n:
		var best: Zom = null
		var bd: float = reach
		for list: Array in sim.near_lists(at, reach):
			for z: Zom in list:
				if z.gone or not z.win.is_empty() or not z.hop.is_empty():
					continue
				var d: float = flat(z.pos, at)
				if d < bd and not seen.has(z) and Sim.body_dist(z, at) <= reach:
					bd = d
					best = z
		if best == null:
			break
		seen[best] = true
		at = best.pos
		if opts.has("targets"):
			opts["targets"].append(best.id) # a held arc follows bodies between hits
		else:
			pts.append(best.chest())
		var h: Hit = Hit.make(best, p, amount, opts.get("tags", PackedStringArray(["shock"])), opts.get("how", "boom"))
		_fill(h, opts)
		h.no_points = true
		sim.hit(h)
		amount *= float(opts.get("fade", 1.0))
	if pts.size() > 1:
		sim.ev("chain", {"pts": pts, "look": opts.get("look", "")})
	return pts.size() - 1

func _self_damage(p: SimPlayer, pos: Vector3, r: float) -> void:
	var b: Dictionary = cfg["blast"]
	var d: float = (p.pos + Vector3.UP).distance_to(pos)
	if d < r * float(b["self_share"]):
		var hurt: float = minf(p.hp - 1.0, float(b["self_damage"]) * (1.0 - d / r))
		if hurt >= 1.0:
			sim.damage_player(p, hurt, pos, ["self"])

func _nade(p: SimPlayer, m: Dictionary) -> void:
	if not ok_vec(m.get("o")) or not ok_vec(m.get("d"), 100.0) or not sim.bucket(p, "nade", 2.0, 6.0):
		return
	var id: String = str_of(m.get("w"))
	var e: Dictionary = {"pid": p.id, "o": m["o"], "d": m["d"]}
	if Guns.def(id).has("toss") and not p.owned(id, sim.now).is_empty():
		e["w"] = id
	else:
		if not p.mem.has("unlimited"):
			if int(p.mem.get("grenades", 0)) <= 0:
				return
			p.mem.grenades -= 1
			sim.touch_state()
		p.mem.in_air = int(p.mem.get("in_air", 0)) + 1
	sim.ev("nade", e, p)

# ---- up close ----
func _melee(p: SimPlayer, m: Dictionary) -> void:
	var k: Dictionary = Data.row("knives", p.knife)
	var heavy: bool = m.get("heavy") == true or m.get("heavy") is int and m["heavy"] == 1
	var s: Dictionary = cfg["stab"]
	var c: Dictionary = cfg["melee"]
	var tags: PackedStringArray = ["melee", "knife"]
	var rate: float = p.stats.ask("melee_rate", 1.0) * 1.3 / float(k["cooldown"])
	if p.down or not m.get("ids") is Array:
		return
	if not (sim.bucket(p, "heavy", rate / float(s["cooldown"]), 1.4) if heavy else sim.bucket(p, "melee", rate, 2.0)):
		return
	sim.ev("slash", {"pid": p.id, "h": heavy}, p)
	var reach: float = p.stats.ask("melee_range", float(k["range"])) + float(k.get("lunge", 0.0)) # the leap may still be on its way to us
	var floor_: float = p.stats.ask("knife_floor", 0.0) * Hooks.rh(sim)
	for z: Zom in _named(m["ids"], int(k.get("most", c["most"]))):
		if flat(z.pos, p.pos) > reach + z.radius + 1.2 or absf(z.pos.y - p.pos.y) > 3.5:
			continue
		var hurt: float = knife_damage(k, z) * (float(s["dmg"]) if heavy else 1.0)
		if not z.big:
			hurt = maxf(hurt, floor_)
		var h: Hit = Hit.make(z, p, hurt, tags, "melee")
		h.dir = Hooks.flat_dir(p.pos, z.pos)
		h.knock = float(k.get("knock", c["knock"]))
		h.knock_time = float(c["knock_time"])
		h.stun = float(k.get("stun", c["stun"]))
		if sim.hit(h):
			sim.module("players").call("heal", p, p.stats.ask("knife_heal", 0.0))

## A knife from the luggage does `k` walker healths, so it is worth as much in round 25 as in round 5. A big one loses at most `boss` of its health to that.
func knife_damage(k: Dictionary, z: Zom) -> float:
	var grown: float = float(k.get("k", 0.0)) * Hooks.rh(sim)
	if z.big:
		grown = minf(grown, float(cfg["melee"]["boss"]) * z.max_hp)
	return maxf(float(k["dmg"]), grown)

func _blade(p: SimPlayer, m: Dictionary) -> void:
	var w: Dictionary = p.owned("blade", sim.now)
	var d: Dictionary = Guns.def("blade")
	var air: bool = m.get("air") == true or m.get("air") is int and m["air"] == 1
	if p.down or w.is_empty() or not m.get("ids") is Array or not sim.bucket(p, "blade", float(d["rpm"]) / 60.0 * 1.3, 2.0):
		return
	sim.ev("blade", {"pid": p.id, "air": air}, p)
	for z: Zom in _named(m["ids"], 1 if air else 3):
		if flat(z.pos, p.pos) > float(d["range"]) + (float(d["lunge"]) if air else 0.0) + z.radius + 1.2 or absf(z.pos.y - p.pos.y) > (9.0 if air else 3.5):
			continue
		var h: Hit = Hit.make(z, p, float(d["dmg"]), Guns.tags(w), "blade")
		h.weapon = w
		h.instakill = air
		h.boss_dmg = float(d["bossDmg"]) if air else 0.0
		h.dir = Hooks.flat_dir(p.pos, z.pos)
		sim.hit(h)

func _named(ids: Array, most: int) -> Array[Zom]:
	var out: Array[Zom] = []
	for id: Variant in ids.slice(0, most):
		var z: Zom = sim.zombies.get(id) if id is int else null
		if z != null and not out.has(z):
			out.append(z)
	return out

## Knife in hand or not, and showing off. Only for the others to see.
func _knife(p: SimPlayer, m: Dictionary) -> void:
	if m.get("look", false):
		if p.kout and not p.down and sim.bucket(p, "look", 1.0, 2.0):
			sim.ev("inspect", {"pid": p.id}, p)
		return
	var on: bool = m.get("on", false) == true
	if on != p.kout and sim.bucket(p, "knife", 5.0, 10.0):
		p.kout = on
		sim.touch_state()

func dev(p: SimPlayer, m: Dictionary) -> bool:
	match str(m.get("cmd", "")):
		"weapon":
			var id: String = str_of(m.get("w"))
			if Guns.def(id).is_empty():
				return true
			sim.give_weapon(p, id, int(m.get("tier", -1)))
			if m.get("pap", false) == true and not p.weapon().pap:
				p.weapon()["pap"] = true
				if id == "cards" and sim.module("cards"):
					sim.module("cards").deck_for(p).washed()
			sim.refresh_stats(p)
		"knife", "gloves":
			if not Data.row("knives" if m["cmd"] == "knife" else "gloves", str_of(m.get("w"))).is_empty() and not m.get("next", false):
				p.set(m["cmd"], m["w"])
				sim.refresh_stats(p)
				return true
			return false # next: rig the next crate, sim/crates.gd
		"points":
			p.points += int(m.get("n", 50000))
		"god":
			p.god = m.get("on", not p.god) == true
			if m.get("all", false):
				for q: SimPlayer in sim.players.values():
					q.god = p.god
		"status":
			var targets: Array = sim.zombies.values()
			if m.has("nearest"):
				targets.sort_custom(func(a: Zom, b: Zom) -> bool:
					return p.pos.distance_squared_to(a.pos) < p.pos.distance_squared_to(b.pos))
				targets = targets.slice(0, int(m.nearest))
			m["applied"] = 0
			for z: Zom in targets:
				if sim.status.call("add", z, str(m.get("id", "burning")), float(m.get("secs", 5.0)), float(m.get("power", 1.0)), p):
					m["applied"] += 1
		_:
			return false
	return true
