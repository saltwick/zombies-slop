class_name SurfaceWork
extends RefCounted
## What patches do to those who stand in them, every tick: hurt, slow, heal, help friends up, swallow, keep out. The module is sim/surfaces.gd.
## Nothing here ever moves, hurts or blocks a player.

const GIFT_EVERY := 0.25
const SHARE := 5

static func run(m: Surfaces) -> void:
	var now: float = m.sim.now
	m.unit = m.rh() / 550.0
	for s: SurfacePatch in m.patches.values():
		if now < s.end and now < s.next and not s.dome and s.revive <= 0.0 and s.pull <= 0.0 and s.door == "":
			continue
		if not m.patches.has(s.id):
			continue
		if now >= s.end and s.home != "" and s.kind != s.home:
			SurfacePools.settle(m, s)
			continue
		if now >= s.end or (s.follow != null and not s.follow.alive()) or (s.door != "" and m.sim.grid.is_open(s.door)):
			m.end(s.id)
			continue
		if s.follow != null:
			_roll(m, s)
		if s.revive > 0.0:
			_help_up(m, s)
		if s.pull > 0.0:
			SurfacePull.run(m, s)
		if now >= s.next:
			_work(m, s)
			s.next = INF if s.flat else now + float(s.def["every"])
	if not m.cells.is_empty():
		_walk(m)
	if now >= m.next_gift:
		m.next_gift = now + GIFT_EVERY
		_give(m)

## Everybody near one patch: when it is new, and for holes and domes always.
static func _work(m: Surfaces, s: SurfacePatch) -> void:
	var zd: Dictionary = s.def["zombies"]
	if zd.is_empty() or (s.dome and not zd.has("dps")):
		return
	var rim: float = float(zd.get("rim", 0.0))
	for z: Zom in m.sim.near(s.pos - Vector3(0.0, minf(s.low * 0.5, 1.0), 0.0) if s.pool >= 0 else s.pos, (s.r if not s.wall else 2.4) + s.len * 0.5 + rim):
		if z.gone or z.outside() or z.state == E.ZS.SPAWN or not s.holds(z.pos, minf(z.radius, 0.6) * 0.5 + rim):
			continue
		if zd.has("swallow"):
			_swallow(m, s, z, zd["swallow"])
		else:
			_dose(m, s, z, zd)

## One zombie in five each tick looks at what it stands in. With a hundred patches that is far cheaper than every patch looking for zombies.
static func _walk(m: Surfaces) -> void:
	var turn: int = m.sim.ticks % SHARE
	var now: float = m.sim.now
	for z: Zom in m.sim.bodies():
		if z.id % SHARE != turn or z.gone:
			continue
		var at: Vector3 = z.pos
		var here: Variant = m.cells.get(floori(at.x * 0.5) * 4096 + floori(at.z * 0.5)) # 2 m, as MapGrid.CELL
		if here == null or z.state == E.ZS.SPAWN or z.outside():
			continue
		var mine: int = z.id * 32
		var hits: Array = []
		for s: SurfacePatch in here:
			if now >= m.dose.get(mine + s.ix, 0.0) and s.holds(at, minf(z.radius, 0.6) * 0.5):
				hits.append(s)
		for s: SurfacePatch in hits: # a death may start a reaction that ends patches, so not in the loop above
			if z.gone:
				break
			if m.patches.has(s.id):
				_dose(m, s, z, s.def["zombies"])

## Two patches of one kind on top of each other are still one fire.
static func _dose(m: Surfaces, s: SurfacePatch, z: Zom, zd: Dictionary) -> void:
	var key: int = z.id * 32 + s.ix
	if m.sim.now >= m.dose.get(key, 0.0):
		m.dose[key] = m.sim.now + float(s.def["every"]) * 0.9
		_affect(m, s, z, zd)

static func _affect(m: Surfaces, s: SurfacePatch, z: Zom, zd: Dictionary) -> void:
	var unit: float = m.unit * s.power
	if zd.has("dps"):
		var every: float = float(s.def["every"])
		var h: Hit = Hit.make(z, s.by, float(zd["dps"]) * every * unit, s.hit_tags, zd.get("how", "power"))
		h.no_points = true
		h.linked = s.linked
		h.no_tier = true
		h.boss_cap = s.boss * every
		h.dir = Hooks.flat_dir(s.pos, z.pos)
		if m.sim.hit(h):
			return
	var now: float = m.sim.now
	for st: Array in s.lasts:
		if z.gone:
			return
		var burns: bool = st[0] == "burning"
		var power: float = float(st[2]) * (unit if burns else 1.0)
		var old: Dictionary = z.status.get(st[0], {})
		if not old.is_empty() and st[3] > 0.0 and not z.big and float(old["power"]) >= power:
			old["end"] = maxf(old["end"], now + minf(st[1], st[3])) # it only goes on: nothing about the zombie changes
			continue
		power = float(st[5]) * (unit if burns else 1.0) # as in the table: status.gd adds the upgrades itself. Not from zd: the patch may have become another kind by now
		if z.big and burns:
			power = minf(power, z.max_hp * s.boss)
		m.sim.status.call("add", z, st[0], float(st[4]), power, s.by, s.linked)

## Everything good for players, best patch only: healing, damage, and halos that help people up.
static func _give(m: Surfaces) -> void:
	m.gifts.clear()
	var good: Array = m.patches.values().filter(func(s: SurfacePatch) -> bool: return s.gives)
	if good.is_empty():
		return
	for p: SimPlayer in m.sim.standing():
		var heal: float = 0.0
		var damage: float = 1.0
		for s: SurfacePatch in good:
			var own: float = float(s.def["players"].get("heal", 0.0)) + s.heal
			if (own > heal or s.damage > damage) and inside(s, p.pos):
				heal = maxf(heal, own)
				damage = maxf(damage, s.damage)
		if heal > 0.0:
			m.sim.module("players").call("heal", p, heal * GIFT_EVERY)
		if damage > 1.0:
			m.gifts[p.id] = damage

## A halo that revives: everybody on the floor in it, all at the same time. sim/players.gd sets `rev` back every tick when nobody kneels there, so it is kept here.
static func _help_up(m: Surfaces, s: SurfacePatch) -> void:
	for p: SimPlayer in m.sim.active():
		if not p.down or not inside(s, p.pos):
			continue
		var done: Array = p.mem.get_or_add("halo", [0.0, -1.0]) # share, when it was last in a ring
		if m.sim.now - float(done[1]) > 0.5:
			done[0] = 0.0
		if done[1] == m.sim.now:
			continue # two rings help no faster
		done[0] = float(done[0]) + m.sim.dt / s.revive
		done[1] = m.sim.now
		p.bleed += m.sim.dt if p.rev <= 0.0 else 0.0 # no bleeding in the light
		p.rev = maxf(p.rev, float(done[0]))
		m.sim.touch_state(false)
		if p.rev >= 1.0:
			p.mem.erase("halo")
			m.sim.get_up(p, s.by)
			if s.by != null and s.by != p:
				s.by.revives += 1
				m.sim.points(s.by, int(Data.row("economy", "points")["revive"]), "revive")

static func inside(s: SurfacePatch, pos: Vector3) -> bool:
	return s.covers(pos) if s.is_dome() or s.kind.begins_with("holy") else s.holds(pos)

# ---- domes ----
static func _roll(m: Surfaces, s: SurfacePatch) -> void:
	var to: Vector3 = s.follow.pos
	if to.y - m.sim.grid.floor_at(to) < 1.5:
		to.y = m.sim.grid.floor_at(to)
	if s.pos.distance_squared_to(to) > 0.0004:
		m.move(s, to)

## After the brains (sim/abilities.gd calls it), every tick: a dog runs 35 cm in one, and nobody should see it inside.
static func keep_out(m: Surfaces) -> void:
	for s: SurfacePatch in m.patches.values():
		if s.dome and m.patches.has(s.id):
			_keep_out(m, s)

## Small and heavy zombies slide off. Those whose snack sits inside hit the dome, a few at a time.
static func _keep_out(m: Surfaces, s: SurfacePatch) -> void:
	var sim: Sim = m.sim
	var c: Dictionary = Data.row("abilities", "dome")
	var now: float = sim.now
	for z: Zom in sim.near(s.pos + Vector3.UP * 0.8, s.r + 1.2):
		if z.big or z.gone or z.outside() or (z.state == E.ZS.SPAWN and z.ty != "hound") or absf(z.pos.y - s.pos.y) > 2.5:
			continue
		var way := Vector3(z.pos.x - s.pos.x, 0.0, z.pos.z - s.pos.z)
		var d: float = way.length()
		var rim: float = s.r + (minf(z.radius, 0.5) if s.follow != null else float(c["nose"].get(z.ty, c["nose"]["walker"]))) # a ball has to bump into them
		if d < rim - 0.05:
			way = way / d if d > 0.05 else Vector3.FORWARD.rotated(Vector3.UP, z.id)
			z.climb = {}
			z.pos = sim.grid.slide(z.pos, way * minf(rim - d, 0.8), minf(z.radius, 0.45), minf(z.height, 1.9))
			z.node = sim.grid.node_at(z.pos)
		if s.hits > 0 and s.cast != null and not z.held and z.stun_t < now and z.tgt != null and now >= float(z.data.get("dome_t", 0.0)) and s.covers(z.tgt.pos):
			_knock_on(m, s, z, c)

static func _knock_on(m: Surfaces, s: SurfacePatch, z: Zom, c: Dictionary) -> void:
	var sim: Sim = m.sim
	var busy: Array = s.cast.row.get_or_add("blows", []) # when each swing is over
	while not busy.is_empty() and busy[0] <= sim.now:
		busy.pop_front()
	if busy.size() >= int(c["swings"]) or not z.atk.is_empty():
		return
	busy.append(sim.now + float(c["rate"]))
	z.data["dome_t"] = sim.now + float(c["rate"])
	z.atk = {"at": sim.now + 0.42, "end": sim.now + 0.67, "spit": false, "done": true} # looks like a swing, the dome gets it
	sim.later(0.42, func() -> void:
		if m.patches.has(s.id) and not z.gone and not z.held:
			blow(m, s, z, z.dmg, z.pos))

## The dome takes a hit. all = a big one slams it: gone at once.
static func blow(m: Surfaces, s: SurfacePatch, z: Zom, n: float, from: Vector3, all: bool = false) -> void:
	if s.cast == null:
		return
	s.hits = 0 if all else s.hits - 1
	m.sim.ev("dome", {"id": s.id, "hits": s.hits, "pos": s.pos + Hooks.flat_dir(s.pos, from) * s.r + Vector3.UP * 1.2})
	if not s.cast.linked:
		Hooks.fire(m.sim, "absorb", s.cast.p, {"z": z, "pos": from, "tags": s.cast.tags, "n": n, "dir": Hooks.flat_dir(s.pos, from)})
	if s.spikes and z != null and not z.gone:
		SpellsShield.sting(m.sim.module("abilities"), s, z)
	if s.hits <= 0:
		m.end(s.id, "pop")

# ---- holes ----
static func _swallow(m: Surfaces, s: SurfacePatch, z: Zom, d: Dictionary) -> void:
	var most: int = s.most if s.most > 0 else int(d["most"])
	if z.big or s.swallowed >= most or z.pos.y > s.pos.y + 0.6:
		return
	if z.heavy and not s.heavy_too: # too fat for it: one leg goes in and they have to pull it out, once per hole
		if not s.stuck.has(z.id):
			s.stuck[z.id] = true
			z.stun_t = maxf(z.stun_t, m.sim.now + float(d["heavy_stuck"]))
			m.sim.ev("fall", {"id": z.id, "pos": s.pos, "surf": s.id, "stuck": true})
		return
	s.swallowed += 1
	m.sim.ev("fall", {"id": z.id, "pos": s.pos, "surf": s.id, "r": s.r})
	if s.swallowed >= most: # full: it closes, so a hole that is open always works
		s.end = minf(s.end, m.sim.now + 1.3)
	m.sim.remove_zombie(z)
	m.falling.append([m.sim.now + (s.wait if s.wait > 0.0 else float(d["seconds"])), z, s])

static func rain(m: Surfaces) -> void:
	if m.falling.is_empty():
		return
	var sim: Sim = m.sim
	var out: Array = m.falling.filter(func(f: Array) -> bool: return sim.now >= f[0])
	if out.is_empty():
		return
	m.falling = m.falling.filter(func(f: Array) -> bool: return sim.now < f[0])
	var d: Dictionary = m.kinds["hole"]["zombies"]["swallow"]
	for f: Array in out:
		var z: Zom = f[1]
		var s: SurfacePatch = f[2]
		var to: Vector3 = s.exit if s.exit.is_finite() else s.pos
		var beside: Vector3 = to + Vector3(sim.rng.randf_range(-1.5, 1.5), 0.0, sim.rng.randf_range(-1.5, 1.5))
		if sim.grid.node_at(beside) >= 0 and absf(sim.grid.floor_at(beside) - to.y) < 0.7:
			to = beside
		to = sim.grid.free_spot(to, z.radius)
		sim.put_back(z, to)
		var floor_y: float = z.pos.y
		z.pos.y = maxf(floor_y, minf(floor_y + float(d["height"]), sim.grid.ceil_at(z.pos) - z.height))
		z.stun_t = sim.now + 1.6
		sim.ev("rain", {"id": z.id, "pos": to})
		sim.later((z.pos.y - floor_y) / 9.0 + 0.05, _splash.bind(m, s, z, d)) # zombies fall at 9 m/s, sim/ai_map.gd

static func _splash(m: Surfaces, s: SurfacePatch, z: Zom, d: Dictionary) -> void:
	if z.gone or m.sim == null:
		return
	var tags: PackedStringArray = PackedStringArray(d["tags"]) + PackedStringArray(["ability"])
	tags.append_array(s.tags)
	var h: Hit = Hit.make(z, s.by, float(d["fall_damage"]) * m.rh() / 550.0 * s.power * (s.heavy_mul if z.heavy else 1.0), tags, "crush")
	h.linked = s.linked
	h.statuses = d.get("statuses", [])
	h.no_tier = true
	h.boss_cap = 0.01
	m.sim.hit(h)
