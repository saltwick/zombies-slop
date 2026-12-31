class_name Slides
extends SimModule
## Water slides (world/slide_path.gd): who is in the tube, zombies on their way down and up, and what happens when somebody slides into them.
## Players move themselves (client/slide_ride.gd), this only reads where they are. Zombies in a tube belong to this module: the brains leave them alone
## (z.climb has "tube"), and whatever takes their climb away from them (a shove, a stun, a spell) only makes them lose their grip.
## Numbers: data/slides.json. Event slide{id, n, way: "out"}: something came out at the bottom.

class Rider extends RefCounted:
	var q: SlidePath
	var s: float
	var v: float = 0.0                # m/s along the tube, + = down
	var bit_t: float = 0.0            # the next bite may land after this

class Run extends RefCounted:
	var q: SlidePath
	var z: Zom
	var s: float
	var v: float
	var ang: float = 0.0
	var lane: float                   # its own place on the wall, so that they do not all lie on one line
	var up: bool
	var from: Vector3                 # hops in from here
	var t: float = 0.0
	var think_t: float
	var hit_t: float = 0.0            # cannot be bowled over again before this
	var link: Dictionary

const GRAVITY := 18.0

var riders: Dictionary[int, Rider] = {}
var runs: Dictionary[int, Run] = {}
var _out: Dictionary[int, float] = {}     # player -> until when it bowls over whoever stands at the exit
var _out_dir: Dictionary[int, Vector3] = {}
var _z: Dictionary
var _b: Dictionary
var _r: Dictionary
var _splash_t: float = 0.0
var longest: float = 0.0                  # seconds in a tube so far, for tests

func setup() -> void:
	_z = Data.row("slides", "zombies")
	_b = Data.row("slides", "bowling")
	_r = Data.row("slides", "ride")

func reset(_phase: String) -> void:
	riders.clear()
	runs.clear()
	_out.clear()
	_out_dir.clear()
	longest = 0.0

func on_leave(p: SimPlayer) -> void:
	riders.erase(p.id)
	_out.erase(p.id)
	_out_dir.erase(p.id)

func tick(dt: float) -> void:
	if sim.grid.slides.is_empty():
		return
	_players(dt)
	for id: int in runs.keys():
		var run: Run = runs[id]
		if run.z.gone or sim.zombies.get(id) != run.z:
			runs.erase(id)
		else:
			_move(run, dt)
	for pid: int in riders:
		_bowl(sim.players[pid], riders[pid])
	for pid: int in _out.keys():
		if sim.now > _out[pid] or not sim.players.has(pid):
			_out.erase(pid)
			_out_dir.erase(pid)
		else:
			_strike(sim.players[pid])

# ---- players
func _players(dt: float) -> void:
	for p: SimPlayer in sim.active():
		var r: Rider = riders.get(p.id)
		var s: float = -1.0
		var q: SlidePath = null
		for each: SlidePath in sim.grid.slides:
			s = each.inside(p.pos)
			if s >= 0.0:
				q = each
				break
		if q != null and q.is_jammed(sim.grid):
			riders.erase(p.id)
			if sim.grid.blocked(p.pos, 0.4):
				sim.teleport(p, q.outside(sim.grid, s), p.yaw)
			continue
		if q == null or p.dead:
			if r != null:
				riders.erase(p.id)
				if r.v > 4.0 and r.s > r.q.length - 3.0:
					_out[p.id] = sim.now + 0.5
					_out_dir[p.id] = r.q.flat_dir(r.q.length)
					_splash(r.q, 3)
			continue
		if r == null or r.q != q:
			r = Rider.new()
			r.q = q
			r.s = s
			riders[p.id] = r
		if absf(s - r.s) < 4.0: # further is a Blip
			r.v = lerpf(r.v, (s - r.s) / dt, 0.5)
		r.s = s
		# There is no floor to walk to in here. Zombies wait where the rider comes out, and those at the top jump in after it.
		p.node = q.foot_node

func in_tube(p: SimPlayer) -> bool:
	return riders.has(p.id)

# ---- zombies
## Called by the brain when its next step is the way through a slide. False = not a slide of mine.
func enter(z: Zom, b: AiBrain, way: AiMap.Way, from: int, now: float) -> bool:
	for q: SlidePath in sim.grid.slides:
		if (q.top_node != from and q.foot_node != from) or way.to.distance_squared_to(q.top_at if q.foot_node == from else q.foot_at) > 9.0:
			continue
		if q.is_jammed(sim.grid):
			return false # a cached route from before the jam
		var down: bool = q.top_node == from
		if now < way.busy_t:
			z.state = E.ZS.CHASE
			z.stuck_t = now
			return true # wait in line
		way.busy_t = now + float(_z["gap_down" if down else "gap"])
		add(z, q, 0.3 if down else q.length - 0.3, not down)
		b.coast = 0
		b.has_spot = false
		return true
	return false

## Puts a zombie into a tube.
func add(z: Zom, q: SlidePath, s: float, up: bool) -> Run:
	var run := Run.new()
	run.q = q
	run.z = z
	run.s = s
	run.up = up
	run.from = z.pos
	run.v = 0.0 if up else 5.0
	run.lane = deg_to_rad(float(_z["wide"])) * (float((z.id * 7) % 11) / 5.0 - 1.0)
	run.think_t = sim.now + float(_z["rethink"]) * (1.0 + float(z.id % 8) / 8.0)
	run.link = {"tube": q.id}
	runs[z.id] = run
	return run

func _slick(q: SlidePath) -> float:
	return 1.3 if q.row.get("waxed", false) else 1.0

func _move(run: Run, dt: float) -> void:
	var z: Zom = run.z
	var q: SlidePath = run.q
	if q.is_jammed(sim.grid):
		_free(run)
		(sim.module("zombies") as ZombiesModule).map.land(z, q.outside(sim.grid, run.s))
		z.state = E.ZS.CHASE
		return
	if run.t > 0.0 and z.pos.distance_squared_to(q.floor_at(run.s, run.ang)) > 9.0: # somebody took it out of here
		runs.erase(z.id)
		if z.climb == run.link:
			z.climb = {}
		return
	if z.climb != run.link and run.t > 0.0: # shoved, stunned, thrown: it slips
		run.up = false
	z.climb = run.link
	z.atk = {}
	z.vel = Vector3.ZERO
	z.knock_t = 0.0
	z.stuck_t = sim.now
	z.far_t = sim.now
	z.state = E.ZS.CLIMB
	run.t += dt
	longest = maxf(longest, run.t)
	if z.held or z.tiny or z.stun_t > sim.now:
		run.up = false
	if run.up and sim.now >= run.think_t:
		run.think_t = sim.now + float(_z["rethink"])
		run.up = _still_up(run)
	var slick: float = _slick(q)
	if run.up:
		var want: float = clampf(z.speed * float(_z["up_share"]) / slick, float(_z["up_min"]), float(_z["up_max"])) * z.slow
		run.v = move_toward(run.v, -want, 12.0 * dt)
		run.ang = lerpf(run.ang, run.lane, minf(1.0, 4.0 * dt))
		_bite(run)
	else:
		var want: float = float(_z["down"]) * slick * (1.0 + float(_z["down_spread"]) * (float((z.id * 5) % 9) / 4.0 - 1.0))
		run.v += (want - run.v) * minf(1.0, dt * (1.6 if run.v < want else 0.7))
		var lean: float = -atan(run.v * run.v * q.bend(run.s) * float(_r["swing"]) / GRAVITY)
		run.ang += (lean + run.lane * 0.5 - run.ang) * minf(1.0, 5.0 * dt)
	run.s += run.v * dt
	if run.s >= q.length - 0.1:
		_come_out(run)
		return
	if run.s <= 0.2 and run.up:
		_top(run)
		return
	run.s = maxf(run.s, 0.2)
	z.pos = q.floor_at(run.s, run.ang)
	var hop: float = float(_z["hop"])
	if run.t < hop:
		var u: float = run.t / hop
		z.pos = run.from.lerp(z.pos, u) + Vector3.UP * sin(u * PI) * 0.5
	var d: Vector3 = q.dir(run.s) * (-1.0 if run.up else 1.0)
	z.yaw = atan2(d.x, d.z)
	z.node = q.top_node if run.s < q.length * 0.5 else q.foot_node
	z.ok_pos = q.foot_at

## Is climbing on still the better way to its victim? A player who slid past is behind it now.
func _still_up(run: Run) -> bool:
	var z: Zom = run.z
	var m: ZombiesModule = sim.module("zombies")
	z.tgt = m.pick_target(z)
	if z.tgt == null:
		return false
	var r: Rider = riders.get(z.tgt.id)
	if r != null and r.q == run.q:
		return r.s < run.s
	if run.q.is_jammed(sim.grid):
		return false
	var goal: int = z.tgt.node
	if goal < 0:
		return true
	var up: float = sim.nav.dist(goal, run.q.top_node) + run.s / float(_z["up"]) * 1.2
	var down: float = sim.nav.dist(goal, run.q.foot_node) + (run.q.length - run.s) / float(_z["down"]) * 1.2
	return up < down + float(_z["give_up"])

func _bite(run: Run) -> void:
	for pid: int in riders:
		var r: Rider = riders[pid]
		if r.q != run.q or absf(r.s - run.s) > float(_z["bite"]) or absf(r.v) > float(_z["bite_speed"]) or sim.now < run.z.atk_t:
			continue
		run.z.atk_t = sim.now + float(_z["bite_every"])
		run.z.state = E.ZS.ATTACK
		sim.damage_player(sim.players[pid], run.z.dmg, run.z.pos, ZombiesModule.SWING)

func _top(run: Run) -> void:
	var q: SlidePath = run.q
	_free(run)
	var at: Vector3 = q.top_at
	at.y = sim.grid.floor_at(at)
	_hop(run.z, at, q.top_node, 0.35, 0.3)

func _come_out(run: Run) -> void:
	var q: SlidePath = run.q
	var z: Zom = run.z
	_free(run)
	_splash(q, 1)
	var d: Vector3 = q.flat_dir(q.length)
	var side: Vector3 = d.cross(Vector3.UP)
	var far: float = clampf(run.v * 0.24, 0.6, 3.4) * (0.75 + 0.5 * float((z.id * 3) % 7) / 6.0)
	var at: Vector3 = q.foot_at
	for k: int in 6:
		var off: float = (float((z.id * 5 + k * 4) % 9) / 8.0 - 0.5) * 2.0 * float(_z["heap_out"]) * (1.0 - k * 0.15)
		var try: Vector3 = q.foot_at + d * maxf(0.0, far - k * 0.5) + side * off * minf(1.0, far * 0.4)
		if sim.grid.node_at(try) >= 0 and not sim.grid.blocked(Vector3(try.x, sim.grid.floor_at(try), try.z), 0.4):
			at = try
			break
	at.y = sim.grid.floor_at(at)
	_hop(z, at, sim.grid.node_at(at), 0.4, 0.45)
	z.climb["stun"] = float(_z["heap"]) * (0.7 + 0.6 * float(z.id % 5) / 4.0)

func _free(run: Run) -> void:
	runs.erase(run.z.id)
	run.z.climb = {}
	var b: AiBrain = (sim.module("zombies") as ZombiesModule).brain_of(run.z)
	b.coast = 0
	b.has_spot = false
	b.near_t = sim.now
	run.z.aim_t = 0.0
	run.z.tgt_t = 0.0
	run.z.last_pos = run.z.pos

func _hop(z: Zom, to: Vector3, node: int, secs: float, high: float) -> void:
	z.climb = {"link": "toss", "a": z.pos, "b": to, "n": node, "t": 0.0, "secs": secs, "up": high}

func _splash(q: SlidePath, n: int) -> void:
	if sim.now >= _splash_t or n > 1:
		_splash_t = sim.now + 0.12
		sim.ev("slide", {"id": q.id, "n": n, "way": "out"})

# ---- bowling
## A player who slides into zombies takes them along.
func _bowl(p: SimPlayer, r: Rider) -> void:
	if absf(r.v) < 2.0 or runs.is_empty():
		return
	for id: int in runs.keys():
		var run: Run = runs[id]
		if run.q != r.q or r.v < 0.0 or run.v > r.v + 0.5:
			continue
		var gap: float = run.s - r.s
		if gap < -0.6 or gap > float(_b["reach"]) + r.v * 0.05:
			continue
		run.up = false
		run.v = maxf(run.v, r.v * 1.06 + 0.8)
		run.s = maxf(run.s, r.s + 0.5)
		if sim.now >= run.hit_t:
			run.hit_t = sim.now + float(_b["again"])
			sim.hit(Hooks.hit_k(sim, run.z, p, float(_b["k"]), ["melee", "slide"], 0.0, "melee"))

## Whoever stands where the rider flies out.
func _strike(p: SimPlayer) -> void:
	var d: Vector3 = _out_dir[p.id]
	for z: Zom in sim.near(p.pos + d * 0.6, float(_b["mouth"])):
		if z.gone or z.big or z.outside() or z.stun_t > sim.now or not z.climb.is_empty() or absf(z.pos.y - p.pos.y) > 2.2:
			continue
		var way: Vector3 = (z.pos - p.pos)
		way.y = 0.0
		sim.shove(z, (d + way.normalized() * 0.7).normalized(), float(_b["shove"]), 0.35, float(_b["stun"]))
		sim.hit(Hooks.hit_k(sim, z, p, float(_b["k"]), ["melee", "slide"], 0.0, "melee"))

# ---- bots have no client to slide for them
## True while the slide carries this bot. `next` = where it wants to go.
func carry(p: SimPlayer, next: int, dt: float) -> Vector3:
	var r: Rider = riders.get(p.id)
	if r != null:
		var s: float = r.s + clampf(absf(r.v) + 3.0 * dt, float(_r["start"]), float(_r["max"]) * 0.85) * dt
		return r.q.floor_at(s) if s < r.q.length - 0.2 else r.q.foot_at + r.q.flat_dir(r.q.length) * 0.6
	for q: SlidePath in sim.grid.slides:
		if p.node == q.top_node and next == q.foot_node and not q.is_jammed(sim.grid):
			return q.floor_at(0.4)
	return Vector3.INF
