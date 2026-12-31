class_name SpellsFire
extends RefCounted
## Fire: Fireball (held with a glow-up), Fire Wall, Fire Blast. The shot that flies is shared with Frost Shot.

static func check(m: Abilities, c: SpellCast) -> String:
	if c.spell == "firewall" and not c.linked:
		var q: Dictionary = FireRules.land(m.sim.grid, c.o, c.d, c.n("range"))
		c.at = q["pos"] if q["ok"] else Vector3.INF
		return "" if q["ok"] else "aim"
	if c.spell == "firewall":
		c.at = m.spot(c, c.n("range"))
		return "" if c.at.is_finite() else "aim"
	c.at = Vector3.INF
	if c.spell == "fireball" and c.row.has("charge"):
		if c.linked: # nobody holds it
			c.row.erase("charge")
		else:
			c.row["late"] = true
	return ""

static func begin(m: Abilities, c: SpellCast) -> void:
	match c.spell:
		"fireball":
			if c.row.has("charge"):
				m.start(Hold.new(m, c))
			else:
				shots(m, c, int(c.n("extra")), c.n("extra_power"))
		"firewall":
			m.start(Paint.new(m, c))
		"mini_nuke":
			if c.linked:
				boom(m, c)
			else:
				c.row["late"] = true
				m.start(Charge.new(m, c))

# ---- a ball that grows in the hand ----
## Glow-up of Fireball: it grows while the key is down, and with it what it costs. Full, it may be carried for a moment to aim.
class Hold extends SpellRun:
	var k: float = 0.0
	var heard: float
	var kept: float = 0.0     # seconds without growing
	var let_go: bool = false

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		busy = true
		heard = m.sim.now

	func hold(_msg: Dictionary) -> void:
		heard = m.sim.now

	func release(_msg: Dictionary) -> void:
		let_go = true

	func tick(dt: float) -> bool:
		if let_go or m.sim.now > heard + float(m.net()["hold_lost"]) or kept >= float(Data.t("abilities")["charge_keep"]):
			_throw()
			return false
		var part: float = minf(dt / c.n("charge"), 1.0 - k)
		if part > 0.0001 and (m.sim.fx_on("zoomies") or m.ledger(c.p).take(c.n("mana_more") * part)):
			k += part
		else:
			kept += dt
		return true

	func _throw() -> void:
		var nuke: bool = c.row.has("nuke_cd") and k >= 0.95
		c.row.erase("charge")
		c.row["r"] = c.n("r") * lerpf(1.0, c.n("grow"), k)
		c.row["k"] = c.n("k") * lerpf(1.0, c.n("grow_k", c.n("grow")), k)
		c.row["held"] = k
		if nuke:
			c.row["nuke"] = true
			c.row["knock"] = c.n("nuke_knock")
			c.row["boss"] = c.n("nuke_boss")
		m.sim.ev("spell", {"a": "throw", "id": c.id, "pid": c.p.id, "spell": c.spell, "o": c.o, "d": c.d, "share": snappedf(k, 0.01), "r": snappedf(c.n("r"), 0.01), "nuke": nuke})
		SpellsFire.shots(m, c, int(c.n("extra")), c.n("extra_power"))
		m.cool(c.p, c.spell, c.n("nuke_cd") * AbilityRules.cooldown(c.p.stats, c.spell) / float(Data.row("spells", c.spell)["cd"]) if nuke else -1.0)
		m.paid(c)

	func stop(why: String) -> void:
		m.sim.ev("spell", {"a": "end", "id": c.id, "pid": c.p.id, "spell": c.spell, "how": why})
		m.cool(c.p, c.spell)

	func row(out: Dictionary) -> void:
		out["casting"] = {"spell": c.spell, "id": c.id, "k": snappedf(k, 0.05)}

# ---- things that fly straight ----
## One shot, and `extra` weaker ones left and right of it.
static func shots(m: Abilities, c: SpellCast, extra: int, power: float) -> void:
	m.start(Shot.new(m, c))
	var step: float = deg_to_rad(c.n("fan", float(Data.t("abilities")["shot_fan"])))
	for i: int in extra:
		var one: SpellCast = c.part(power)
		one.id = m.sim.new_id()
		one.d = c.d.rotated(Vector3.UP, step * (floorf(i * 0.5) + 1.0) * (1.0 if i % 2 == 0 else -1.0))
		m.tell(one)
		m.start(Shot.new(m, one))

class Shot extends SpellRun:
	var pos: Vector3
	var left: float

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		pos = c.o
		left = c.n("range")

	func tick(dt: float) -> bool:
		var l: float = minf(c.n("speed") * dt, left)
		var d: float = m.sim.grid.ray(pos, c.d, l)
		var body: float = float(Data.t("abilities")["body"])
		var first: float = d
		var hit: Zom = null
		for z: Zom in m.sim.near(pos + c.d * d * 0.5, d * 0.5 + body):
			if not SpellKit.fair(z):
				continue
			var t: float = clampf((z.chest() - pos).dot(c.d), 0.0, d)
			if t <= first and Sim.body_dist(z, pos + c.d * t) <= body:
				first = t
				hit = z
		pos += c.d * first
		left -= first
		if hit == null and d >= l - 0.001 and left > 0.01:
			return true
		_land(hit)
		return false

	func _land(hit: Zom) -> void:
		var at: Vector3 = pos - c.d * 0.05
		m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": at, "r": c.n("r"), "z": hit.id if hit != null else 0, "share": c.n("held"), "nuke": c.row.get("nuke", false)})
		var skip: Zom = null
		if hit != null: # the one it flew into always gets all of it
			skip = hit
			SpellKit.strike(m, c, hit, c.n("k"), {"dir": c.flat(), "knock": c.n("knock")})
		if c.row.has("nuke"): # so wide that it runs outwards
			var r: float = c.n("r")
			SpellKit.wave(m, c, at, r, func(z: Zom) -> void:
				if z != skip:
					SpellKit.strike(m, c, z, c.n("k") * (1.0 - c.n("edge") * minf(1.0, Sim.body_dist(z, at) / r)), {"dir": Hooks.flat_dir(at, z.pos), "knock": c.n("knock")}))
		else:
			SpellKit.blast(m, c, at, c.n("r"), c.n("k"), {"skip": skip})
		if c.row.has("patch_r"): # ice on the floor below
			var floor_at: Vector3 = AbilityRules.floor_under(m.sim.grid, at, 4.0)
			SpellKit.arrive(m, c, at, c.n("r"), c.n("k"))
			if floor_at.is_finite():
				SpellKit.patch(m, c, str(c.row["surface"]), floor_at, {"r": c.n("patch_r"), "ttl": c.n("ttl")})
		else:
			SpellKit.arrive(m, c, at, c.n("r"), c.n("k"))

# ---- a line of fire ----
## The stream from the hand burns itself into whatever it lands on: floors, stairs, walls, door frames, tables (core/fire_rules.gd).
## A wall of fire is patches of kind `fire`: lines on the floor as ever, lines on walls with their normal.
class Paint extends SpellRun:
	var stroke: FireRules.Stroke
	var want_o: Vector3
	var want_d: Vector3
	var done: float = 0.0     # metres used up
	var heard: float
	var line: SurfacePatch = null
	var mark: Vector3         # where the last piece ended
	var side: Vector3         # normal there
	var broke: bool = false
	var laid: Array[SurfacePatch] = []   # with the glow-up: where the fire jumps from
	var hot_t: float = 0.0    # when the stream next burns those who stand in it

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		busy = true
		heard = m.sim.now
		mark = c.at
		want_o = c.o
		want_d = c.d
		if c.linked: # nobody holds the button: straight ahead over the floor, all of it
			heard = INF
			side = Vector3.UP
			_lay(mark, side, true, "")
			return
		stroke = FireRules.Stroke.new(m.sim.grid, c.o, c.d, c.n("range"))
		stroke.fresh = false
		side = stroke.n
		_lay(stroke.pos, side, true, stroke.id)

	func hold(_msg: Dictionary) -> void:
		heard = m.sim.now
		want_o = c.o
		want_d = c.d

	func release(_msg: Dictionary) -> void:
		broke = true

	func stop(_why: String) -> void:
		_end()

	func _end() -> void:
		if not c.linked:
			m.cool(c.p, c.spell)
		m.sim.ev("spell", {"a": "end", "id": c.id, "pid": c.p.id, "spell": c.spell, "len": snappedf(done, 0.1)})
		if not laid.is_empty():
			var l := Leap.new(m, c)
			l.from = laid
			m.start(l)

	func tick(dt: float) -> bool:
		var len: float = c.n("len")
		if not broke:
			var way: float = minf(c.n("paint_speed") * dt, len - done)
			if c.linked:
				_ahead(way)
			else:
				_follow(way, dt)
				_scorch()
		if broke or done >= len - 0.01 or m.sim.now > heard + float(m.net()["hold_lost"]):
			_end()
			return false
		return true

	func _follow(way: float, dt: float) -> void:
		var used: float = 0.0
		var spots: Array = stroke.run(want_o, want_d, way)
		for q: Array in spots:
			used += float(q[2])
		# standing still costs a little too: it is a wall, not a flamethrower that never runs dry
		var pay: float = minf(maxf(used, c.n("idle") * dt), c.n("len") - done)
		if not m.sim.fx_on("zoomies") and not m.ledger(c.p).take(c.n("mana_per_m") * pay):
			broke = true
			return
		done += pay
		for i: int in spots.size():
			var q: Array = spots[i]
			var turned: bool = (q[1] as Vector3).dot(side) < 0.95
			if q[3] or turned:
				if not q[3] and i > 0: # up to the corner, then on round it
					_lay(spots[i - 1][0], side, false, "")
				side = q[1]
				_lay(q[0], side, true, q[4])
			elif (q[0] as Vector3).distance_to(mark) >= c.n("step") or done >= c.n("len") - 0.01:
				_lay(q[0], side, false, q[4])

	## Straight over the floor: a free one.
	func _ahead(way: float) -> void:
		while way > 0.001:
			var l: float = minf(way, 0.45)
			way -= l
			var next: Vector3 = AbilityRules.paint_step(m.sim.grid, stroke_at(), stroke_at() + c.flat() * l)
			if not next.is_finite():
				broke = true
				return
			done += l
			_at = next
			if _at.distance_to(mark) >= c.n("step") or done >= c.n("len") - 0.01:
				_lay(_at, Vector3.UP, false, "")

	var _at: Vector3 = Vector3.INF

	func stroke_at() -> Vector3:
		return _at if _at.is_finite() else mark

	## Who stands in the stream burns as if they stood in the wall, no faster.
	func _scorch() -> void:
		if m.sim.now < hot_t or line == null or not stroke.on:
			return
		hot_t = m.sim.now + 0.1
		var s: Surfaces = m.sim.surfaces
		if not s.patches.has(line.id):
			return
		var way: Vector3 = stroke.pos - stroke.o
		var l: float = way.length()
		if l < 0.2:
			return
		var dir: Vector3 = way / l
		for z: Zom in m.sim.near(stroke.o + way * 0.5, l * 0.5 + 0.4):
			if SpellKit.fair(z) and not z.outside() and Sim.body_dist(z, stroke.o + dir * clampf((z.chest() - stroke.o).dot(dir), 0.0, l)) <= 0.45:
				SurfaceWork._dose(s, line, z, line.def["zombies"])
				if not s.patches.has(line.id):
					return

	func _lay(to: Vector3, n: Vector3, fresh: bool, door: String) -> void:
		var s: Surfaces = m.sim.surfaces
		SpellKit.touch(m, c, to, c.n("r"))
		if not FireRules.flat(n):
			_lay_wall(s, to, n, fresh, door)
		elif not s.pools.is_empty() and SurfacePools.under(s, to, 0.0) != null:
			line = null # steam, that is all
		elif fresh or line == null or line.wall or not s.stretch(line, to):
			var from: Vector3 = mark if not fresh and absf(mark.y - to.y) < 0.12 else to
			var opts: Dictionary = {"r": c.n("r"), "ttl": c.n("ttl"), "len": from.distance_to(to), "yaw": atan2(from.x - to.x, from.z - to.z), "quiet": true}
			if to.y - m.sim.grid.floor_at(to) > 0.2: # on a table
				opts["y"] = true
			line = SpellKit.patch(m, c, str(c.row["surface"]), (from + to) * 0.5, opts)
		mark = to
		if c.row.has("leap_every") and line != null and not laid.has(line):
			laid.append(line)

	func _lay_wall(s: Surfaces, to: Vector3, n: Vector3, fresh: bool, door: String) -> void:
		if not fresh and line != null and line.wall and s.climb(line, to, n, FireRules.doorway(m.sim.grid, to, n) if line.gate.is_empty() else []):
			return
		var from: Vector3 = mark if not fresh else to
		var opts: Dictionary = {"r": c.n("wall_r"), "ttl": c.n("ttl"), "n": n, "to": to, "door": door, "quiet": true}
		if from.distance_to(to) > 0.5:
			opts["gate"] = FireRules.doorway(m.sim.grid, to, n)
		line = SpellKit.patch(m, c, str(c.row["surface"]), from, opts)

	func row(out: Dictionary) -> void:
		out["casting"] = {"spell": c.spell, "id": c.id}

## Unhinged: once a second the fire jumps from the wall to a zombie near it, or to another wall.
class Leap extends SpellRun:
	var from: Array[SurfacePatch] = []
	var next: float = 0.0
	var n: int = 0

	func tick(_dt: float) -> bool:
		if m.sim.now < next:
			return true
		next = m.sim.now + c.n("leap_every")
		var live: Dictionary = m.sim.surfaces.get("patches")
		from = from.filter(func(s: SurfacePatch) -> bool: return live.has(s.id) and s.kind == "fire")
		if from.is_empty() or n >= int(c.n("leap_most")):
			return false
		var s: SurfacePatch = m.sim.pick(from)
		var at: Vector3 = s.a.lerp(s.b, m.sim.rng.randf()) + s.n * 0.4
		for z: Zom in m.sim.near(at, c.n("leap_r")):
			if SpellKit.fair(z) and not z.outside() and not z.status.has("burning") and m.sim.sees(at, z):
				_to(at, z.chest(), {"z": z.id})
				SpellKit.strike(m, c, z, 0.05, {"statuses": [["burning", 4.0, Hooks.rh(m.sim) * c.n("dot") * c.mul]]})
				_lay(SpellKit.patch(m, c, "fire", z.pos, {"r": c.n("r"), "ttl": c.n("leap_ttl"), "quiet": true}))
				return true
		var turn: float = m.sim.rng.randf() * TAU
		for i: int in 8:
			var hit: Dictionary = m.sim.grid.ray_hit(at, Vector3(cos(turn + i * PI / 4.0), 0.0, sin(turn + i * PI / 4.0)), c.n("leap_r"))
			if hit.is_empty() or hit["kind"] != "wall" or absf((hit["normal"] as Vector3).y) > 0.3 or float(hit["dist"]) < 0.8:
				continue
			var foot: Vector3 = (hit["pos"] as Vector3) + (hit["normal"] as Vector3) * 0.02
			_to(at, foot, {"n": hit["normal"]})
			_lay(SpellKit.patch(m, c, "fire", foot, {"r": c.n("wall_r"), "ttl": c.n("leap_ttl"), "n": hit["normal"], "to": foot + Vector3.UP * minf(1.3, maxf(0.1, AbilityRules.headroom(m.sim.grid, foot + (hit["normal"] as Vector3) * 0.2) - 0.4)), "quiet": true}))
			return true
		return true

	func _to(a: Vector3, b: Vector3, more: Dictionary) -> void:
		n += 1
		m.sim.ev("spell", {"a": "leap", "id": c.id, "pid": c.p.id, "spell": c.spell, "from": a, "to": b}.merged(more))

	func _lay(s: SurfacePatch) -> void:
		if s != null:
			from.append(s)

	func stop(why: String) -> void:
		if why != "leave":
			m.runs.append(self)

# ---- the big one ----
class Charge extends SpellRun:
	var over: bool = false

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		busy = true

	func tick(_dt: float) -> bool:
		if over:
			return false
		if m.sim.now - born < c.n("charge"):
			return true
		SpellsFire.boom(m, c)
		m.paid(c)
		return false

	func release(_msg: Dictionary) -> void:
		if m.sim.now - born >= c.n("charge") - float(m.net()["charge_slack"]):
			return # as good as done
		over = true
		_off("cancel")
		var back: float = float(c.bill["mana"]) * c.n("refund_cancel")
		m.ledger(c.p).give(c.p, back)
		m.sim.ev_to(c.p, "boon", {"pid": c.p.id, "what": "mana", "n": back, "why": "cancel"})
		m.cool(c.p, c.spell, c.n("cancel_cd"))

	func stop(why: String) -> void:
		_off(why)

	func _off(why: String) -> void:
		m.sim.ev("spell", {"a": "end", "id": c.id, "pid": c.p.id, "spell": c.spell, "how": why})

	func row(out: Dictionary) -> void:
		out["casting"] = {"spell": c.spell, "id": c.id, "left": snappedf(maxf(0.0, c.n("charge") - (m.sim.now - born)), 0.05)}

static func boom(m: Abilities, c: SpellCast) -> void:
	var at: Vector3 = c.p.pos
	c.at = at
	var r: float = c.n("r")
	m.sim.ev("spell", {"a": "land", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": at, "r": r})
	var eye: Vector3 = at + Vector3.UP * 1.2
	SpellKit.wave(m, c, eye, r, func(z: Zom) -> void:
		var up: float = z.pos.y - at.y
		if up <= c.n("up") and up >= -r and ((up < 2.0 and up > -1.5) or m.sim.sees(eye, z)):
			SpellKit.strike(m, c, z, c.n("k"), {"dir": Hooks.flat_dir(at, z.pos), "knock": c.n("knock")}))
	SpellKit.arrive(m, c, at, r, c.n("k"))
