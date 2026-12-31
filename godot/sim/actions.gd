class_name SimActions
extends RefCounted
## What a hook can do. OPEN file: add a function with your action's name, touch nothing else.
## Every action: func name(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void
## ctx: whatever the event knows: h (Hit), z (Zom), pos, dir, tags, weapon, from, n, who, cast, row (the hook itself: source, key, gun).
## e: the effect row from the data, with its numbers. Exact rules: docs/CONTENT.md section 7.
## Damage made here must be `linked`, otherwise hooks would set off each other for ever; statuses and patches made here are linked too.

static var _me: SimActions = SimActions.new()

const OWN_DELAY: Array[String] = ["explode"] # does something else with `delay`

static func run(sim: Sim, action: String, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	if action == "" or not _me.has_method(action):
		if not sim.unknown_actions.has(action):
			sim.unknown_actions[action] = true
			push_warning("no such action yet: " + action)
		return
	if e.has("delay") and not OWN_DELAY.has(action):
		var then: Dictionary = ctx.duplicate() # the event moves on, this one keeps what it knew
		sim.later(float(e["delay"]), func() -> void: _me.call(action, sim, p, then, e))
		return
	_me.call(action, sim, p, ctx, e)

static func limits() -> Dictionary:
	return Data.row("progress", "limits")

# ---- reading an effect ----
## e[key], plus e[key_per] = {of, k, from, max}: grows with something the event knows.
static func num(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary, key: String, fallback: float) -> float:
	var v: float = float(e.get(key, fallback))
	var per: Dictionary = e.get(key + "_per", {})
	if per.is_empty():
		return v
	return v + minf(maxf(0.0, _of(sim, p, ctx, str(per["of"])) - float(per.get("from", 0.0))) * float(per["k"]), float(per.get("max", INF)))

static func _of(sim: Sim, p: SimPlayer, ctx: Dictionary, name: String) -> float:
	var h: Hit = ctx.get("h")
	match name:
		"crowd": return maxf(0.0, sim.near(ctx["pos"] + Vector3.UP * 0.8, 5.0).size() - 1.0)
		"nth": return float(h.nth) if h != null else 0.0
		"dist": return p.pos.distance_to(ctx["pos"])
		"speed": return Vector2(p.vel.x, p.vel.z).length()
		"head_streak": return float(p.mem.get("hk_heads", 0))
		"mag":
			var w: Dictionary = gun_of(p, ctx)
			return roundf(Guns.mag(w) * _gun_stat(p, w, "mag_size")) if not w.is_empty() else 0.0
		"kills":
			if ctx.get("cast") is Dictionary and not ctx.has("kills"):
				return float(ctx["cast"].get("kills", 0))
	return float(ctx.get(name, ctx.get("n", 0.0))) # drop, spent, kills, ...

static func _gun_stat(p: SimPlayer, w: Dictionary, stat: String) -> float:
	var v: float = p.stats.value(stat, 1.0, Guns.tags(w))
	var own: Stats = p.wstats.get(w["id"])
	return Stats.limit(stat, own.value(stat, v, Guns.tags(w)) if own != null else v, 1.0)

## The gun of the event, else the one in the hand.
static func gun_of(p: SimPlayer, ctx: Dictionary) -> Dictionary:
	var w: Dictionary = Hooks._gun(ctx)
	return w if not w.is_empty() else p.weapon()

## How much an effect hurts, as options for combat.blast() / chain(): {amount, raw, no_tier, boss_cap}.
## "power" = share of the hit that set it off, every bonus is in it already. "k" = share of a walker's health this round. "dmg" = a number, 550 = one walker.
static func force(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> Dictionary:
	var h: Hit = ctx.get("h")
	var out: Dictionary = {"linked": true, "boss_cap": float(e.get("boss", 0.01)), "no_tier": true}
	if e.has("power"):
		var of: float = h.amount if h != null else float(ctx.get("amount", 0.0))
		if e.get("of", "") == "overkill":
			of = h.over if h != null else 0.0
		return {"linked": true, "raw": true, "amount": of * num(sim, p, ctx, e, "power", 1.0)}
	if e.has("k"):
		out["amount"] = Hooks.rh(sim) * num(sim, p, ctx, e, "k", 0.1)
	else:
		out["amount"] = float(e.get("dmg", 100.0)) * Hooks.round_growth(sim)
	return out

## `dot` = share of a walker's health per second.
static func _strength(sim: Sim, e: Dictionary) -> float:
	return Hooks.rh(sim) * float(e["dot"]) if e.has("dot") else float(e.get("power", 1.0))

## A status an explosion or lightning leaves behind: {status, secs, dot}.
static func leaves(sim: Sim, e: Dictionary) -> Array:
	if not e.has("status"):
		return []
	return [[e["status"], float(e.get("secs", 3.0)), Hooks.rh(sim) * float(e["dot"]) if e.has("dot") else 1.0]]

static func place(p: SimPlayer, ctx: Dictionary, e: Dictionary) -> Vector3:
	match str(e.get("around", "it")):
		"me": return p.pos
		"aim": return p.pos + Vector3(-sin(p.yaw), 0.0, -cos(p.yaw)) * float(e.get("dist", 5.0))
		"from": return ctx.get("from", p.pos)
	return ctx.get("pos", p.pos)

## In front of the player, when the effect is a cone ({cone: degrees to each side}).
static func in_cone(p: SimPlayer, z: Zom, e: Dictionary) -> bool:
	if not e.has("cone"):
		return true
	var to: Vector3 = Hooks.flat_dir(p.pos, z.pos)
	return Vector3(-sin(p.yaw), 0.0, -cos(p.yaw)).dot(to) >= cos(deg_to_rad(float(e["cone"])))

## who: me (default) | both (me and `who` of the event) | team (everybody, or friends within r).
static func whom(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> Array[SimPlayer]:
	var out: Array[SimPlayer] = [p]
	match str(e.get("who", "me")):
		"both":
			if ctx.get("who") != null and ctx["who"] != p:
				out.append(ctx["who"])
		"team":
			for q: SimPlayer in sim.active():
				if q != p and (not e.has("r") or q.pos.distance_to(p.pos) <= float(e["r"])):
					out.append(q)
	return out

# ---- damage ----
## {r, power | k | dmg, tags, knock (below 0 pulls), around, cone, status, secs, dot, n + delay = that many, one every delay}
func explode(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	var pos: Vector3 = place(p, ctx, e) + Vector3.UP * 0.8
	var r: float = num(sim, p, ctx, e, "r", 3.0)
	var opts: Dictionary = force(sim, p, ctx, e)
	opts.merge({"tags": PackedStringArray(e.get("tags", ["explosive"])), "knock": float(e.get("knock", 5.0)), "skip": ctx.get("z") if ctx.has("h") else null, "statuses": leaves(sim, e)})
	if e.has("cone"):
		opts["only"] = func(z: Zom) -> bool: return in_cone(p, z, e)
	var bang: Callable = func() -> void:
		sim.ev("boom", {"pos": pos, "r": r, "w": "hook", "by": p.id if p != null else 0, "tags": e.get("tags", [])})
		sim.module("combat").call("blast", p, pos, r, opts["amount"], opts)
	if e.has("delay"):
		for i: int in int(e.get("n", 1)):
			sim.later(float(e["delay"]) * (i + 1), bang)
	else:
		bang.call()

## Jumps to the nearest others. {n, r, power | k | dmg, of: "overkill", tags, status, secs, look}
func chain(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	var opts: Dictionary = force(sim, p, ctx, e)
	if opts["amount"] < 1.0:
		return
	opts.merge({"tags": PackedStringArray(e.get("tags", ["shock"])), "statuses": leaves(sim, e), "look": e.get("look", ""), "skip": [ctx.get("z")]})
	sim.module("combat").call("chain", p, ctx["pos"], int(e.get("n", 3)), num(sim, p, ctx, e, "r", 7.0), opts["amount"], opts)

## A flat zombie sails away and hurts the first ones in its path. {power | k}
func paper_plane(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	var z: Zom = ctx["z"]
	var dir: Vector3 = ctx.get("dir", Vector3.ZERO)
	if dir == Vector3.ZERO:
		dir = Vector3.FORWARD.rotated(Vector3.UP, sim.rng.randf() * TAU)
	if not z.gone:
		sim.shove(z, dir, 20.0, 0.6, 1.0)
	var hurt: Dictionary = force(sim, p, ctx, e)
	var hits: int = 0
	for o: Zom in sim.near(ctx["pos"] + dir * 4.0 + Vector3.UP * 0.5, 3.5):
		if o == z or o.outside() or hits >= 4:
			continue
		hits += 1
		var h: Hit = Hit.make(o, p, hurt["amount"], ["toon", "ability", "reaction"], "power")
		h.linked = true
		h.raw = hurt.get("raw", false)
		h.boss_cap = hurt.get("boss_cap", 0.0)
		h.dir = dir
		h.knock = 8.0
		sim.hit(h)

## Before the damage: multiplies it. {mul, mul_per}. All of them on one hit together stop at the `pre` limit.
func scale(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	var h: Hit = ctx.get("h")
	if h == null:
		return
	var all: float = minf(h.scaled * num(sim, p, ctx, e, "mul", 1.0), float(limits()["pre"]))
	h.amount *= all / h.scaled
	h.scaled = all

## Takes health from the target. {k: x RH | cur: share of what is left | execute: dies below this share, boss: share of a big one's full health, knock, tags}
func strike(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	var z: Zom = ctx.get("z")
	if z == null or z.gone:
		return
	var src: Hit = ctx.get("h")
	var h: Hit = Hit.make(z, p, 0.0, PackedStringArray(e.get("tags", [])), src.how if src != null else "power")
	if e.has("k"):
		h.amount = Hooks.rh(sim) * num(sim, p, ctx, e, "k", 0.0)
		h.boss_cap = float(e.get("boss", 0.01))
		h.no_tier = true
	elif z.big:
		h.amount = z.max_hp * float(e.get("boss", 0.0))
		h.raw = true
	else:
		h.amount = (z.hp if z.hp < z.max_hp * float(e["execute"]) else 0.0) if e.has("execute") else z.hp * float(e.get("cur", 0.0))
		h.raw = true
	if h.amount <= 0.0:
		return
	h.linked = true
	h.no_points = true
	h.dir = ctx.get("dir", Vector3.ZERO)
	h.knock = float(e.get("knock", 0.0))
	sim.hit(h)

# ---- pushing and marking ----
## {id, secs, power | dot, r?}: on the zombie that was hit, or on everybody within r.
func status(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	var list: Array = sim.near(place(p, ctx, e) + Vector3.UP * 0.5, num(sim, p, ctx, e, "r", 3.0)) if e.has("r") else [ctx.get("z")]
	for z: Zom in list:
		if z != null and not z.gone:
			sim.status.call("add", z, str(e["id"]), num(sim, p, ctx, e, "secs", 3.0), _strength(sim, e), p, true)

## {kind, r, ttl, power, around, dist}. linked: it hurts, but what it kills sets off nothing.
func surface(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	var opts: Dictionary = {"by": p, "linked": true}
	for k: String in ["r", "ttl", "power"]:
		if e.has(k):
			opts[k] = num(sim, p, ctx, e, k, 0.0)
	sim.surfaces.call("add", str(e["kind"]), place(p, ctx, e), opts)

## Throws small ones away, a negative speed pulls, 0 only stuns. {r, speed, stun, around, from: "me", cone, touch: element}
func knock(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	var at: Vector3 = place(p, ctx, e)
	var r: float = num(sim, p, ctx, e, "r", 4.0)
	var speed: float = num(sim, p, ctx, e, "speed", 10.0)
	var from: Vector3 = p.pos if e.get("from", "") == "me" else at
	if ctx.get("z") == null or r > 2.0:
		sim.ev("ring", {"pos": at, "r": r, "by": p.id, "cone": e.get("cone", 0), "speed": speed})
	if e.has("touch"):
		sim.surfaces.call("touch", at, r, str(e["touch"]), p)
	for z: Zom in sim.near(at + Vector3.UP * 0.5, r):
		if not in_cone(p, z, e) or (z.heavy and speed != 0.0):
			continue
		if speed == 0.0: # just looks up
			if not z.big and not z.outside() and z.state != E.ZS.SPAWN:
				z.stun_t = maxf(z.stun_t, sim.now + float(e.get("stun", 0.6)))
			continue
		var dir: Vector3 = Hooks.flat_dir(from, z.pos)
		sim.shove(z, dir if dir != Vector3.ZERO else ctx.get("dir", Vector3.ZERO), speed, 0.4, float(e.get("stun", 0.6)))

# ---- gifts ----
## {n, who, r}
func heal(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	for q: SimPlayer in whom(sim, p, ctx, e):
		sim.module("players").call("heal", q, num(sim, p, ctx, e, "n", 10.0))

## {n} points, {mul}: what the kill paid once more (mul - 1) times, {frac, max}: interest on what you have. who: team.
func points(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	for q: SimPlayer in whom(sim, p, ctx, e):
		var n: float = num(sim, p, ctx, e, "n", 0.0)
		if e.has("mul"):
			var h: Hit = ctx.get("h")
			n += (float(e["mul"]) - 1.0) * (h.paid if h != null else 0)
		if e.has("frac"):
			n += q.points * float(e["frac"])
		sim.points(q, roundi(minf(n, float(e.get("max", INF)))), "bonus", true)

## A temporary stat effect. {stat, for: tag, add | mul, secs (0 = until used), stacks, uses, who, bound: only this gun}
func buff(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	var row: Dictionary = ctx.get("row", {})
	for q: SimPlayer in whom(sim, p, ctx, e):
		Buffs.give(sim, q, str(row.get("key", hash(e))), str(row.get("source", "")), str(row.get("gun", "")), e)

## Cannot be hurt for a moment. {secs, who}. Never longer than `safe` seconds in a row, then a pause.
func safe(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	var most: float = float(limits()["safe"])
	for q: SimPlayer in whom(sim, p, ctx, e):
		var run: Vector2 = q.mem.get("hk_safe", Vector2(-99.0, -99.0)) # from, to
		if sim.now > run.y:
			if sim.now < run.y + float(limits()["safe_pause"]):
				continue
			run = Vector2(sim.now, sim.now)
		run.y = maxf(run.y, minf(run.x + most, sim.now + num(sim, p, ctx, e, "secs", 2.0)))
		q.mem["hk_safe"] = run
		q.safe_t = maxf(q.safe_t, run.y)
		sim.ev("safe", {"pid": q.id, "secs": snappedf(run.y - sim.now, 0.1)})

## {kind, n}: coins, candy, powerup (the next one of the bag, counts for the round's four) or any power-up by name.
func drop(sim: Sim, _p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	for i: int in int(e.get("n", 1)):
		(sim.module("summons") as Summons).drop(str(e.get("kind", "maxammo")), ctx["pos"])

## {what: cutout | bread | goose | bees | storm, secs, every_s, k, r, max, hide, follow, around}
func summon(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	(sim.module("summons") as Summons).add(p, place(p, ctx, e), e, str(ctx.get("row", {}).get("source", "")))

## More seconds before bleeding out. {n}
func bleed(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	if p.down:
		p.bleed = minf(sim.module("players").call("full_bleed", p), p.bleed + num(sim, p, ctx, e, "n", 0.0))
		sim.touch_state(false)

## {what: mod_or_points, n}
func grant(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	if str(e.get("what", "")) == "mod_or_points" and sim.module("bench").call("gift_mod", p, p.weapon()):
		return
	sim.points(p, int(num(sim, p, ctx, e, "n", 0.0)), "bonus", true)

## A free spell at `mul` x its damage. {spell | "same", mul, aim, n}. sim/abilities.gd does it: free_cast(p, spell, mul, "it", ctx) with the target in ctx.z and ctx.pos.
func cast(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	var spell: String = str(e.get("spell", "same"))
	if spell == "same" and ctx.has("card"):
		ctx.deck.again(p, ctx["card"])
		return
	if spell == "same":
		spell = str(ctx.get("spell", ""))
	var magic: SimModule = sim.module("abilities")
	if spell == "" or magic == null or not magic.has_method("free_cast"):
		return
	for z: Variant in _aims(sim, p, ctx, e):
		if not sim.bucket(p, "hk_cast", float(limits()["casts"]), maxf(float(limits()["casts"]), float(e.get("n", 1)))):
			return
		var to: Dictionary = ctx.duplicate()
		to["free"] = true
		if z is Zom:
			to["z"] = z
			to["pos"] = (z as Zom).pos
			to["at"] = (z as Zom).pos
		magic.call("free_cast", p, spell, float(e.get("mul", 1.0)), "it", to)

## Zombies the free casts go for. [null] = where the event was.
static func _aims(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> Array:
	var eye: Vector3 = p.pos + Vector3.UP * 1.5
	var best: Zom = null
	match str(e.get("aim", "it")):
		"crowd":
			var squares: Dictionary = {} # 4 x 4 m -> who stands there. Counting around everybody would cost 20 ms with 150 of them
			for z: Zom in sim.near(p.pos, 20.0):
				if not z.outside():
					(squares.get_or_add(Vector2i(floori(z.pos.x / 4.0), floori(z.pos.z / 4.0)), []) as Array).append(z)
			var crowds: Array = squares.values()
			crowds.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
			for crowd: Array in crowds:
				for z: Zom in crowd.slice(0, 3):
					if sim.sees(eye, z):
						return [z]
			return []
		"strongest":
			for z: Zom in sim.near(p.pos, 25.0):
				if (best == null or z.hp > best.hp) and not z.outside() and z.state != E.ZS.SPAWN:
					best = z
			return [best] if best != null else []
		"mag_targets":
			var list: Array = (ctx.get("mag_targets", []) as Array).map(func(id: int) -> Zom: return sim.zombies.get(id))
			list = list.filter(func(z: Zom) -> bool: return z != null)
			return list.slice(maxi(0, list.size() - int(e.get("n", 5))))
	return [ctx.get("z")]

# ---- things only the client can do, sent to that player as event `boon{pid, what, ...}`. Shapes: docs/SIM.md ----
## {n | frac, to: mag | reserve, pay: out of the reserve, guns: all}. Free bullets come at most once a tick per gun.
func ammo(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	for w: Dictionary in p.weapons if e.get("guns", "") == "all" else [gun_of(p, ctx)]:
		if w.is_empty() or w.id == "cards":
			continue
		if not e.get("pay", false):
			var key: String = "hk_ammo_" + str(w["id"])
			if int(p.mem.get(key, -1)) == sim.ticks:
				continue
			p.mem[key] = sim.ticks
		_boon(sim, p, e, "ammo", {"w": w["id"], "to": e.get("to", "mag"), "pay": e.get("pay", false)})

## {n}: at most 8 a second. {refund}: this share of what the cast cost, at most 75% of a cast from all sources (a refund of 1 gives everything).
func mana(sim: Sim, p: SimPlayer, ctx: Dictionary, e: Dictionary) -> void:
	var n: float = num(sim, p, ctx, e, "n", 0.0)
	if n > 0.0:
		var b: Array = p.buckets.get_or_add("hk_mana", [float(limits()["mana_burst"]), sim.now])
		b[0] = minf(float(limits()["mana_burst"]), b[0] + (sim.now - b[1]) * float(limits()["mana"]))
		b[1] = sim.now
		n = minf(n, b[0])
		b[0] -= n
	if e.has("refund"):
		var c: Dictionary = ctx["cast"] if ctx.get("cast") is Dictionary else ctx # the `cast` event itself knows the cost too
		var cost: float = float(c.get("mana", 0.0))
		var most: float = cost if float(e["refund"]) >= 1.0 else cost * float(limits()["refund"])
		var back: float = clampf(cost * float(e["refund"]), 0.0, maxf(0.0, most - float(c.get("back", 0.0))))
		c["back"] = float(c.get("back", 0.0)) + back
		n += back
	if n >= 0.05:
		_boon(sim, p, {}, "mana", {"n": snappedf(n, 0.1)})

func launch(sim: Sim, p: SimPlayer, _ctx: Dictionary, e: Dictionary) -> void:
	_boon(sim, p, e, "launch", {"jumps": true})

func cooldown(sim: Sim, p: SimPlayer, _ctx: Dictionary, e: Dictionary) -> void:
	var what: String = str(e.get("what", "spells"))
	var l := SpellLedger.of(sim, p)
	for id: String in l.ready:
		if AbilityRules.cut_applies(what, id):
			var cut: float = float(e.get("n", 0.0)) + float(e.get("secs", 0.0)) + float(e.get("frac", 0.0)) * AbilityRules.cooldown(p.stats, id)
			l.ready[id] = maxf(sim.now, float(l.ready[id]) - cut)
	_boon(sim, p, e, "cooldown:" + what)

func _boon(sim: Sim, p: SimPlayer, e: Dictionary, what: String, more: Dictionary = {}) -> void:
	var data: Dictionary = {"pid": p.id, "what": what}
	for k: String in ["n", "frac", "up", "back", "secs"]:
		if e.has(k):
			data[k] = e[k]
	if what == "ammo" and more.get("w") == "freezer":
		sim.module("cold_ray").gain(p, data.merged(more, true))
	sim.ev_to(p, "boon", data.merged(more, true))
