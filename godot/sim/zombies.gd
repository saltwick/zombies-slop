class_name ZombiesModule
extends SimModule
## Zombie brains: one update per zombie per tick. Port of updateZombie in ../server/ai.js.
## Where to walk: ai_steer.gd. Keeping bodies apart: ai_crowd.gd. The map as the brains see it: ai_map.gd.
## Special types (boss, llama, dummy) plug in with register(); their `brain(z, b, t, d, dt)` returns true when busy.

const SWING: PackedStringArray = ["zombie", "melee"]

var map := AiMap.new()
var steer := AiSteer.new()
var crowd := AiCrowd.new()
var moves := AiMoves.new()
var brains: Dictionary[int, AiBrain] = {}
var decoys: Array = []        # {pos, end, node}: Blip cut-outs and friends. Add with add_decoy(). Shared with sim.decoys if there is one
var last_usec: int = 0        # time of the last tick, for tests and the dev panel
var part_usec := Vector3i.ZERO # the same split into fields, thinking, crowding

var _special: Dictionary[String, SimModule] = {}
var _c: Dictionary            # data/ai.json
var _defs: Dictionary = {}
var _swing_end: float
var _slack: float
var _high: float
var _creep: float
var _retarget: float
var _stuck_after: float
var _far: float
var _far_after: float
var _idle_after: float
var _coast_far: float
var _clean: int = 0
var _shared: bool = false

func dispose() -> void:
	# Registered brains and the movement helper both point back to us.
	_special.clear()
	brains.clear()
	crowd = null
	moves = null

func setup() -> void:
	_c = Data.t("ai")
	_defs = Data.t("zombies")
	var a: Dictionary = _c["attack"]
	_swing_end = float(a["swing_end"])
	_slack = float(a["slack"])
	_high = float(a["high"])
	_creep = float(a["creep"])
	_retarget = float(_c["think"]["retarget"])
	_stuck_after = float(_c["stuck"]["after"])
	_far = float(_c["stuck"]["far"])
	_far_after = float(_c["stuck"]["far_after"])
	_idle_after = float(_c["stuck"]["idle_after"])
	_coast_far = float(_c["think"]["coast_far"])
	_shared = sim.get("decoys") is Array
	if _shared:
		decoys = sim.get("decoys")
	map.setup(sim)
	steer.setup(sim, map, _c)
	moves.setup(self, _c)

func reset(_phase: String) -> void:
	brains.clear()
	decoys.clear()
	steer.reset()
	crowd.reset()
	map.setup(sim)
	map.reset_windows()

func register(ty: String, m: SimModule) -> void:
	_special[ty] = m

## Zombies near `pos` go for this spot instead of a player, for a while.
func add_decoy(pos: Vector3, seconds: float, reach: float = 0.0) -> void:
	decoys.append({"pos": pos, "end": sim.now + seconds, "node": sim.grid.node_at(pos), "r": reach if reach > 0.0 else float(_c["decoy"]["range"])})

func brain_of(z: Zom) -> AiBrain:
	var b: AiBrain = brains.get(z.id)
	if b != null:
		return b
	b = AiBrain.new()
	var body: Dictionary = _c["body"]
	b.rad = float(body.get(z.ty, minf(z.radius, float(body["max"]))))
	b.wide = b.rad > 0.62
	b.ring = float(_c["ring"].get(z.ty, _c["ring"]["default"]))
	b.windup = float(_c["windup"].get(z.ty, _c["windup"]["default"]))
	var d: Dictionary = _defs.get(z.ty, {})
	b.reach = float(d.get("reach", 1.5))
	b.gap = float((_c["attack"]["gap"] as Dictionary).get(z.ty, 0.0))
	b.rate = float(d.get("rate", 1.1))
	b.spitter = d.has("spit") or z.ty == "spitter"
	b.special = _special.get(z.ty)
	b.side = 1.0 if z.id & 1 else -1.0
	b.flank = z.id % int(_c["flank"]["share"]) == 0
	b.near_t = sim.now
	brains[z.id] = b
	return b

func tick(dt: float) -> void:
	var t0: int = Time.get_ticks_usec()
	map.sync()
	if _shared:
		decoys = sim.get("decoys")
	for i: int in range(decoys.size() - 1, -1, -1):
		if sim.now >= float(decoys[i]["end"]):
			decoys.remove_at(i)
	steer.begin()
	crowd.begin()
	var t1: int = Time.get_ticks_usec()
	var now: float = sim.now
	for z: Zom in sim.bodies():
		if z.gone:
			continue
		if z.held:
			z.stuck_t = now
			z.far_t = now
			continue
		var b: AiBrain = brains.get(z.id)
		if b == null:
			b = brain_of(z)
		if b.coast > 0 and z.knock_t <= 0.0 and z.stun_t <= now and not z.tiny:
			b.coast -= 1
			z.pos += b.step
			crowd.add(z, b)
			continue
		_think(z, b, dt * z.slow, now)
		if z.gone:
			continue
		if not z.pos.is_finite():
			push_error("zombie %s lost its position" % z.ty)
			z.pos = z.ok_pos if z.ok_pos.is_finite() else Vector3.ZERO
			relocate(z)
		if z.state != E.ZS.SPAWN and z.win.is_empty() and z.hop.is_empty() and z.climb.is_empty() and z.speed > 0.0:
			if z.tiny:
				map.fit(z, b.rad, dt)
			else:
				crowd.add(z, b)
	var t2: int = Time.get_ticks_usec()
	crowd.solve(dt, sim.standing(), map, sim.rng)
	_clean += 1
	if _clean > 100: # brains of the dead
		_clean = 0
		for id: int in brains.keys():
			if not sim.zombies.has(id):
				brains.erase(id)
	var t3: int = Time.get_ticks_usec()
	last_usec = t3 - t0
	part_usec = Vector3i(t1 - t0, t2 - t1, t3 - t2)

func _think(z: Zom, b: AiBrain, dt: float, now: float) -> void:
	if z.state == E.ZS.SPAWN:
		if now >= z.rise_t:
			z.state = E.ZS.CHASE
			notice(b, now)
		return
	if z.climb.has("tube") or z.climb.has("lift"): # in a water slide or on top of a wall that rises: sim/slides.gd, sim/ice_walls.gd move it
		return
	if z.speed <= 0.0: # hearts
		z.state = E.ZS.CHASE
		return
	if z.knock_t > 0.0:
		z.knock_t -= dt
		map.keep_in(z, z.knock_v * dt, b.rad)
		z.knock_v *= 1.0 - minf(1.0, 4.0 * dt)
	if not z.hop.is_empty():
		moves.vault(z, b, dt)
		return
	if not z.win.is_empty():
		moves.window(z, b, now)
		return
	if z.stun_t > now:
		z.state = E.ZS.STUN
		z.atk = {}
		z.climb = {}
		return
	if not z.climb.is_empty():
		if z.climb.has("link"):
			moves.link(z, b, dt)
		else:
			moves.climb(z, b, dt)
		return
	if z.tiny or (z.status_bits != 0 and z.status.has("blinded")):
		moves.wander(z, b, dt, now)
		return
	# who is it after
	if now >= z.tgt_t or (z.tgt == null and b.decoy.is_empty()) or (z.tgt != null and not z.tgt.alive()) or (not b.decoy.is_empty() and now >= b.decoy.end):
		_retarget_now(z, b, now)
	var t: SimPlayer = z.tgt
	var g: AiSteer.Goal = null
	if not b.decoy.is_empty():
		g = steer.decoy_goal(b.decoy)
	elif t != null:
		g = steer.goal_of(t)
	if g == null:
		z.state = E.ZS.CHASE
		z.stuck_t = now
		z.far_t = now
		z.vel = Vector3.ZERO
		return
	var dx: float = g.pos.x - z.pos.x
	var dz: float = g.pos.z - z.pos.z
	var d: float = sqrt(dx * dx + dz * dz)
	var dy: float = absf(g.pos.y - z.pos.y)
	if b.special != null and t != null and b.special.call("brain", z, b, t, d, dt):
		z.stuck_t = now
		z.far_t = now
		z.last_pos = z.pos
		return
	if not z.atk.is_empty():
		_swing(z, b, g, dx, dz, d, dy, dt, now)
		return
	if now < b.react_t:
		z.state = E.ZS.CHASE
		turn(z, atan2(dx, dz), dt * 0.5)
		return
	if now >= z.atk_t and _attack(z, b, g, dx, dz, d, dy, now):
		return
	_walk(z, b, g, dx, dz, d, dy, dt, now)

func notice(b: AiBrain, now: float) -> void:
	var th: Dictionary = _c["think"]
	b.react_t = now + sim.rng.randf_range(float(th["react_min"]), float(th["react_max"]))

func _retarget_now(z: Zom, b: AiBrain, now: float) -> void:
	z.tgt_t = now + _retarget
	var before: SimPlayer = z.tgt
	z.tgt = pick_target(z)
	b.decoy = {}
	if not decoys.is_empty() and not z.big:
		var best: float = INF
		for q: Dictionary in decoys:
			var k: float = z.pos.distance_to(q["pos"])
			if k < best and k < float(q.get("r", _c["decoy"]["range"])) and (q.has("hits") or z.tgt == null or k - float(_c["decoy"]["bias"]) < z.pos.distance_to(z.tgt.pos)):
				best = k
				b.decoy = q
	if z.tgt != before:
		z.aim_t = 0.0
		if before != null and z.tgt != null and not z.big:
			notice(b, now) # a moment to understand that the snack changed

func pick_target(z: Zom) -> SimPlayer:
	var best: SimPlayer = null
	var bd: float = INF
	for p: SimPlayer in sim.standing():
		if not sim.targetable(p, z):
			continue
		var d: float = Vector2(p.pos.x - z.pos.x, p.pos.z - z.pos.z).length() + absf(p.pos.y - z.pos.y) * 1.5 - (2.0 if p == z.tgt else 0.0)
		if d < bd:
			bd = d
			best = p
	return best

static func turn(z: Zom, want: float, dt: float) -> void:
	z.yaw += angle_difference(z.yaw, want) * minf(1.0, dt * 10.0)

# ---- fighting ----
func _attack(z: Zom, b: AiBrain, g: AiSteer.Goal, dx: float, dz: float, d: float, dy: float, now: float) -> bool:
	var reach: float = b.reach
	if b.spitter:
		if d > float(_c["spit"]["min"]) and g.p != null:
			if d < reach and now >= z.los_t:
				z.los_t = now + float(_c["spit"]["retry"])
				var from := Vector3(z.pos.x, z.pos.y + 1.5, z.pos.z)
				var to := Vector3(dx, g.pos.y + 1.2 - from.y, dz)
				var l: float = to.length()
				if sim.grid.ray(from, to / l, l) >= l - 0.02:
					var wait: float = float(_c["windup"]["spit"])
					z.atk = {"at": now + wait, "end": now + wait + 0.5, "spit": true, "done": false}
					z.atk_t = now + b.rate
					return true
			return false
		reach = float(_c["spit"]["close_reach"])
	if d >= reach or dy >= 2.2:
		return false
	if not z.big and g.swings >= g.limit:
		return false # enough arms in the way already: push closer and look for a gap
	if (g.p != null and not sim.targetable(g.p, z)) or not map.touching(z.node, g.want, z.pos, g.pos):
		z.atk_t = now + 0.3
		return false
	if b.gap > 0.0: # a pack takes turns
		if now < g.bite_t:
			return false
		g.bite_t = now + b.gap
	z.atk = {"at": now + b.windup, "end": now + b.windup + _swing_end, "spit": false, "done": false}
	z.atk_t = now + maxf(b.rate, b.windup + 0.3)
	b.goal = g
	g.count += 1
	g.swings += 1
	return true

func _swing(z: Zom, b: AiBrain, g: AiSteer.Goal, dx: float, dz: float, d: float, dy: float, dt: float, now: float) -> void:
	var a: Dictionary = z.atk
	z.state = E.ZS.ATTACK
	z.stuck_t = now
	turn(z, atan2(dx, dz), dt)
	var done: bool = a["done"]
	if not done and not a["spit"]:
		g.count += 1 # only raised arms take up a slot: at most a few at once, but the crowd stays as dangerous
	if not done and now >= float(a["at"]):
		a["done"] = true
		if a["spit"]:
			if g.p != null:
				AiAttacks.spit(sim, z, g.p.pos, z.dmg)
		elif g.p != null and d < b.reach + _slack and dy < _high:
			sim.damage_player(g.p, z.dmg, z.pos, SWING)
		elif b.decoy.has("hits") and d < b.reach + _slack and dy < _high:
			b.decoy.hits -= 1
			if b.decoy.hits <= 0:
				b.decoy.end = now
	if now >= float(a["end"]):
		z.atk = {}
	elif not a["spit"] and not done and d > b.ring + 0.1:
		var k: float = z.speed * _creep * dt / d
		z.pos.x += dx * k
		z.pos.z += dz * k

# ---- walking ----
func _walk(z: Zom, b: AiBrain, g: AiSteer.Goal, dx: float, dz: float, d: float, dy: float, dt: float, now: float) -> void:
	z.state = E.ZS.CHASE
	if now >= z.aim_t or b.from_node != z.node or b.goal != g:
		steer.choose(z, b, g, now)
	if b.has_spot:
		if now >= b.pace_t:
			var pc: Dictionary = _c["pace"]
			b.pace_t = now + sim.rng.randf_range(float(pc["every_min"]), float(pc["every_max"]))
			b.pace = 1.0 + (sim.rng.randf() - 0.5) * float(pc["spread"])
		var sp: float = z.speed * b.pace
		var to: Vector3 = b.spot
		if b.follow:
			to = steer.flank_spot(z, b, g, dx, dz, d)
		elif b.next_node >= 0:
			if not map.is_step(z.node, b.next_node):
				if moves.start_link(z, b, z.node, b.next_node, now):
					return
			elif moves.start_climb(z, b, b.next_node):
				return
		var p: Vector3 = z.pos
		var way := Vector3(to.x - p.x, 0.0, to.z - p.z)
		var ad: float = way.length()
		var gap: float = ad - b.ring if b.follow else ad
		var step := Vector3.ZERO
		if gap > 0.05:
			way /= ad
			var vel: Vector3 = z.vel
			vel += (way - vel) * minf(1.0, dt * 9.0 * b.rested)
			z.vel = vel
			step = vel * minf(gap, sp * dt)
			turn(z, atan2(way.x, way.z), dt * b.rested)
			if b.follow and gap < 1.6 and d > b.reach: # the second row circles to find a gap
				var c: float = b.side * minf(sp, 2.0) * 0.6 * dt
				step.x += way.z * c
				step.z -= way.x * c
		else:
			turn(z, atan2(dx, dz), dt * b.rested)
			if b.follow and d > b.reach - 0.1 and gap > -0.4: # shut out by those who swing: shuffle around
				var c: float = b.side * minf(sp, 2.0) * 0.3 * dt / maxf(d, 0.1)
				step.x += dz * c
				step.z -= dx * c
		z.pos = p + step
		b.rested = 1.0
		if not z.big and (b.follow or gap > sp * 0.25): # full thoughts at 10 Hz are plenty, at 5 Hz when nobody is near
			b.step = step
			b.coast = 3 if d > _coast_far else 1
			b.rested += b.coast
	elif b.fire_t > 0.0:
		turn(z, atan2(dx, dz), dt)
	if z.big and z.ty == "boss":
		return
	# stuck or hopelessly far away: come back out of a nearer hole
	var mx: float = z.pos.x - z.last_pos.x
	var mz: float = z.pos.z - z.last_pos.z
	if mx * mx + mz * mz > 0.49 or (d < 3.5 and dy < 2.0):
		z.last_pos = z.pos
		z.stuck_t = now
	if z.path_d < _far:
		z.far_t = now
	if now - z.stuck_t > _stuck_after or now - z.far_t > _far_after or now - b.near_t > _idle_after:
		b.near_t = now
		relocate(z)

func relocate(z: Zom) -> void:
	var b: AiBrain = brains.get(z.id)
	if b != null and b.special != null and b.special.has_method("relocate"):
		b.special.call("relocate", z)
		return
	var sp: SimModule = sim.module("spawner")
	if sp != null:
		sp.call("relocate", z)

## Forget everything: it stands somewhere else now.
func forget(z: Zom) -> void:
	var b: AiBrain = brain_of(z)
	b.win = null
	b.has_spot = false
	b.near_d = INF
	b.near_t = sim.now
	b.coast = 0
	b.goal = null
	b.decoy = {}
	b.fire_t = 0.0
	b.brave_t = 0.0
	z.win = {}
	z.hop = {}
	z.climb = {}
	z.atk = {}
	z.tgt = null
	z.tgt_t = 0.0
	z.aim_t = 0.0
	z.vel = Vector3.ZERO
	z.knock_t = 0.0
	z.path_d = 0.0

## How hard this difficulty hits, for attacks with fixed numbers.
func cruelty() -> float:
	var d: Variant = sim.diff.get("data") if sim.diff != null else null
	return float((d as Dictionary).get("cruelty", 1.0)) if d is Dictionary else 1.0

func dev_info() -> Dictionary:
	return {"usec": last_usec, "parts": part_usec, "pairs": crowd.pairs, "brains": brains.size()}
