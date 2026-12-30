class_name Hooks
extends SimModule
## "When X happens, do Y": runs the `hook` effects a player carries (perks, glow-ups, gloves, upgrades) and those of the gun involved.
## Effect: {"hook": "kill", "do": "explode", "tag": "bullet", "chance": .2, "every": 5, "gap": 3, "icd": .5, "if": "airborne" or [..], ...numbers for the action}.
## Events and what they carry: docs/CONTENT.md section 5. Who fires what: docs/SIM.md. From another module: Hooks.fire(sim, "name", p, ctx).
## Nothing runs for ever: damage made by an action is `linked` and a linked hit fires no event.

const TOLD := {"reload": 4.0, "land": 3.0, "stomp": 6.0} # what a client may report, times per second
const STOMP_REACH := 1.6
const TARGETS := 5              # zombies remembered since the last reload

static var BUMPING: int = int(E.F["SPRINT"]) | int(E.F["AIR"]) | int(E.F["SLIDE"]) | int(E.F["ICE"]) # walking into somebody is no bump

var _powers: String = ""        # running team power-ups that have effects

# ---- running effects ----
static func fire(sim: Sim, event: String, p: SimPlayer, ctx: Dictionary = {}) -> void:
	if p == null:
		return
	if p.counts.has(event) and event != "kill": # kills are counted in on_kill, linked ones too
		Quests.heard(sim, event, p, ctx)
	if sim.hook_depth >= int(Data.row("progress", "limits")["depth"]):
		return
	sim.hook_depth += 1
	if p.stats.hooks.has(event):
		_run_list(sim, p.stats.hooks[event], p, ctx)
	var own: Stats = p.wstats.get(_gun(ctx).get("id", ""))
	if own != null and own.hooks.has(event):
		_run_list(sim, own.hooks[event], p, ctx)
	sim.hook_depth -= 1

## The gun an event is about, {} when none.
static func _gun(ctx: Dictionary) -> Dictionary:
	var h: Hit = ctx.get("h")
	return h.weapon if h != null else ctx.get("weapon", {})

## Does anything of this player listen? Ask before building a context for something that happens often.
static func heard(p: SimPlayer, event: String, gun: String = "") -> bool:
	if p.stats.hooks.has(event) or p.counts.has(event):
		return true
	var own: Stats = p.wstats.get(gun) if gun != "" else null
	return own != null and own.hooks.has(event)

static func _run_list(sim: Sim, list: Array, p: SimPlayer, ctx: Dictionary, source: String = "") -> void:
	for row: Dictionary in list:
		var e: Dictionary = row["e"]
		if source != "" and row["source"] != source:
			continue
		if e.has("tag") and not (ctx.get("tags", PackedStringArray()) as PackedStringArray).has(e["tag"]):
			continue
		if e.has("need") and not _enough(ctx, int(e["need"])):
			continue
		ctx["row"] = row
		if e.has("if") and not all_hold(sim, e["if"], p, ctx):
			continue
		if e["hook"] == "friend_kill" and e.has("r") and p.pos.distance_to((ctx["who"] as SimPlayer).pos) > float(e["r"]):
			continue
		if _its_turn(sim, p, row, e, ctx):
			SimActions.run(sim, str(e.get("do", "")), p, ctx, e)

## A cast kills one after the other: it is worth something once, at exactly the number. A blast knows its total at the end.
static func _enough(ctx: Dictionary, need: int) -> bool:
	var n: int = int(ctx.get("n", 0))
	return n == need if ctx.get("cast") is Dictionary and ctx.has("one_by_one") else n >= need

## every, every_s, gap, icd, chance. When the n-th time comes during the cooldown it waits for the next event, it is not lost.
static func _its_turn(sim: Sim, p: SimPlayer, row: Dictionary, e: Dictionary, ctx: Dictionary) -> bool:
	if not row.has("key"):
		row["key"] = "%s|%s|%d" % [row["source"], e["hook"], hash(e)]
	var key: String = row["key"]
	if e["hook"] == "tick" and e.has("every_s"): # elsewhere it belongs to the thing that is called, like a storm
		if sim.now < float(p.cds.get(key, -1.0)):
			return false
		p.cds[key] = sim.now + float(e["every_s"]) - 0.001
	var ready: bool = not e.has("icd") or sim.now >= float(p.cds.get(key + "i", -1.0))
	if e.has("every"):
		var counts: Dictionary = ctx.deck.signature_counts if ctx.has("deck") and row.source == "sig:cards" else p.mem
		var n: int = int(counts.get(key, 0)) + 1
		if e.has("gap"): # only counts while they come quickly after each other
			if sim.now - float(p.cds.get(key + "g", -99.0)) > float(e["gap"]):
				n = 1
			p.cds[key + "g"] = sim.now
		var due: bool = n >= int(e["every"])
		counts[key] = (0 if ready else int(e["every"]) - 1) if due else n
		if not due:
			return false
	if not ready or (e.has("chance") and not sim.chance(float(e["chance"]))):
		return false
	if e.has("icd"):
		p.cds[key + "i"] = sim.now + float(e["icd"])
	return true

# ---- conditions ----
static func all_hold(sim: Sim, what: Variant, p: SimPlayer, ctx: Dictionary) -> bool:
	if what is Array:
		for w: String in what:
			if not holds(sim, w, p, ctx):
				return false
		return true
	return holds(sim, str(what), p, ctx)

## One condition. A leading ! turns it around, "near:8" carries a number, "chilled|frozen" means either. Any status id works too: had BEFORE this hit.
static func holds(sim: Sim, what: String, p: SimPlayer, ctx: Dictionary) -> bool:
	if what.begins_with("!"):
		return not holds(sim, what.substr(1), p, ctx)
	if what.contains("|"): # one of them is enough
		for one: String in what.split("|"):
			if holds(sim, one, p, ctx):
				return true
		return false
	var cut: int = what.find(":")
	var word: String = what.substr(cut + 1) if cut > 0 else ""
	var n: float = word.to_float()
	var h: Hit = ctx.get("h")
	var z: Zom = ctx.get("z")
	match what.substr(0, cut) if cut > 0 else what:
		"airborne": return p.airborne()
		"sliding": return p.flags & int(E.F["SLIDE"]) != 0
		"sprinting": return p.flags & int(E.F["SPRINT"]) != 0
		"aiming": return p.flags & int(E.F["ADS"]) != 0
		"downed": return p.down
		"still": return sim.now - p.moved_t >= 1.0
		"ball": return in_ball(p)
		"low_hp": return p.hp < p.max_hp * 0.35
		"high_hp": return p.hp > p.max_hp * 0.75
		"alone": return sim.standing().size() <= (1 if p.alive() else 0)
		"small": return z != null and not z.heavy
		"elite": return z != null and z.heavy
		"big": return z != null and z.big
		"head": return h != null and h.head
		"last_round": return h != null and h.last_round and Guns.mag(h.weapon) >= 5
		"empty": return ctx.get("empty", false)
		"full": return z != null and (h.hp_before if h != null and h.bits >= 0 else z.hp) >= z.max_hp
		"new_target": return z != null and int(p.mem.get("hk_last", 0)) != z.id
		"near": return z != null and z.pos.distance_to(p.pos) <= n
		"above": return z != null and p.pos.y - z.pos.y >= n
		"spent": return float(ctx.get("spent", ctx.get("n", 0.0))) >= n
		"fell": return float(ctx.get("drop", ctx.get("n", 0.0))) >= n
		"bodies": return float(h.bodies if h != null else ctx.get("n", 0)) >= n
		"zombie_within": return not sim.near(p.pos + Vector3.UP * 0.8, n).is_empty()
		"near_downed": return _friend_down(sim, p, ctx.get("pos", p.pos))
		"me_on": return _me_on(sim, p, word)
		"on_friend_surface": return z != null and _on_friends(sim, p, z.pos)
		"on_surface": return z != null and sim.surfaces != null and not (sim.surfaces.call("at", z.pos) as Array).is_empty()
		"buffed": return Buffs.running(p, ctx.get("row", {}).get("source", ""), word)
	return had(sim, z, h, what)

## Did it have this status before the hit? Without a hit: does it have it now?
static func had(sim: Sim, z: Zom, h: Hit, id: String) -> bool:
	var d: Dictionary = Data.row("statuses", id)
	if z == null or d.is_empty():
		return false
	return (h.bits if h != null and h.bits >= 0 else z.status_bits) & (1 << int(d["bit"])) != 0

## sim/abilities.gd sets p.mem["ball"] while somebody rolls in the hamster ball.
static func in_ball(p: SimPlayer) -> bool:
	return p.mem.get("ball", false)

static func _friend_down(sim: Sim, p: SimPlayer, at: Vector3) -> bool:
	for q: SimPlayer in sim.active():
		if q != p and q.down and q.pos.distance_to(at) <= 3.0:
			return true
	return false

## Anybody's patch will do, but only my own fire.
static func _me_on(sim: Sim, p: SimPlayer, kind: String) -> bool:
	if sim.surfaces == null:
		return false
	for s: SurfacePatch in sim.surfaces.call("at", p.pos):
		if s.kind == kind and (kind != "fire" or s.by == p):
			return true
	return false

static func _on_friends(sim: Sim, p: SimPlayer, at: Vector3) -> bool:
	if sim.surfaces == null:
		return false
	for s: SurfacePatch in sim.surfaces.call("at", at):
		if s.by != null and s.by != p:
			return true
	return false

# ---- numbers everybody shares ----
static func flat_dir(from: Vector3, to: Vector3) -> Vector3:
	var d := Vector3(to.x - from.x, 0.0, to.z - from.z)
	return d.normalized() if d.length_squared() > 0.0001 else Vector3.ZERO

## RH: health of a walker this round, times the difficulty curve effect_power (1 up to round 20). Everything without a gun behind it does `k` times this.
static func rh(sim: Sim) -> float:
	return sim.rh()

## The same rule for the tables that hold plain damage numbers (surfaces, reactions): 550 = 1 RH.
static func round_growth(sim: Sim) -> float:
	return rh(sim) / 550.0

## A hit worth k walker healths: `damage` bonuses count once, tier and wash never, a big one loses at most `boss` of its full health.
static func hit_k(sim: Sim, z: Zom, p: SimPlayer, k: float, tags: PackedStringArray, boss: float = 0.01, how: String = "power") -> Hit:
	var h: Hit = Hit.make(z, p, rh(sim) * k, tags, how)
	h.no_tier = true
	h.boss_cap = boss
	return h

# ---- hits: called by sim/damage.gd and the module loop ----
static func _ctx(h: Hit) -> Dictionary:
	return {"h": h, "z": h.z, "pos": h.z.pos, "dir": h.dir, "tags": h.tags, "before": h.bits, "overkill": h.over}

## Damage over time and patches fire `kill`, but never `pre` or `hit`.
static func _direct(h: Hit) -> bool:
	return h.p != null and not h.linked and not h.tags.has("dot") and not h.tags.has("surface")

static func pre(sim: Sim, h: Hit) -> void:
	if not _direct(h):
		return
	if heard(h.p, "pre", h.weapon.get("id", "")):
		fire(sim, "pre", h.p, _ctx(h))
	if h.has_tag("gun"):
		h.p.mem["hk_heads"] = int(h.p.mem.get("hk_heads", 0)) + 1 if h.head else 0
		h.p.mem["hk_open"] = false

func on_hurt(h: Hit, _dealt: float) -> void:
	_landed(h)

func _landed(h: Hit) -> void:
	if not _direct(h):
		return
	if h.has_tag("gun"):
		_remember(h.p, h.z.id)
	if heard(h.p, "hit", h.weapon.get("id", "")):
		fire(sim, "hit", h.p, _ctx(h))
	h.p.mem["hk_last"] = h.z.id

func _remember(p: SimPlayer, id: int) -> void:
	var list: Array = p.mem.get_or_add("hk_targets", [])
	list.erase(id)
	list.append(id)
	if list.size() > TARGETS:
		list.pop_front()

func on_kill(z: Zom, p: SimPlayer, h: Hit) -> void:
	if p == null or h.how == "nuke":
		return
	if h.bits < 0:
		h.bits = z.status_bits
	if p.counts.has("kill"):
		Quests.heard(sim, "kill", p, _ctx(h))
	if h.linked:
		return
	_landed(h)
	if heard(p, "kill", h.weapon.get("id", "")):
		fire(sim, "kill", p, _ctx(h))
	if h.cast is Dictionary:
		h.cast["kills"] = int(h.cast.get("kills", 0)) + 1
		if heard(p, "multikill"):
			fire(sim, "multikill", p, {"pos": z.pos, "tags": h.tags, "cast": h.cast, "n": h.cast["kills"], "one_by_one": true})
	for q: SimPlayer in sim.standing():
		if q != p and heard(q, "friend_kill"):
			fire(sim, "friend_kill", q, {"z": z, "pos": z.pos, "who": p, "tags": h.tags})

# ---- shots: called by sim/combat.gd and the special weapons ----
## The trigger was pulled. more: extra context (the card that was drawn).
static func shot(sim: Sim, p: SimPlayer, w: Dictionary, more: Dictionary = {}) -> void:
	var fired: Dictionary = p.mem.get_or_add("hk_fired", {})
	fired[w["id"]] = int(fired.get(w["id"], 0)) + 1
	if p.mem.get("hk_open", false) and Guns.def(w["id"]).get("kind", "") == "hitscan": # the shot before this one hit nobody
		p.mem["hk_heads"] = 0
		Buffs.use(sim, p, "shot", w["id"])
	p.mem["hk_open"] = true
	if heard(p, "shot", w["id"]):
		fire(sim, "shot", p, {"pos": p.pos, "dir": aim(p), "weapon": w, "tags": Guns.tags(w), "n": fired[w["id"]]}.merged(more))

## All hits of one shot are in.
static func shot_done(sim: Sim, p: SimPlayer, w: Dictionary, tags: PackedStringArray, bodies: int) -> void:
	p.mem["hk_open"] = false
	if heard(p, "shot_done", w["id"]):
		fire(sim, "shot_done", p, {"pos": p.pos, "weapon": w, "tags": tags, "n": bodies})
	if not p.buffs.is_empty():
		Buffs.use(sim, p, "shot", w["id"])

static func aim(p: SimPlayer) -> Vector3:
	var c: float = cos(p.pitch)
	return Vector3(-sin(p.yaw) * c, sin(p.pitch), -cos(p.yaw) * c)

# ---- every tick ----
func tick(_dt: float) -> void:
	sim.hook_depth = 0 # a script error inside an action must not silence everything that follows
	_power_ups()
	for p: SimPlayer in sim.active():
		if not p.buffs.is_empty():
			Buffs.tick(sim, p)
	for p: SimPlayer in sim.standing():
		if p.vel.length_squared() > 0.09:
			p.moved_t = sim.now
		if p.flags & int(E.F["SLIDE"]) != 0 and p.was_flags & int(E.F["SLIDE"]) == 0:
			fire(sim, "slide", p, {"pos": p.pos})
		p.was_flags = p.flags
		var w: Dictionary = p.weapon()
		if heard(p, "tick", w.get("id", "")):
			fire(sim, "tick", p, {"pos": p.pos, "weapon": w})
		if (p.flags & BUMPING != 0 or in_ball(p)) and heard(p, "bump"):
			_bump(p)

func _bump(p: SimPlayer) -> void:
	for z: Zom in sim.near(p.pos + Vector3.UP * 0.8, 0.8):
		if not z.outside() and z.state != E.ZS.SPAWN and sim.now > float(z.data.get("bump_t", 0.0)):
			z.data["bump_t"] = sim.now + 1.0
			fire(sim, "bump", p, {"z": z, "pos": z.pos, "dir": flat_dir(p.pos, z.pos)})

## Team power-ups with effects are a source for everybody while they run.
func _power_ups() -> void:
	var on: String = " ".join(running_powers(sim))
	if on != _powers:
		_powers = on
		for p: SimPlayer in sim.players.values():
			sim.refresh_stats(p)

static func running_powers(sim: Sim) -> Array[String]:
	var out: Array[String] = []
	for kind: String in sim.fx_end:
		if sim.fx_on(kind) and not (Data.row("powerups", kind).get("effects", []) as Array).is_empty():
			out.append("power:" + kind)
	return out

func effect_sources(_p: SimPlayer) -> Array[String]:
	return running_powers(sim)

# ---- what the clients report ----
func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if m["t"] != "did":
		return false
	var k: Variant = m.get("k")
	if not k is String or not TOLD.has(k) or p.down or not sim.bucket(p, "did_" + k, TOLD[k], 4.0):
		return true
	var n: float = float(m["n"]) if (m.get("n") is int or m.get("n") is float) and is_finite(m["n"]) else 0.0
	match k:
		"reload": _reload(p, p.owned(m["w"], sim.now) if m.get("w") is String else p.weapon(), n, m.get("empty", false) == true)
		"land":
			if sim.now > float(p.cds.get("landed", -1.0)): # several parts of the client may notice the same landing
				p.cds["landed"] = sim.now + 0.15
				n = clampf(n, 0.0, 60.0)
				fire(sim, "land", p, {"pos": p.pos, "n": n, "drop": n})
		"stomp": _stomp(p, m.get("id"))
	return true

func _reload(p: SimPlayer, w: Dictionary, n: float, empty: bool) -> void:
	if w.is_empty():
		return
	var spent: float = clampf(n, 0.0, Guns.mag(w) * 3.0)
	var targets: Array = p.mem.get("hk_targets", [])
	p.mem["hk_targets"] = []
	(p.mem.get_or_add("hk_fired", {}) as Dictionary).erase(w["id"])
	fire(sim, "reload", p, {"pos": p.pos, "weapon": w, "tags": Guns.tags(w), "n": spent, "spent": spent, "empty": empty, "mag_targets": targets})

## Falling onto somebody small. The client says who, the sim checks place and speed.
func _stomp(p: SimPlayer, id: Variant) -> void:
	var z: Zom = sim.zombies.get(id) if id is int else null
	if z == null or z.heavy or z.outside() or Vector2(z.pos.x - p.pos.x, z.pos.z - p.pos.z).length() > STOMP_REACH or absf(p.pos.y - z.pos.y) > STOMP_REACH + z.height:
		return
	if p.vel.y > -1.0 and not p.airborne():
		return
	fire(sim, "stomp", p, {"z": z, "pos": z.pos, "dir": Vector3.DOWN})

# ---- the rest of the game ----
func on_down(p: SimPlayer) -> void:
	fire(sim, "down", p, {"pos": p.pos})

func on_revive(p: SimPlayer, by: SimPlayer) -> void:
	fire(sim, "revived", p, {"pos": p.pos, "who": by if by != p else null})
	if by != null and by != p:
		fire(sim, "revive", by, {"pos": p.pos, "who": p})

func on_round_start(n: int) -> void:
	for p: SimPlayer in sim.active():
		fire(sim, "round_start", p, {"pos": p.pos, "n": n})

func on_round_end(n: int) -> void:
	for p: SimPlayer in sim.active():
		fire(sim, "round_end", p, {"pos": p.pos, "n": n})

## A source that arrives in the middle of a round starts its `round_start` hooks now, not next round.
static func catch_up(sim: Sim, p: SimPlayer, source: String) -> void:
	if float(sim.G["inter"]) <= 0.0 and int(sim.G["round"]) > 0 and p.alive() and p.stats.hooks.has("round_start"):
		_run_list(sim, p.stats.hooks["round_start"], p, {"pos": p.pos, "n": int(sim.G["round"])}, source)

func on_event(k: String, data: Dictionary) -> void:
	match k:
		"dmg":
			var p: SimPlayer = sim.players.get(data["pid"])
			if p != null and heard(p, "hurt"):
				fire(sim, "hurt", p, {"pos": p.pos, "from": data["from"], "z": _who_did(data["from"]), "n": data["amt"]})
		"buy", "powerup", "board", "picked":
			var p: SimPlayer = sim.players.get(data.get("pid", data.get("by", 0)))
			if p != null and heard(p, k):
				fire(sim, k, p, {"pos": p.pos, "what": data.get("what", data.get("kind", data.get("id", "")))})
		"pts":
			if data["why"] == "spend":
				var p: SimPlayer = sim.players.get(data["pid"])
				if p != null:
					Buffs.use(sim, p, "price")

func _who_did(from: Vector3) -> Zom:
	var best: Zom = null
	for z: Zom in sim.near(from + Vector3.UP * 0.5, 0.5):
		if best == null or z.pos.distance_squared_to(from) < best.pos.distance_squared_to(from):
			best = z
	return best

func reset(_phase: String) -> void:
	_powers = ""
	sim.hook_depth = 0

func player_row(p: SimPlayer, row: Dictionary) -> void:
	if not p.buffs.is_empty():
		row["buffs"] = Buffs.rows(sim, p)
	var prices: Dictionary = p.prices()
	if not prices.is_empty():
		row["price"] = prices
