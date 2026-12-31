class_name SurfaceReact
extends RefCounted
## What happens when elements, patches and statuses meet. The table is data/reactions.json, the module is sim/surfaces.gd.
## Everything one touch sets off is one reaction: one event, one bonus, and each zombie is hurt once, however many patches lay there.

# ---- patches ----
## An ability, a blast or a bullet of this element arrives.
static func touch(m: Surfaces, pos: Vector3, r: float, element: String, by: SimPlayer) -> Array[String]:
	var out: Array[String] = []
	var row: Dictionary = m.meet.get(element, {})
	if row.is_empty() or (m.patches.is_empty() and m.pools.is_empty()):
		return out
	if r <= 0.5 and by != null and not m.sim.bucket(by, "touch", float(m.limits["small_touches"]), 2.0):
		return out # bullets with an element
	var lists: Dictionary = {}
	for s: SurfacePatch in m.patches.values():
		if row.has(s.kind) and m.sim.now >= s.react_t and (s.wall or (s.pos.y - pos.y < s.low + 0.7 and pos.y - s.pos.y < 2.0)) and s.edge(pos) <= r and row[s.kind][1].get("touch", true):
			(lists.get_or_add(s.kind, []) as Array).append(s)
	for kind: String in lists:
		out.append(row[kind][0])
		_run(m, row[kind][0], row[kind][1], lists[kind], by, pos)
	if not m.pools.is_empty():
		SurfacePools.touch(m, pos, r, element, by, out)
	return out

## Is that spot in the cone (`wide` degrees of it, 360 = all round) in front of `from`? body = metres to the side that count as well.
static func within(from: Vector3, ahead: Vector3, wide: float, spot: Vector3, body: float = 0.0) -> bool:
	var to := Vector3(spot.x - from.x, 0.0, spot.z - from.z)
	var l: float = to.length()
	return wide >= 360.0 or l <= body + 0.4 or rad_to_deg(ahead.angle_to(to)) - rad_to_deg(asin(minf(1.0, body / l))) <= wide * 0.5

## Thunder: wind in a cone. Fire and water that lie there are carried on, away from who cast it; a pool splashes over its edge.
static func gust(m: Surfaces, from: Vector3, ahead: Vector3, wide: float, r: float, by: SimPlayer) -> void:
	var row: Dictionary = m.meet.get("wind", {})
	for kind: String in row:
		var list: Array = m.patches.values().filter(func(s: SurfacePatch) -> bool:
			return s.kind == kind and m.sim.now >= s.react_t and absf(s.pos.y - from.y) < (3.0 if s.wall else 2.0) and s.edge(from) <= r and within(from, ahead, wide, s.near_point(from), s.r * 0.7))
		if not list.is_empty():
			_run(m, row[kind][0], row[kind][1], list, by, from, ahead)
	if not m.pools.is_empty() and row.has("water"):
		SurfacePools.splash(m, from, ahead, wide, r, by, row["water"])

## A new patch meets those already there. True = nothing of it is left to lay.
static func laid(m: Surfaces, s: SurfacePatch) -> bool:
	var row: Dictionary = m.meet.get(s.def["element"], {})
	var lists: Dictionary = {}
	for o: SurfacePatch in m.patches.values():
		if o.kind != s.kind and row.has(o.kind) and m.sim.now >= o.react_t and o.meets(s):
			(lists.get_or_add(o.kind, []) as Array).append(o)
	var gone: bool = false
	for kind: String in lists:
		var rx: Dictionary = row[kind][1]
		if rx.get("newcomer", false): # the newcomer changes, what was there stays
			_newcomer(m, row[kind][0], rx, s, lists[kind])
			continue
		_run(m, row[kind][0], rx, lists[kind], s.by, s.pos)
		gone = gone or rx.get("consumes", false) or str(rx.get("morph", "")) == s.kind
	return gone

static func _newcomer(m: Surfaces, id: String, rx: Dictionary, s: SurfacePatch, old: Array) -> void:
	for o: SurfacePatch in old:
		o.react_t = m.sim.now + 0.6
	s.react_t = m.sim.now + 0.6
	s.kind = rx["morph"]
	s.def = m.kinds[s.kind]
	if float(rx.get("ttl", 0.0)) > 0.0:
		s.ttl = float(rx["ttl"])
		s.end = m.sim.now + s.ttl
	if not rx.get("keeps", false):
		s.tags = PackedStringArray()
		s.power = 1.0
		m._gifts(s)
	announce(m, id, s.pos, s.r, s.by, rx, _owners(old, s.by))
	_after(m, rx, s, s.by, {})

static func _owners(list: Array, by: SimPlayer) -> Array:
	var out: Array = []
	for s: SurfacePatch in list:
		if s.by != null and s.by != by and not out.has(s.by):
			out.append(s.by)
	return out

static func _run(m: Surfaces, id: String, rx: Dictionary, list: Array, by: SimPlayer, from: Vector3, ahead: Vector3 = Vector3.ZERO) -> void:
	if rx.has("conduct"): # water passes it on to the water next to it
		_flood(m, list, int(m.limits["conduct"]))
	var owners: Array = _owners(list, by)
	var first: SurfacePatch = list[0]
	for s: SurfacePatch in list:
		s.react_t = m.sim.now + float(rx.get("cooldown", 0.6))
		if s.pos.distance_squared_to(from) < first.pos.distance_squared_to(from):
			first = s
	announce(m, id, _centre(rx, first), maxf(first.r, first.len * 0.5), by, rx, owners)
	if rx.has("spread"):
		_spread(m, rx, list, by, from, ahead)
	var hurt: Dictionary = {}
	var clouds: int = 0
	var places: Array[Vector3] = []
	for s: SurfacePatch in list:
		var place: Vector3 = _centre(rx, s)
		if rx.get("ends", false) or (s.pool >= 0 and str(rx.get("morph", "")) == "water"): # a pool is water anyway
			m.end(s.id)
		elif rx.has("morph"):
			m.morph(s, rx["morph"], float(rx.get("grow", 1.0)), float(rx.get("ttl", 0.0)), by, rx.get("keeps", false))
		var wide: float = maxf(s.r, s.len * 0.5)
		var fresh: bool = not places.any(func(q: Vector3) -> bool: return q.distance_squared_to(place) < wide * wide * 0.2) # patches on one heap burst once
		if fresh:
			places.append(place)
		_after(m, rx, s, by, hurt, place, clouds < 3, fresh)
		clouds += 1

static func _centre(rx: Dictionary, s: SurfacePatch) -> Vector3:
	return s.exit if rx.get("at", "") == "exit" and s.exit.is_finite() else s.pos if not s.wall else s.pos + s.n * 0.4

static func _flood(m: Surfaces, list: Array, most: int) -> void:
	var i: int = 0
	while i < list.size() and list.size() < most:
		for o: SurfacePatch in m.patches.values():
			if o.kind == list[i].kind and list.size() < most and not list.has(o) and m.sim.now >= o.react_t and o.meets(list[i]):
				list.append(o)
		i += 1

## What else a reaction leaves: clouds of steam, a burst.
static func _after(m: Surfaces, rx: Dictionary, s: SurfacePatch, by: SimPlayer, hurt: Dictionary, at: Vector3 = Vector3.INF, clouds: bool = true, bang: bool = true) -> void:
	if not at.is_finite():
		at = s.pos
	if clouds:
		for extra: Dictionary in rx.get("result", []):
			if m.refresh(extra["kind"], s.pos, float(extra.get("ttl", 4.0))) == null: # never cloud on cloud
				m.add(extra["kind"], s.pos, {"r": s.r * float(extra.get("grow", 1.0)), "len": s.len, "yaw": s.yaw, "ttl": float(extra.get("ttl", 4.0)), "by": by, "quiet": true, "raw": true})
	if bang and rx.has("burst"):
		var b: Dictionary = rx["burst"]
		burst(m, at, float(b["r"]) if b.get("fixed", false) else float(b["r"]) * maxf(s.r, s.len * 0.5), b, by, hurt)

## Fire and water carried away from the blast: around a single one, outward from a line of them; with `ahead` always onwards, some of it further.
static func _spread(m: Surfaces, rx: Dictionary, list: Array, by: SimPlayer, from: Vector3, ahead: Vector3 = Vector3.ZERO) -> void:
	var sp: Dictionary = rx["spread"]
	var n: int = int(sp["n"]) if list.size() < 2 else mini(int(sp.get("most", 10)), maxi(int(sp["n"]), list.size() * 2))
	var turn: float = m.sim.rng.randf() * TAU
	for i: int in n:
		var s: SurfacePatch = list[i % list.size()]
		var start: Vector3 = _centre({}, s) if s.len <= 0.0 or s.wall else s.a.lerp(s.b, (floorf(float(i) / list.size()) + 0.5) / ceilf(float(n) / list.size()))
		var away: Vector3 = Hooks.flat_dir(from, start)
		var dir: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / n) if list.size() < 2 and s.len <= 0.0 or away == Vector3.ZERO else away.rotated(Vector3.UP, m.sim.rng.randf_range(-0.5, 0.5))
		var far: float = float(sp["dist"])
		if ahead != Vector3.ZERO:
			dir = (away if away != Vector3.ZERO else ahead).rotated(Vector3.UP, (float(i % 3) - 1.0) * 0.5 + m.sim.rng.randf_range(-0.12, 0.12))
			far *= 1.0 if i % 2 == 0 else 1.9
		var to: Vector3 = start + dir * (s.r + far)
		var l: float = start.distance_to(to)
		if m.sim.grid.ray(start + Vector3.UP * 0.5, dir, l) < l - 0.05 or m.sim.grid.node_at(to + Vector3.UP * 0.3) < 0:
			continue
		var burning: SurfacePatch = m.refresh(s.kind, to, float(rx.get("ttl", s.ttl)))
		if burning != null: # it burns there already, now it does for longer
			burning.react_t = m.sim.now + float(rx.get("cooldown", 0.6))
			continue
		var who: SimPlayer = by if by != null else s.by
		var one: SurfacePatch = m.add(s.kind, to, {"r": s.r * float(sp.get("grow", 1.0)), "by": who, "power": s.power, "tags": s.tags, "linked": s.linked, "ttl": float(rx.get("ttl", s.ttl)), "quiet": true, "raw": true})
		if one != null:
			one.react_t = m.sim.now + float(rx.get("cooldown", 0.6)) # the gust that carried it here is still blowing

# ---- telling and paying ----
static func announce(m: Surfaces, id: String, pos: Vector3, r: float, by: SimPlayer, rx: Dictionary, owners: Array) -> void:
	var with: Array[int] = []
	for q: SimPlayer in owners:
		with.append(q.id)
	m.sim.ev("react", {"kind": id, "pos": pos, "r": r, "by": by.id if by != null else 0, "with": with})
	if by != null:
		_thank(m, by, id, pos, int(rx.get("bonus", 0)))
	for q: SimPlayer in owners:
		if q != by:
			_thank(m, q, id, pos, int(rx.get("bonus", 0)))

static func _thank(m: Surfaces, p: SimPlayer, id: String, pos: Vector3, bonus: int) -> void:
	p.mem["reactions"] = int(p.mem.get("reactions", 0)) + 1
	var paid: Array = p.mem.get_or_add("react_paid", [0, 0]) # [round, points]
	if paid[0] != int(m.sim.G["round"]):
		paid[0] = int(m.sim.G["round"])
		paid[1] = 0
	var n: int = mini(bonus, int(Data.row("abilities", "bonus")["round_max"]) - int(paid[1]))
	if n > 0:
		paid[1] += n
		m.sim.points(p, n, "react")
	Hooks.fire(m.sim, "react", p, {"pos": pos, "tags": PackedStringArray([id, "reaction"])})

## One moment of force around a point: damage as a share of a walker's health, statuses, a push. b = the "burst" of a reaction.
static func burst(m: Surfaces, pos: Vector3, r: float, b: Dictionary, by: SimPlayer, hurt: Dictionary = {}) -> void:
	var sim: Sim = m.sim
	var unit: float = m.rh() / 550.0
	var rows: Array = status_rows(m, b)
	var tags := PackedStringArray(b.get("tags", [])) + PackedStringArray(["ability", "reaction"])
	for z: Zom in sim.near(pos + Vector3.UP * 0.5, r):
		if hurt.has(z.id) or z.gone or z.outside() or z.state == E.ZS.SPAWN:
			continue
		hurt[z.id] = true
		if b.has("dmg"):
			var h: Hit = Hit.make(z, by, float(b["dmg"]) * unit, tags, "power")
			h.linked = true
			h.no_points = true
			h.dir = Hooks.flat_dir(pos, z.pos)
			h.knock = float(b.get("knock", 0.0))
			h.statuses = rows if not z.big else SpellKit.mild(rows, z.max_hp * 0.01)
			h.no_tier = true
			h.boss_cap = 0.01
			sim.hit(h)
		else:
			for st: Array in rows:
				sim.status.call("add", z, st[0], st[1], st[2], by, true)

## The table counts burning in damage per second at 550 health.
static func status_rows(m: Surfaces, b: Dictionary) -> Array:
	var out: Array = []
	for st: Array in b.get("statuses", []):
		out.append([st[0], float(st[1]), float(st[2]) * (m.rh() / 550.0 if st[0] == "burning" else 1.0)])
	return out

# ---- on zombies ----
static func statuses(m: Surfaces, z: Zom, id: String, by: SimPlayer) -> bool:
	if z.big or not m.mix.has(id):
		return false
	var row: Dictionary = m.mix[id]
	for other: String in z.status:
		if row.has(other):
			_shatter(m, row[other][0], row[other][1], z, by, z.status[other].get("p"))
			return true
	return false

static func _shatter(m: Surfaces, id: String, rx: Dictionary, z: Zom, by: SimPlayer, other: SimPlayer) -> void:
	var pos: Vector3 = z.pos
	announce(m, id, pos, 1.5, by, rx, [other] if other != null and other != by else [])
	if rx.get("kills", false) and not z.gone:
		m.sim.status.call("clear", z)
		var h: Hit = Hit.make(z, by, z.hp, ["ice", "ability", "reaction"], "shatter")
		h.instakill = true
		h.linked = true
		m.sim.hit(h)
	if rx.has("burst"):
		burst(m, pos, float(rx["burst"]["r"]), rx["burst"], by, {z.id: true})

## Hits with a tag on a zombie in a certain state.
static func struck(m: Surfaces, h: Hit, dead: bool) -> void:
	if h.z.status_bits == 0 or h.linked:
		return
	if dead and h.tags.has("fire") and not h.tags.has("dot") and h.z.status.has("frozen") and m.mix.has("burning"):
		# any hit breaks a frozen zombie, so the fire never gets to light it: that is Hot And Cold all the same
		var row: Array = m.mix["burning"]["frozen"]
		_shatter(m, row[0], row[1], h.z, h.p, h.z.status["frozen"].get("p"))
		return
	if h.tags.has("surface") or h.tags.has("dot"):
		return
	for tag: String in h.tags:
		if not m.strikes.has(tag):
			continue
		var row: Dictionary = m.strikes[tag]
		for st: String in h.z.status:
			if not row.has(st):
				continue
			var id: String = row[st][0]
			var rx: Dictionary = row[st][1]
			if h.p != null and not m.sim.bucket(h.p, "rx_" + id, 6.0, 8.0):
				return
			var other: SimPlayer = h.z.status[st].get("p")
			announce(m, id, h.z.pos, 1.0, h.p, rx, [other] if other != null and other != h.p else [])
			SimActions.run(m.sim, rx.get("do", ""), h.p, {"h": h, "z": h.z, "pos": h.z.pos, "dir": h.dir, "tags": h.tags}, rx)
			return
