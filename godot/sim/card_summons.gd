class_name CardSummons
extends RefCounted
## The cards that stay around: welcome mats, dust bunnies, the moth and the kettle, the second opinions that walk,
## Gary with his hose and the Landlord. State lives in sim/cards.gd (d), this is only what happens to it.

static func mat_row(t: Dictionary) -> Dictionary:
	return {"id": t["id"], "pid": (t["p"] as SimPlayer).id, "pos": t["pos"], "yaw": t["yaw"], "pap": t.pap, "trap": t.trap}

static func sum_row(s: Dictionary, now: float) -> Dictionary:
	var row: Dictionary = {"id": s["id"], "ty": s["ty"], "pid": (s["p"] as SimPlayer).id, "pap": s["pap"], "s": snappedf(float(s["end"]) - now, 0.01)}
	if s.has("wear"):
		row["wear"] = s.wear
	if s.has("pos"):
		row["pos"] = s["pos"]
	return row

static func _floor(d: SimModule, at: Vector3) -> float:
	return d.sim.grid.floor_at(at)

# ---- dust bunnies ----
static func bunny(d: SimModule, p: SimPlayer, pap: bool, who: Dictionary) -> void:
	var c: Dictionary = d.card("bunny")
	var r: Dictionary = d.rules("bunny")
	var a: Dictionary = d.aim(p, float(r["aim"]))
	var n: int = int(c["n2" if pap else "n"])
	var id: int = d.next_ids(n)
	var follow: float = c.follow2 if pap else c.follow
	while not d.bunnies.is_empty() and d.bunnies.size() + n > int(d.rules("limit")["bunnies"]):
		_pop(d, d.bunnies.pop_front())
	var out: float = minf(float(r["spawn"]), a["d"])
	var at := Vector3(p.pos.x + a["dir"].x * out, p.pos.y, p.pos.z + a["dir"].z * out)
	at.y = _floor(d, at)
	for i: int in n:
		var ang: float = p.yaw + (i - (n - 1) / 2.0) * float(r["fan"])
		d.bunnies.append({"deck": d.deck_for(p), "id": id + i, "p": p, "ty": "bunny", "pack": id, "angle": i * TAU / n, "pos": at, "vx": -sin(ang), "vz": -cos(ang), "t": -1, "look": d.sim.now + follow + float(r["look"]) + i * float(r["look_step"]),
			"end": d.sim.now + follow + float(c["life"]) + i * float(r["life_step"]), "born": d.sim.now, "bad": 0.0})
	d.say("bun", who.merged({"id": id, "n": n, "life": follow + float(c.life), "pos": at, "yaw": p.yaw}))

static func _pop(d: SimModule, b: Dictionary) -> void:
	var at: Vector3 = b["pos"]
	d.pops.append([b["id"], at + Vector3(0.0, 0.3, 0.0)])
	d.blast(b["p"], "bunny", at + Vector3(0.0, 0.5, 0.0), float(d.card("bunny")["radius"]), ["card", "explosive"], b.deck)

## Straight ahead if there is room. false = a wall.
static func _hop(d: SimModule, b: Dictionary, step: float) -> bool:
	var pos: Vector3 = b["pos"]
	var to := Vector3(pos.x + float(b["vx"]) * step, pos.y, pos.z + float(b["vz"]) * step)
	if d.sim.nav != null and not d.sim.nav.clear(pos, to, float(d.rules("bunny")["clear_r"])):
		return false
	to.y = _floor(d, to)
	b["pos"] = to
	return true

static func _bunnies(d: SimModule, dt: float) -> void:
	var r: Dictionary = d.rules("bunny")
	var now: float = d.sim.now
	var keep: Array = []
	for b: Dictionary in d.bunnies:
		if not d.here(b["p"]):
			d.pops.append([b["id"], b["pos"] + Vector3(0.0, 0.3, 0.0)])
			continue
		if now < float(b.look) and b.t == -1 and now < float(b.end) - float(d.card("bunny").life):
			var a: float = b.angle + now * 0.85
			var towards: Vector3 = b.p.pos + Vector3(cos(a), 0, sin(a)) * 1.5 - b.pos
			towards.y = 0.0
			var dir: Vector3 = towards.normalized()
			b.vx = dir.x
			b.vz = dir.z
			_hop(d, b, minf(towards.length(), float(r.speed) * dt))
			keep.append(b)
			continue
		var t: Zom = d.sim.zombies.get(b["t"])
		if t == null and now >= float(b["look"]):
			b["look"] = now + float(r["retarget"])
			var from: Vector3 = b["pos"] + Vector3(0.0, 0.6, 0.0)
			var free: Callable = func(z: Zom) -> bool: return not z.outside() and not d.bunnies.any(func(o: Dictionary) -> bool: return o != b and o["t"] == z.id)
			t = d.nearest(from, float(r["seek"]), free)
			if t == null:
				t = d.nearest(from, float(r["seek"]))
			b["t"] = t.id if t != null else -1
			if t != null:
				d.aims.append([b["id"], t.id])
		var boom: bool = now > float(b["end"])
		if t != null:
			var to: Vector3 = t.pos - (b["pos"] as Vector3)
			to.y = 0.0
			var dist: float = maxf(0.01, to.length())
			b["vx"] = to.x / dist
			b["vz"] = to.z / dist
			if dist < t.radius + float(r["touch"]):
				boom = true
			elif not _hop(d, b, minf(dist, float(r["speed"]) * dt)):
				b["bad"] = float(b["bad"]) + dt
				if float(b["bad"]) > float(r["stuck"]):
					boom = true
		elif now - float(b["born"]) < float(r["idle_for"]) and not _hop(d, b, float(r["idle_speed"]) * dt):
			b["born"] = -9.0
		if boom:
			_pop(d, b)
		else:
			keep.append(b)
	d.bunnies = keep
	if d.sim.now >= d.bunny_report:
		d.bunny_report = d.sim.now + 0.15
		var rows: Array = []
		for b: Dictionary in keep:
			if not b.has("hidden"):
				rows.append([b.id, b.pos])
		d.say("hops", {"l": rows})

# ---- welcome mats ----
static func mat(d: SimModule, p: SimPlayer, pap: bool, who: Dictionary, trap: String) -> void:
	var c: Dictionary = d.card(trap)
	var at: Vector3 = d.aim(p, float(c["range"]))["pos"]
	var mine: Array = d.mats.filter(func(t: Dictionary) -> bool: return t["p"] == p and t.trap == trap)
	if mine.size() >= int(c["max"]):
		_roll_up(d, [mine[0]])
	if d.mats.size() >= int(d.rules("limit")["mats"]):
		_roll_up(d, [d.mats[0]])
	var t: Dictionary = {"deck": d.deck_for(p), "id": d.next_ids(), "trap": trap, "p": p, "pap": pap, "pos": at, "yaw": p.yaw, "on": d.sim.now + float(c["arm"]), "end": d.sim.now + float(c["life"])}
	d.mats.append(t)
	d.say("mat", mat_row(t).merged(who))

static func _roll_up(d: SimModule, list: Array) -> void:
	if list.is_empty():
		return
	var ids: Array = []
	for t: Dictionary in list:
		ids.append(t["id"])
		d.mats.erase(t)
	d.say("end", {"ids": ids})

static func _mats(d: SimModule) -> void:
	var r: Dictionary = d.rules("mat")
	var now: float = d.sim.now
	var gone: Array = []
	var go: Array = []
	for t: Dictionary in d.mats:
		if not d.here(t["p"]) or now > float(t["end"]):
			gone.append(t)
			continue
		if now < float(t["on"]):
			continue
		var at: Vector3 = t["pos"]
		for z: Zom in d.sim.near(at, 3.0):
			if z.state == E.ZS.SPAWN or z.outside() or absf(z.pos.y - at.y) >= float(r["dy"]):
				continue
			if Vector2(z.pos.x - at.x, z.pos.z - at.z).length() < float(r["near"]) + z.radius * 0.5:
				go.append(t)
				break
	_roll_up(d, gone)
	for t: Dictionary in go:
		d.mats.erase(t)
	for t: Dictionary in go:
		if t.trap == "clamp":
			d.say("end", {"ids": [t.id]})
			d.clamp_trap(t.p, t.pap, {"pid": t.p.id, "pap": t.pap}, t.pos)
			continue
		var c: Dictionary = d.card("mat")
		var rad: float = float(c["radius2" if t["pap"] else "radius"])
		d.say("snap", {"id": t["id"], "pid": (t["p"] as SimPlayer).id, "pos": t["pos"], "r": rad})
		d.blast(t["p"], "mat", t["pos"] + Vector3(0.0, 0.6, 0.0), rad, ["card", "explosive"], t.deck)

# ---- the moth and the kettle ----
static func summon(d: SimModule, id: String, p: SimPlayer, pap: bool, who: Dictionary) -> void:
	var list: Array = d.moths if id == "moth" else d.kettles
	var dur: float = float(d.card(id)["dur2" if pap else "dur"])
	if list.size() >= int(d.rules("limit")[id + "s"]):
		_end(d, list, list[0])
	var s: Dictionary = {"deck": d.deck_for(p), "id": d.next_ids(), "ty": id, "p": p, "pap": pap, "end": d.sim.now + dur, "next": d.sim.now + float(d.rules("sum")["first"])}
	if who.has("origin"):
		s.pos = who.origin
	list.append(s)
	d.say("sum", sum_row(s, d.sim.now))

static func _end(d: SimModule, list: Array, s: Dictionary) -> void:
	list.erase(s)
	d.say("end", {"ids": [s["id"]]})

## A summon that is ready looks for something. null = nothing to shoot, or not yet.
static func _ready_target(d: SimModule, s: Dictionary, c: Dictionary) -> Zom:
	if d.sim.now < float(s["next"]):
		return null
	var t: Zom = d.nearest(d.eye(s["p"]), float(c["range"]))
	s["next"] = d.sim.now + (float(c["every2" if s["pap"] else "every"]) if t != null else float(d.rules("sum")["idle"]))
	return t

static func _turrets(d: SimModule) -> void:
	var moth: Dictionary = d.card("moth")
	for s: Dictionary in d.moths:
		var t: Zom = _ready_target(d, s, moth)
		if t != null:
			var at: Vector3 = t.chest()
			d.say("zap", {"id": s.get("hidden", s.id), "pos": at})
			d.blast(s["p"], "moth", at, float(moth["radius"]), PackedStringArray(d.rules("moth")["tags"]), s.deck)
	var kettle: Dictionary = d.card("kettle")
	var r: Dictionary = d.rules("kettle")
	for s: Dictionary in d.kettles:
		var t: Zom = _ready_target(d, s, kettle)
		if t != null:
			var q: Dictionary = {"deck": s.deck, "p": s["p"], "pos": t.pos + Vector3(0.0, float(r["drop"]), 0.0), "at": d.sim.now + float(r["flight"])}
			d.shots.append(q)
			d.say("spit", {"id": s.get("hidden", s.id), "pos": q["pos"]})
	var later: Array = []
	var surfaces: SimModule = d.sim.module("surfaces")
	for q: Dictionary in d.shots:
		if d.sim.now < float(q["at"]):
			later.append(q)
		elif d.here(q["p"]):
			if surfaces != null:
				surfaces.call("touch", q["pos"], float(kettle["radius"]), "fire", q["p"])
			d.blast(q["p"], "kettle", q["pos"] + Vector3(0.0, float(r["splash_up"]), 0.0), float(kettle["radius"]), ["card", "explosive", "fire"], q.deck)
	d.shots = later

# ---- second opinions that walk ----
static func get_up(d: SimModule, z: Zom) -> void:
	if z.big or z.ty == "brute" or z.ty == "hound" or z.outside():
		return
	var c: Dictionary = d.card("nurse")
	for w: Dictionary in d.wake:
		var p: SimPlayer = w["p"]
		if int(w["n"]) <= 0 or not d.here(p) or Vector2(p.pos.x - z.pos.x, p.pos.z - z.pos.z).length() >= float(c["near"]) or absf(p.pos.y - z.pos.y) >= 4.0:
			continue
		w["n"] = int(w["n"]) - 1
		if d.pals.size() >= int(d.rules("limit")["pals"]):
			_end(d, d.pals, d.pals[0])
		var at: Vector3 = z.ok_pos
		at.y = _floor(d, at)
		var s: Dictionary = {"deck": w.deck, "id": d.next_ids(), "ty": "pal", "p": p, "pap": w["pap"], "pos": at, "yaw": 0.0, "t": -1, "look": 0.0, "bite": 0.0,
			"up": d.sim.now + float(d.rules("pal")["rise"]), "end": d.sim.now + float(c["dur2" if w["pap"] else "dur"])}
		d.pals.append(s)
		d.say("sum", sum_row(s, d.sim.now))
		return

static func _walk(d: SimModule, s: Dictionary, step: Vector3) -> void:
	var r: Dictionary = d.rules("pal")
	var pos: Vector3 = s["pos"]
	for move: Vector3 in [step, Vector3(step.x, 0.0, 0.0), Vector3(0.0, 0.0, step.z)]:
		var to: Vector3 = pos + move
		if not d.sim.grid.blocked(to, float(r["radius"]), float(r["height"]), 0.6):
			to.y = _floor(d, to)
			s["pos"] = to
			return

static func _pals(d: SimModule, dt: float) -> void:
	var r: Dictionary = d.rules("pal")
	var now: float = d.sim.now
	for s: Dictionary in d.pals:
		if now < float(s["up"]):
			continue
		var t: Zom = d.sim.zombies.get(s["t"])
		if now >= float(s["look"]):
			s["look"] = now + float(r["look"])
			t = d.nearest(s["pos"] + Vector3(0.0, 1.2, 0.0), float(r["seek"]), func(z: Zom) -> bool: return not z.outside())
			s["t"] = t.id if t != null else -1
		var goal: Vector3 = t.pos if t != null else (s["p"] as SimPlayer).pos
		var to: Vector3 = goal - (s["pos"] as Vector3)
		to.y = 0.0
		var dist: float = maxf(0.01, to.length())
		var stop: float = t.radius + float(r["reach"]) if t != null else float(r["stand"])
		if t == null and dist > float(r["lost"]):
			s["end"] = 0.0
			continue
		var dir: Vector3 = to / dist
		if dist > stop:
			_walk(d, s, dir * minf(dist - stop + 0.05, float(r["speed"]) * dt))
			s["yaw"] = atan2(to.x, to.z)
		elif t != null and now >= float(s["bite"]):
			s["bite"] = now + float(r["bite_pap" if s["pap"] else "bite"])
			s["yaw"] = atan2(to.x, to.z)
			d.say("bite", {"id": s["id"]})
			d.strike(t, s["p"], "nurse", 1.0, dir, ["card"], false, s.deck)
	if now >= d.pal_report:
		d.pal_report = now + float(r["report"])
		var rows: Array = []
		for s: Dictionary in d.pals:
			rows.append([s["id"], s["pos"], s["yaw"]])
		d.say("pals", {"l": rows})

# ---- Gary: a very large hippo and a garden hose ----
static func gary(d: SimModule, q: Dictionary, who: Dictionary) -> void:
	var p: SimPlayer = q["p"]
	var r: Dictionary = d.rules("gary")
	if d.garys.size() >= int(d.rules("limit")["garys"]) or d.garys.any(func(g: Dictionary) -> bool: return g["p"] == p):
		q["at"] = d.sim.now + float(r["retry"]) # wait for a free piece of sky
		d.pend.append(q)
		return
	var at: Vector3 = d.eye(p)
	var start: float = d.sim.now + float(r["delay"])
	var dur: float = d.card("gary")["dur2" if q.pap else "dur"]
	var s: Dictionary = {"deck": q.deck, "p": p, "id": d.next_ids(), "ty": "gary", "pap": q.pap, "pos": at, "yaw": p.yaw, "dir": -1.0 if d.sim.rng.randf() < 0.5 else 1.0, "at": start, "end": start + dur, "hit": {}}
	d.garys.append(s)
	d.say("gary", gary_row(d, s).merged(who))

static func gary_row(d: SimModule, s: Dictionary) -> Dictionary:
	return {"id": s.id, "pid": s.p.id, "pos": s.pos, "yaw": s.yaw, "dir": s.dir, "c": d.sim.grid.ceil_at(s.pos),
		"dur": s.end - s.at, "age": d.sim.now - s.at + float(d.rules("gary").delay), "wear": s.get("wear", "")}

## The jet runs from one side to the other.
static func _garys(d: SimModule) -> void:
	var c: Dictionary = d.card("gary")
	var r: Dictionary = d.rules("gary")
	var now: float = d.sim.now
	var keep: Array = []
	for s: Dictionary in d.garys:
		if not d.here(s["p"]):
			continue
		if now < float(s["end"]):
			keep.append(s)
		if now < float(s["at"]):
			continue
		var u: float = clampf((now - float(s["at"])) / (float(s.end) - float(s.at)), 0.0, 1.0)
		var beam: float = float(s["yaw"]) + float(s["dir"]) * (u * 2.0 - 1.0) * float(c["half"])
		var from: Vector3 = s["pos"]
		for z: Zom in d.sim.zombies.values():
			if (s["hit"] as Dictionary).has(z.id) or z.state == E.ZS.SPAWN:
				continue
			var x: float = z.pos.x - from.x
			var w: float = z.pos.z - from.z
			var dist: float = maxf(0.01, Vector2(x, w).length())
			if dist > float(c["range"]) or z.pos.y > from.y + float(r["up"]) or z.pos.y < from.y - float(r["down"]):
				continue
			var off: float = absf(wrapf(atan2(-x, -w) - beam, -PI, PI))
			if off > float(r["width"]) + (float(r["slack"]) + z.radius) / maxf(1.0, dist) or not d.sees(from, z):
				continue
			s["hit"][z.id] = true
			d.strike(z, s["p"], "gary", 1.0, Vector3(x, 0.0, w) / dist, ["card"], false, s.deck)
	d.garys = keep

# ---- the Landlord ----
static func rent_start(d: SimModule, q: Dictionary, who: Dictionary) -> void:
	var p: SimPlayer = q["p"]
	var r: Dictionary = d.rules("rent")
	var c: Dictionary = d.card("rent")
	if d.rents.any(func(v: Dictionary) -> bool: return v.p == p):
		q["at"] = d.sim.now + float(r["retry"])
		d.pend.append(q)
		return
	var o: Vector3 = d.eye(p)
	var face := Vector3(-sin(p.yaw), 0.0, -cos(p.yaw))
	var dist: float = maxf(float(r["min_dist"]), d.sim.grid.ray(o, face, float(r["reach"])) - float(r["back"]))
	var at: Vector3 = o + face * dist
	at.y = _floor(d, at)
	var wait: float = float(c["wait"])
	var rent := {"deck": q.deck, "p": p, "at": d.sim.now + wait, "end": d.sim.now + wait + float(r["linger"]), "done": false, "list": []}
	if d.sim.status != null:
		for z: Zom in d.sim.zombies.values(): # even the dead hold their breath
			if not z.big:
				d.sim.status.call("add", z, "pinned", wait + float(r["pin_extra"]), 1.0, p)
				z.atk = {}
				z.knock_t = 0.0
	rent["event"] = who.merged({"pos": at, "yaw": p.yaw, "h": d.sim.grid.ceil_at(at + Vector3(0.0, 0.1, 0.0)) - at.y, "wait": wait})
	d.rents.append(rent)
	d.say("rent", rent.event)

static func _rent(d: SimModule) -> void:
	var now: float = d.sim.now
	var r: Dictionary = d.rules("rent")
	var due: Array = []
	for rent: Dictionary in d.rents.duplicate():
		var p: SimPlayer = rent.p
		if not d.here(p):
			d.rents.erase(rent)
			continue
		if now < rent.at:
			continue
		if rent.done:
			if rent.list.is_empty() and now > rent.end:
				d.rents.erase(rent)
			elif not rent.list.is_empty():
				due.append(rent)
			continue
		rent.done = true
		var all: Array = d.sim.zombies.values()
		all.sort_custom(func(a: Zom, b: Zom) -> bool: return Vector2(a.pos.x - p.pos.x, a.pos.z - p.pos.z).length_squared() < Vector2(b.pos.x - p.pos.x, b.pos.z - p.pos.z).length_squared())
		rent.list = all.map(func(z: Zom) -> int: return z.id)
		if not rent.list.is_empty():
			due.append(rent)
	# Share one map-wide budget. Each visit has its own target order and damage.
	for i: int in int(r.per_tick):
		if due.is_empty():
			break
		var rent: Dictionary = due.pop_front()
		var p: SimPlayer = rent.p
		var z: Zom = d.sim.zombies.get(rent.list.pop_front())
		if not rent.list.is_empty():
			due.append(rent)
		if z == null:
			continue
		if z.big or z.ty == "brute":
			d.strike(z, p, "rent", float(r.brute_pow) if z.ty == "brute" else 1.0, Vector3.ZERO, ["card"], true, rent.deck)
		else:
			var h: Hit = Hit.make(z, p, z.hp, ["card", "gun", "special"], "card")
			h.instakill = true
			if rent.deck.owner == p:
				h.weapon = rent.deck.gun
			h.no_tier = true
			d.sim.hit(h)

static func tick(d: SimModule, dt: float) -> void:
	var now: float = d.sim.now
	for list: Array in [d.moths, d.kettles, d.pals, d.monitors]:
		for i: int in range(list.size() - 1, -1, -1):
			if not d.here(list[i]["p"]) or now >= float(list[i]["end"]):
				list[i].end = 0.0
				_end(d, list, list[i])
	if not d.wake.is_empty():
		d.wake = d.wake.filter(func(w: Dictionary) -> bool: return d.here(w["p"]) and now < float(w["end"]) and int(w["n"]) > 0)
	if not d.mats.is_empty():
		_mats(d)
	if not d.bunnies.is_empty():
		_bunnies(d, dt)
	_turrets(d)
	if not d.pals.is_empty():
		_pals(d, dt)
	if not d.garys.is_empty():
		_garys(d)
	if not d.rents.is_empty():
		_rent(d)
	if not d.aims.is_empty():
		d.say("go", {"l": d.aims.duplicate()})
		d.aims.clear()
	if not d.pops.is_empty():
		d.say("pop", {"b": d.pops.duplicate()})
		d.pops.clear()
