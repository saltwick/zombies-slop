extends SimModule
## Plays are committed synchronously. Only a queued arrival (occupied sky) waits.
const Deck := preload("res://sim/deck.gd")
var held: Dictionary[SimPlayer, Deck] = {}
var floor_decks: Dictionary[int, Deck] = {}
var monitors: Array = []
var pend: Array = []     # cards held up, waiting to happen
var mats: Array = []
var moths: Array = []
var kettles: Array = []
var bunnies: Array = []
var pals: Array = []
var garys: Array = []
var shots: Array = []    # kettle spit on its way
var wake: Array = []     # second opinions waiting for a body
var rents: Array = []
var bunny_report: float = 0.0
var pal_report: float = 0.0
var pops: Array = []     # [[bunny id, pos]] of this tick
var aims: Array = []     # [[bunny id, zombie id]] of this tick
var _next: int = 0

func deck_for(p: SimPlayer) -> Deck:
	return held.get(p)

func claim(p: SimPlayer, w: Dictionary, drop_id: int) -> bool:
	if held.has(p):
		return false
	var deck: Deck = floor_decks.get(drop_id)
	if deck:
		floor_decks.erase(drop_id)
		held[p] = deck
		deck.pickup(p, w)
	else: # a new prize, including a slot machine gun still on the floor
		deck = Deck.new(sim, p, w)
		held[p] = deck
		deck.refill()
	return true

func release(p: SimPlayer) -> void:
	if held.has(p):
		held[p].owner = null
		held.erase(p)

func drop(p: SimPlayer) -> void:
	var deck := deck_for(p)
	if deck:
		held.erase(p)
		deck.drop()
		if deck.floor_id >= 0:
			floor_decks[deck.floor_id] = deck

func on_player_death(p: SimPlayer) -> void:
	drop(p)

func on_round_start(_n: int) -> void:
	for p: SimPlayer in held:
		if p.glow.has("heart_cards"):
			held[p].refill()

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("t") != "card":
		return false
	if held.has(p):
		return held[p].on_message(p, m)
	return true

func bot_play(p: SimPlayer) -> void:
	if held.has(p):
		held[p].bot_play(p)

func dev(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "card":
		return false
	if not held.has(p) or (m.get("panel", false) and p.weapon().id != "cards"):
		sim.give_weapon(p, "cards")
	if held.has(p):
		held[p].stage(m)
	return true

func _tick_decks() -> void:
	if held.is_empty() and floor_decks.is_empty():
		return
	for id: int in floor_decks.keys():
		if not sim.G.drops.any(func(row: Dictionary) -> bool: return row.id == id):
			floor_decks[id].floor_id = -1
			floor_decks.erase(id)
	for p: SimPlayer in held.keys():
		if not sim.players.has(p.id):
			drop(p)
			continue
		var deck := held[p]
		var waiting := func(q: Dictionary) -> bool: return q.deck == deck
		deck.deck_tick(pend.any(waiting) or rents.any(waiting))

func rules(key: String) -> Dictionary:
	return Data.t("card_rules")[key]

static func card(id: String) -> Dictionary:
	return Data.row("cards", id)

func next_ids(n: int = 1) -> int:
	var first: int = _next + 1
	_next += n
	return first

func say(a: String, data: Dictionary = {}) -> void:
	data["a"] = a
	sim.ev("cfx", data)

## Whoever left or died takes their cards along.
static func here(p: SimPlayer) -> bool:
	return p.online and not p.dead

func reset(_phase: String) -> void:
	held.clear()
	floor_decks.clear()
	_clear()

func _clear() -> void:
	for m: Dictionary in monitors:
		m.end = 0.0
	for list: Array in [monitors, pend, mats, moths, kettles, bunnies, pals, garys, shots, wake, pops, aims]:
		list.clear()
	rents.clear()
	pal_report = 0.0

## Everything summoned goes away (a boss scene, a change of place). Pinned zombies are let go.
func end_all() -> void:
	var ids: Array = []
	for s: Dictionary in mats + moths + kettles + pals + monitors + bunnies + garys:
		ids.append(s["id"])
	_clear()
	say("clear", {"ids": ids})
	if sim.status != null and sim.status.has_method("remove"):
		for z: Zom in sim.zombies.values():
			z.data.erase("clamp_end")
			if z.status.has("pinned"):
				sim.status.call("remove", z, "pinned")

# One bunny pack has many bodies. A fused pair has two behaviours and one identity.
func creatures(p: SimPlayer, small: bool) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for list: Array in ([monitors, pals, bunnies] if small else [moths, kettles, garys, monitors, pals, bunnies]):
		for s: Dictionary in list:
			if s.p != p or s.end <= sim.now or s.has("hidden") or (small and s.has("wear")):
				continue
			var key: int = s.get("pack", s.id)
			if not seen.has(key):
				seen[key] = true
				out.append(s)
	return out

func readiness(p: SimPlayer) -> int:
	return int(creatures(p, true).size() >= 2) | (int(creatures(p, false).size() >= 2) << 1)

func can_recover(p: SimPlayer) -> bool:
	return wake.any(func(q: Dictionary) -> bool: return q.p == p) or pend.any(func(q: Dictionary) -> bool: return q.p == p)

func _sacrifice(p: SimPlayer) -> Vector3:
	var pair: Array = creatures(p, true).slice(0, 2)
	var ids: Array = []
	var center := Vector3.ZERO
	for s: Dictionary in pair:
		center += s.pos * 0.5
		if s.ty == "bunny":
			for b: Dictionary in bunnies.duplicate():
				if b.pack == s.pack:
					ids.append(b.id)
					bunnies.erase(b)
		else:
			s.end = 0.0
			monitors.erase(s)
			pals.erase(s)
			ids.append(s.id)
	say("end", {"ids": ids, "eat": center})
	return center

func _fuse(p: SimPlayer) -> void:
	var pair: Array = creatures(p, false)
	if pair.size() < 2:
		return
	var a: Dictionary = pair[0]
	var b: Dictionary = pair[1]
	if a.ty == "moth":
		for s: Dictionary in pair:
			if s.ty == "kettle":
				b = s
				break
	var end: float = sim.now + (maxf(a.end, b.end) - sim.now) * float(card("fusion").duration_mul)
	var ids: Array = []
	var keep: Array = []
	for s: Dictionary in [a, b]:
		var group: Array = [s]
		if s.ty == "bunny":
			group = bunnies.filter(func(o: Dictionary) -> bool: return o.pack == s.pack)
		for body: Dictionary in group:
			body.end = end
			if body.ty == "bunny":
				body.look = end - float(card("bunny").life)
			if s.id == b.id:
				body.hidden = a.id
				ids.append(body.id)
			else:
				body.wear = b.ty
				keep.append(body.id)
	a.wear = b.ty
	say("fuse", {"id": a.id, "ty": a.ty, "wear": b.ty, "keep": keep, "ids": ids, "s": end - sim.now, "pid": p.id})

func _monitor(p: SimPlayer, pap: bool) -> void:
	var c: Dictionary = card("monitor")
	var at: Vector3 = aim(p, float(c.range)).pos
	var m: Dictionary = {"ty": "monitor", "id": next_ids(), "p": p, "pap": pap, "pos": at, "node": sim.grid.node_at(at),
		"r": c.radius, "hits": int(c.hits2 if pap else c.hits), "end": sim.now + float(c.dur2 if pap else c.dur)}
	monitors.append(m)
	sim.decoys.append(m)
	say("sum", CardSummons.sum_row(m, sim.now))

# Last after status, instant kill and boss scaling. The total follows the boss, even through a handoff.
func on_hit(h: Hit) -> void:
	if h.how != "card" or not h.z.big:
		return
	var z: Zom = h.z
	var paid: float = h.card_budget.get(z.id, 0.0)
	h.amount = clampf(h.amount, 0.0, minf(h.boss_cap * z.max_hp, maxf(0.0, z.max_hp * float(rules("deck").boss_limit) - paid)))
	h.card_budget[z.id] = paid + h.amount

# ---- shared by every card ----
func zombie_hp() -> float:
	return sim.rh()

## Damage in shares of a zombie's life. Big ones never lose more than `boss` of their bar per hit, brutes only feel a scratch.
## share: the big one takes it in full instead of soaking it. True = it died.
func strike(z: Zom, p: SimPlayer, id: String, pow_: float = 1.0, dir: Vector3 = Vector3.ZERO, tags: PackedStringArray = ["card"], share: bool = false, source: Deck = null) -> bool:
	if source == null:
		source = deck_for(p)
	if source == null:
		return false
	var gun: Dictionary = source.gun
	var c: Dictionary = card(id)
	var deck: Dictionary = rules("deck")
	var base: float = zombie_hp()
	var k: float = float(c["k"])
	var dmg: float
	if z.big:
		dmg = minf(z.max_hp * float(c["boss"]), base * k * float(deck["boss_k_mult"])) * pow_
	elif z.ty == "brute":
		dmg = base * minf(k, float(deck["brute_k_max"])) * float(deck["brute_share"]) * pow_
	else:
		dmg = base * (float(c["k2"]) if gun.get("pap", false) and c.has("k2") else k) * pow_
	var h: Hit = Hit.make(z, p, dmg, tags.duplicate(), "card")
	h.card_budget = source.boss_paid
	h.boss_cap = float(c["boss"])
	h.tags.append("special")
	if share:
		h.tags.append("share")
	h.dir = dir
	# A second deck with the same weapon ID must not lend its mods to old effects.
	if source.owner == p:
		h.weapon = gun
	for tag: String in Guns.tags(gun):
		if not h.tags.has(tag):
			h.tags.append(tag)
	h.no_tier = true

	return sim.hit(h)

## Nothing solid between a point and the middle of the body.
func sees(from: Vector3, z: Zom) -> bool:
	var v: Vector3 = z.chest() - from
	var d: float = v.length()
	return d < 0.3 or sim.grid.ray(from, v / d, d) >= d - 0.15

## Splash, never through walls.
func blast(p: SimPlayer, id: String, at: Vector3, r: float, tags: PackedStringArray = ["card", "explosive"], source: Deck = null) -> int:
	var n: int = 0
	var c: Dictionary = rules("blast")
	for z: Zom in sim.near(at, r * 1.5 + 1.0):
		if z.gone:
			continue
		var v := Vector3(z.pos.x - at.x, 0.0, z.pos.z - at.z)
		var h: float = v.length()
		if h > r + z.radius or at.y < z.pos.y - r or at.y > z.pos.y + z.height + r or not sees(at, z):
			continue
		n += 1
		var dir: Vector3 = v.normalized()
		if not strike(z, p, id, 1.0, dir, tags, false, source) and z.ty != "brute" and z.climb.is_empty():
			sim.shove(z, dir, float(c["knock"]), float(c["knock_time"]))
	return n

static func eye(p: SimPlayer) -> Vector3:
	return p.pos + Vector3(0.0, 0.7 if p.down else float(Data.t("player")["eye"]), 0.0)

static func look(p: SimPlayer) -> Vector3:
	var c: float = cos(p.pitch)
	return Vector3(-sin(p.yaw) * c, sin(p.pitch), -cos(p.yaw) * c)

## Where the player points: the first zombie near the line, else the wall or floor. Always a spot they can see.
## {pos: on the floor, dir, d: metres}
func aim(p: SimPlayer, reach: float) -> Dictionary:
	var o: Vector3 = eye(p)
	var dir: Vector3 = look(p)
	var d: float = maxf(0.0, sim.grid.ray(o, dir, reach) - 0.3)
	var at: Zom = null
	for z: Zom in sim.zombies.values():
		var v: Vector3 = z.chest() - o
		var t: float = v.dot(dir)
		if t < 0.5 or t > d or (v - dir * t).length() > z.radius + 1.0:
			continue
		d = t
		at = z
	var x: float = o.x + dir.x * d
	var z_: float = o.z + dir.z * d
	var y: float = o.y + dir.y * d
	if at != null and not at.outside():
		x = at.pos.x
		z_ = at.pos.z
		y = at.pos.y + 1.0
	for i: int in 40: # out of the wall, towards the player
		if sim.grid.node_at(Vector3(x, y, z_)) >= 0:
			break
		x += (o.x - x) * 0.08
		z_ += (o.z - z_) * 0.08
		y = maxf(y, p.pos.y)
	return {"pos": Vector3(x, sim.grid.floor_at(Vector3(x, y, z_)), z_), "dir": dir, "d": d}

## Closest zombie in plain sight. Sorted first: the ray is the expensive part.
func nearest(from: Vector3, reach: float, ok: Callable = Callable()) -> Zom:
	var list: Array = []
	for z: Zom in sim.zombies.values():
		var d: float = z.chest().distance_to(from)
		if d < reach and z.state != E.ZS.SPAWN and (not ok.is_valid() or ok.call(z)):
			list.append([d, z])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i: int in mini(list.size(), 6):
		if sees(from, list[i][1]):
			return list[i][1]
	return null

# ---- the cards ----
func play(q: Dictionary) -> void:
	var p: SimPlayer = q["p"]
	var pap: bool = q["pap"]
	var id: String = q["c"]
	var c: Dictionary = card(id)
	var who: Dictionary = {"pid": p.id, "pap": pap}
	if c.kind == "big" and q.get("paid", false):
		who["origin"] = _sacrifice(p)
		q.paid = false
	match id:
		"monitor":
			_monitor(p, pap)
		"fusion":
			_fuse(p)
		"bunny":
			CardSummons.bunny(self, p, pap, who)
		"mat", "clamp":
			CardSummons.mat(self, p, pap, who, id)
		"nurse":
			_nurse(p, pap, who)
		"bill":
			_bill(p, pap, who)
		"moth", "kettle":
			CardSummons.summon(self, id, p, pap, who)
		"gary":
			CardSummons.gary(self, q, who)
		"rent":
			CardSummons.rent_start(self, q, who)
		_:
			push_warning("no such card: " + id)

func clamp_trap(p: SimPlayer, pap: bool, who: Dictionary, at: Vector3) -> void:
	var c: Dictionary = card("clamp")
	var r: Dictionary = rules("clamp")
	var rad: float = float(c["radius2" if pap else "radius"])
	var dur: float = float(c["dur2" if pap else "dur"])
	var ids: Array = []
	for z: Zom in sim.zombies.values():
		if z.ty == "heart" or Vector2(z.pos.x - at.x, z.pos.z - at.z).length() > rad + z.radius or absf(z.pos.y - at.y) > float(r["dy"]):
			continue
		if not sees(at + Vector3(0.0, 1.2, 0.0), z) or sim.status == null:
			continue
		var secs: float = dur * float(r["big"] if z.big else r["brute"] if z.ty == "brute" else 1.0)
		if z.big: # too big to pin: it only drags its feet
			sim.status.call("add", z, "chilled", secs, 1.0, p)
		else:
			sim.status.call("add", z, "pinned", secs, 1.0, p)
			z.atk = {}
			z.knock_t = 0.0
		z.data["clamp_end"] = sim.now + secs
		ids.append([z.id, snappedf(secs, 0.01)])
	say("clamp", who.merged({"pos": at, "r": rad, "ids": ids}))

func _nurse(p: SimPlayer, pap: bool, who: Dictionary) -> void:
	var best: SimPlayer = null
	var bd: float = INF
	for q: SimPlayer in sim.active():
		if q != p and q.down and not q.dead:
			var d: float = Vector2(q.pos.x - p.pos.x, q.pos.z - p.pos.z).length()
			if d < bd:
				bd = d
				best = q
	if best != null:
		sim.get_up(best, p)
		p.revives += 1
		sim.points(p, int(Data.row("economy", "points")["revive"]), "revive")
		say("heal", who.merged({"q": best.id}))
		return
	wake = wake.filter(func(w: Dictionary) -> bool: return w["p"] != p)
	wake.append({"deck": deck_for(p), "p": p, "pap": pap, "n": 2 if pap else 1, "end": sim.now + float(card("nurse")["wait"])})
	say("ready", who)

## Straight down through the roof.
func _bill(p: SimPlayer, pap: bool, who: Dictionary) -> void:
	var c: Dictionary = card("bill")
	var at: Vector3 = aim(p, float(c["range"]))["pos"]
	var list: Array = []
	for z: Zom in sim.zombies.values():
		var d: float = Vector2(z.pos.x - at.x, z.pos.z - at.z).length() + absf(z.pos.y - at.y)
		if d < float(c["radius"]) and z.state != E.ZS.SPAWN:
			list.append([d, z])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var pts: Array = []
	var surfaces: SimModule = sim.module("surfaces")
	for i: int in mini(list.size(), int(c["n2" if pap else "n"])):
		var z: Zom = list[i][1]
		pts.append(z.pos)
		if surfaces != null:
			surfaces.call("touch", z.pos, float(rules("bill")["touch_r"]), "shock", p)
		strike(z, p, "bill", 1.0, Vector3.ZERO, ["card", "shock"])
	say("bill", who.merged({"pos": at, "pts": pts}))

# ---- once per tick ----
func tick(dt: float) -> void:
	var now: float = sim.now
	if not pend.is_empty():
		var due: Array = pend.filter(func(q: Dictionary) -> bool: return now >= float(q["at"]))
		if not due.is_empty():
			pend = pend.filter(func(q: Dictionary) -> bool: return now < float(q["at"]))
			for q: Dictionary in due:
				if here(q["p"]):
					play(q)
	CardSummons.tick(self, dt)
	_tick_decks()

## Somebody died near a player who is waiting for a second opinion.
func on_kill(z: Zom, _p: SimPlayer, _h: Hit) -> void:
	if not wake.is_empty():
		CardSummons.get_up(self, z)

## Somebody joined halfway: the mats and summons that are out.
func join_events(p: SimPlayer) -> Array:
	var events: Array = []
	if held.has(p):
		events.append(held[p].state().merged({"k": "deck"}))
	# The Landlord pins too, and a clamp only chills the big ones.
	var clamps: Array = []
	for z: Zom in sim.bodies():
		var left: float = float(z.data.get("clamp_end", 0.0)) - sim.now
		if left > 0.0:
			clamps.append([z.id, left])
	if not clamps.is_empty():
		events.append({"k": "cfx", "a": "clamp", "ids": clamps})
	var sums: Array = []
	for s: Dictionary in moths + kettles + pals + monitors:
		if not s.has("hidden"):
			sums.append(CardSummons.sum_row(s, sim.now))
	if not sums.is_empty() or not mats.is_empty():
		events.append({"k": "cfx", "a": "now", "mats": mats.map(CardSummons.mat_row), "sums": sums})
	for b: Dictionary in bunnies:
		if not b.has("hidden"):
			events.append({"k": "cfx", "a": "bun", "pid": b.p.id, "id": b.id, "n": 1, "pos": b.pos, "life": b.end - sim.now, "goal": b.t, "wear": b.get("wear", "")})
	for g: Dictionary in garys:
		if not g.has("hidden"):
			events.append(CardSummons.gary_row(self, g).merged({"k": "cfx", "a": "gary"}))
	for rent: Dictionary in rents:
		if not rent.done:
			events.append(rent.event.merged({"k": "cfx", "a": "rent", "wait": rent.at - sim.now}, true))
	return events
