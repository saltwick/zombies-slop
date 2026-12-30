class_name SpellsWard
extends RefCounted
## Ward: a wall of light held in front of its owner. It pushes what is in front of it, every one of them presses back, and nothing they throw or swing
## gets through from that side. The maths the owner's client needs too: core/ward_rules.gd. The client moves its player, this moves the zombies.

static func check(_m: Abilities, c: SpellCast) -> String:
	c.at = Vector3.INF
	return "busy" if c.linked else "" # a free one would hold nobody back: there is no hand on it

static func begin(m: Abilities, c: SpellCast) -> void:
	m.start(Held.new(m, c))

class Held extends SpellRun:
	var yaw: float
	var heard: float
	var load: float = 0.0
	var n: int = 0            # how many press
	var v: float = 0.0        # how fast its owner may go forward, below 0 = is pushed back
	var stuck: bool = false   # somebody in front has a wall behind them
	var let_go: bool = false
	var front: Dictionary[int, bool] = {}   # who is known to be on the far side: they never get through, however fast it turns
	var tell_t: float = 0.0
	var spike_t: float = 0.0
	var moved: Vector3        # where the owner was last tick
	var push: float = 0.0     # m/s the wall really moves

	func _init(m_: Abilities, c_: SpellCast) -> void:
		super(m_, c_)
		busy = true
		heard = m.sim.now
		yaw = c.p.yaw
		moved = c.p.pos
		c.p.mem["warding"] = true

	func hold(_msg: Dictionary) -> void:
		heard = m.sim.now

	func release(_msg: Dictionary) -> void:
		let_go = true

	func tick(dt: float) -> bool:
		if let_go or m.sim.now > heard + float(m.net()["hold_lost"]):
			_let_go()
			return false
		yaw = WardRules.turn(yaw, c.p.yaw, dt)
		push = lerpf(push, maxf(0.0, (c.p.pos - moved).dot(WardRules.forward(yaw)) / dt), 0.4)
		moved = c.p.pos
		_press(dt)
		var most: float = float(WardRules.cfg()["most"])
		if not m.sim.fx_on("zoomies") and not m.ledger(c.p).take((c.n("mana_s") + c.n("mana_w") * minf(load, most)) * dt):
			_burst()
			return false
		if m.sim.now >= tell_t:
			tell_t = m.sim.now + float(WardRules.cfg()["tell"]) - 0.001
			m.sim.ev("ward", _pressure())
		return true

	func _pressure() -> Dictionary:
		var most: float = float(WardRules.cfg()["most"])
		return {"id": c.id, "pid": c.p.id, "yaw": snappedf(yaw, 0.001), "share": snappedf(minf(1.0, load / most), 0.01), "load": snappedf(load, 0.1), "n": n, "v": snappedf(v, 0.01)}

	func catch_up(p: SimPlayer) -> void:
		m.sim.ev_to(p, "ward", _pressure())

	## Everybody in front of it is pushed ahead of it, as far as there is room for them.
	func _press(dt: float) -> void:
		var cf: Dictionary = WardRules.cfg()
		var g: MapGrid = m.sim.grid
		var wide: float = c.n("width")
		var ahead: float = c.n("front")
		var dir: Vector3 = WardRules.forward(yaw)
		var sum: float = 0.0
		stuck = false
		n = 0
		var hurt: bool = c.row.has("spike_k") and m.sim.now >= spike_t
		var spiked: Array[Zom] = []
		var now: Dictionary[int, bool] = {}
		for z: Zom in m.sim.near(c.p.pos + Vector3.UP * 0.9, wide * 0.5 + ahead + 1.0):
			if not SpellKit.fair(z) or z.outside() or not z.climb.is_empty() or not z.hop.is_empty() or absf(z.pos.y - c.p.pos.y) > 2.2:
				continue
			var at: Vector2 = WardRules.local(c.p.pos, yaw, z.pos)
			var rad: float = minf(z.radius, 1.2)
			var gap: float = at.y - WardRules.depth(at.x, wide, ahead) - rad * 0.8
			var known: bool = front.has(z.id)
			if absf(at.x) > wide * 0.5 + (0.6 if known else 0.15) or (gap < -0.9 - rad and not known): # beside it, or it came round the side
				continue
			now[z.id] = true
			if gap < 0.0 and not z.big:
				_shift(g, z, dir, minf(-gap, 1.6))
				gap = WardRules.local(c.p.pos, yaw, z.pos).y - WardRules.depth(at.x, wide, ahead) - rad * 0.8
				if gap < -0.25:
					stuck = true
			var w: float = WardRules.weight(z.ty, z.heavy, z.big)
			if gap <= float(cf["press"]):
				sum += w
				n += 1
				z.stuck_t = m.sim.now
				if hurt:
					spiked.append(z)
			elif gap <= float(cf["second"]):
				sum += w * 0.5
				n += 1
		front = now
		load = lerpf(load, sum, minf(1.0, dt * 8.0)) # weight leans in, it does not jump
		v = WardRules.speed(load, 6.0)
		if stuck:
			v = minf(v, 0.0)
		if hurt and not spiked.is_empty():
			spike_t = m.sim.now + c.n("spike_every")
			for z: Zom in spiked:
				if not z.gone:
					SpellKit.strike(m, c, z, c.n("spike_k") + c.n("spike_v") * push, {"dir": dir, "statuses": []})

	## Along the floor, never into a wall and never over an edge.
	func _shift(g: MapGrid, z: Zom, dir: Vector3, far: float) -> void:
		var to: Vector3 = g.slide(z.pos, dir * far, minf(z.radius, 0.45), minf(z.height, 1.9))
		var node: int = g.node_at(to)
		if node < 0:
			return
		var y: float = g.node_floor(node, to.x, to.z)
		if y < z.pos.y - MapGrid.STEP - 0.05 and z.pos.y - g.floor_at(z.pos) < 0.3:
			return
		z.pos.x = to.x
		z.pos.z = to.z
		z.pos.y = maxf(z.pos.y, y)
		z.node = node
		z.ok_pos = Vector3(to.x, y, to.z)
		z.knock_t = 0.0

	func _let_go() -> void:
		var early: float = c.n("cd_early") * AbilityRules.cooldown(c.p.stats, c.spell) / float(Data.row("spells", c.spell)["cd"])
		if not c.row.has("throw_v"):
			_end("let_go", early)
			return
		var k: float = minf(1.0, load / float(WardRules.cfg()["most"]))
		var dir: Vector3 = WardRules.forward(yaw)
		var got: int = 0
		for z: Zom in m.sim.near(c.p.pos + Vector3.UP * 0.9, c.n("width") * 0.5 + c.n("front") + 2.0):
			var at: Vector2 = WardRules.local(c.p.pos, yaw, z.pos)
			if not SpellKit.fair(z) or z.outside() or absf(at.x) > c.n("width") * 0.5 + 0.4 or absf(z.pos.y - c.p.pos.y) > 2.2 or at.y < 0.2 or at.y > c.n("front") + z.radius + 1.6:
				continue
			got += 1
			if not SpellKit.strike(m, c, z, c.n("throw_k") + c.n("throw_k_load") * k, {"dir": dir, "statuses": []}):
				var out: Vector3 = (dir + WardRules.forward(yaw - 0.5 * at.x / (c.n("width") * 0.5)) * 0.6).normalized()
				SpellKit.fling(m, c, z, out, lerpf(c.n("throw_v"), c.n("throw_v_max"), k), 0.45, [["shocked", c.n("throw_stun")]])
		m.sim.ev("spell", {"a": "throw", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": c.p.pos, "yaw": yaw, "share": snappedf(k, 0.01), "n": got})
		SpellKit.arrive(m, c, c.p.pos + dir * c.n("front"), c.n("width") * 0.5, c.n("throw_k"))
		_end("throw", early if k < 0.25 else -1.0)

	func _burst() -> void:
		m.sim.ev("spell", {"a": "burst", "id": c.id, "pid": c.p.id, "spell": c.spell, "pos": c.p.pos, "yaw": yaw})
		_end("burst", -1.0)

	func _end(how: String, cd: float) -> void:
		c.p.mem.erase("warding")
		m.sim.ev("spell", {"a": "end", "id": c.id, "pid": c.p.id, "spell": c.spell, "how": how})
		m.cool(c.p, c.spell, cd)

	func stop(_why: String) -> void:
		_end("down", -1.0)

	func row(out: Dictionary) -> void:
		out["casting"] = {"spell": c.spell, "id": c.id}

## Something on its way from `from` to somebody meets a ward from the front. True = it stops there.
static func between(m: Abilities, from: Vector3, to: Vector3, n: float = 0.0) -> bool:
	for r: SpellRun in m.runs:
		if r is Held and r.c.p.alive() and WardRules.stops(r.c.p.pos, (r as Held).yaw, r.c.n("width"), r.c.n("height"), r.c.n("front"), from, to):
			m.sim.ev("spell", {"a": "block", "id": r.c.id, "pid": r.c.p.id, "spell": r.c.spell, "from": from, "n": roundi(n)})
			if not r.c.linked and Hooks.heard(r.c.p, "absorb"):
				var by: Zom = null
				for z: Zom in m.sim.near(from + Vector3.UP * 0.5, 0.6):
					by = z
				Hooks.fire(m.sim, "absorb", r.c.p, {"z": by, "pos": from, "tags": r.c.tags, "n": n, "dir": WardRules.forward((r as Held).yaw)})
			return true
	return false

## Spit asks for itself, see sim/ai_attacks.gd: where it lands says nothing about where it came from.
static func stands_between(m: Abilities, p: SimPlayer, amount: float, from: Vector3, tags: PackedStringArray) -> bool:
	return not tags.has("spit") and between(m, from, p.pos, amount)
