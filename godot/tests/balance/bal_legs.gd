extends RefCounted
## Where a bot goes: errands, friends on the floor, and away from zombies. Looks a few seconds ahead over the walking graph (bal_ways.gd):
## which cells can I reach before anybody else, which of them has room and a way on.

const BODY := 0.3
const MOST := 190                # cells looked at per plan

var bot: RefCounted
var sim: Sim
var p: SimPlayer
var ways: RefCounted
var flags: int = 0
var sprinting: bool = false
var heading := Vector3.ZERO      # which way I last went
var fleeing: bool = false
var flee_since: float = 0.0
var path: Array[int] = []
var goal: Dictionary = {}        # nodes that will do, {} = nowhere special
var goal_key: String = ""
var plan_t: float = 0.0
var stuck: float = 0.0
var stuck_n: int = 0
var air_end: float = 0.0
var hop: Dictionary = {}         # on a ladder, slide...: {to, v}
var helping: int = -1
var dodge_dir := Vector3.ZERO
var dodge_at: float = 0.0
var dodge_end: float = 0.0
var ran: float = 0.0             # seconds spent running away

func _init(b: RefCounted) -> void:
	bot = b
	sim = b.sim
	p = b.p
	ways = b.team["ways"]

func stop() -> void:
	path.clear()
	hop = {}
	plan_t = 0.0

func dodge(dir: Vector3, wait: float, secs: float) -> void:
	dodge_dir = dir
	dodge_at = sim.now + wait
	dodge_end = dodge_at + secs

func jumping() -> bool:
	return sim.now < air_end

func here() -> int:
	return sim.nav.standing(p.node) if p.node >= 0 else -1

func arrived() -> bool:
	return goal.has(p.node) or goal.has(here())

func tick(dt: float) -> void:
	flags = 0
	sprinting = false
	if bot.magic.steers(): # a spell moves me
		return
	if not hop.is_empty():
		_ride(dt)
		return
	if sim.now >= dodge_at and sim.now < dodge_end:
		var next: Vector3 = sim.grid.slide(p.pos, dodge_dir * _speed(true) * dt, BODY, 1.8, 0.8)
		next.y = sim.grid.floor_at(next, 0.8)
		if next.y > p.pos.y - 1.0:
			p.pos = next
			sim.module("players").call("set_node", p)
		plan_t = 0.0
		sprinting = true
		flags |= int(E.F["SPRINT"])
		return
	var s: Dictionary = bot.skill
	var closing: float = float(s["flee"]) * (1.0 + 0.12 * mini(bot.near5, 8))
	if bot.near5 <= 1: # one alone gets shot in the face
		closing *= 0.5
	if p.hp < p.max_hp * 0.55:
		closing *= 1.7
	if not fleeing and bot.ttc < closing and not bot.purse.brave(bot.ttc):
		fleeing = true
		flee_since = sim.now
		plan_t = minf(plan_t, sim.now + 0.12)
	elif fleeing and sim.now - flee_since > 0.5 and bot.ttc > float(s["rest"]) + (0.6 if bot.near5 > 3 else 0.0):
		fleeing = false
		plan_t = 0.0
	_friend()
	if helping >= 0:
		var q: SimPlayer = sim.players.get(helping)
		if q != null and Vector2(q.pos.x - p.pos.x, q.pos.z - p.pos.z).length() < 2.2 and absf(q.pos.y - p.pos.y) < 2.0:
			if minf(bot.ttc, bot.fast) > 0.35 or q.bleed < 6.0 or q.rev > 0.6:
				if p.reviving != q.id:
					bot.say({"t": "revive", "id": q.id, "on": true})
				path.clear()
				return
	if p.reviving >= 0:
		bot.say({"t": "revive", "id": p.reviving, "on": false})
	if fleeing:
		ran += dt
		if sim.now >= plan_t:
			plan_t = sim.now + float(s["plan"]) * bot.rng.randf_range(0.8, 1.2)
			path = _escape(_speed(true), float(s["see"]))
			if bot.chance(float(s["slip"])):
				path.clear()
		_walk(_speed(true), dt)
		sprinting = true
		flags |= int(E.F["SPRINT"])
		return
	var near_foe: bool = not bot.threats.is_empty() and bot.threats[0].d < (7.5 if not bot.purse.close_up else 2.0) and not bot.threats[0].z.outside()
	var errand: bool = not goal.is_empty() and not arrived()
	if near_foe and not (errand and bot.ttc > 1.6):
		if sim.now >= plan_t:
			plan_t = sim.now + float(s["plan"]) * 1.6 * bot.rng.randf_range(0.8, 1.2)
			path = _escape(_speed(false), float(s["see"]))
		_walk(_speed(false), dt)
		if bot.purse.jumps and not jumping() and chance_jump():
			air_end = sim.now + 0.7
	elif errand:
		if sim.now >= plan_t or path.is_empty():
			plan_t = sim.now + 2.0
			path = _route(goal)
		var run: bool = bot.foe == null or bot.threats.is_empty() or bot.threats[0].d > 10.0
		sprinting = run
		if run:
			flags |= int(E.F["SPRINT"])
		_walk(_speed(run), dt)
	elif goal.is_empty() and ways.camp >= 0:
		if sim.now >= plan_t:
			plan_t = sim.now + 3.0
			path = _route({} if here() == ways.camp else {ways.camp: true})
		_walk(_speed(false), dt)
	if jumping():
		flags |= int(E.F["AIR"])

func chance_jump() -> bool:
	return bot.chance(0.12)

func _speed(run: bool) -> float:
	var v: float = p.stats.value("move_speed", 8.0 if run else 5.2)
	if not run:
		v *= 0.9 # half of it backwards or sideways
	var w: Dictionary = p.weapon()
	if not w.is_empty():
		v *= float(Guns.def(w["id"]).get("walk", 1.0))
	return minf(v * bot.magic.on_patch("speed"), 13.0)

## The path to one of these nodes through doors that are open. What a zombie does on the way is found out on the way.
func _route(to: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var from: int = here()
	if from < 0 or to.is_empty():
		return out
	var back: Dictionary = {from: -1}
	var dist: Dictionary = {from: 0.0}
	var buckets: Array = [[from]]
	var b: int = 0
	var end: int = -1
	while b < buckets.size() and end < 0:
		if buckets[b] != null:
			for a: int in buckets[b]:
				var d: float = dist[a]
				if int(d) != b:
					continue
				if to.has(a):
					end = a
					break
				var next: PackedInt32Array = ways.open_now[a]
				var cost: PackedFloat32Array = ways.open_cost[a]
				for i: int in next.size():
					var nd: float = d + cost[i]
					if nd < float(dist.get(next[i], INF)):
						dist[next[i]] = nd
						back[next[i]] = a
						var at: int = int(nd)
						while buckets.size() <= at:
							buckets.append(null)
						if buckets[at] == null:
							buckets[at] = []
						buckets[at].append(next[i])
		b += 1
	while end >= 0 and end != from:
		out.push_front(end)
		end = back[end]
	return out

## The best way out within `see` seconds.
func _escape(speed: float, see: float) -> Array[int]:
	var from: int = here()
	var none: Array[int] = []
	if from < 0:
		return none
	var ts: Array = []           # [x, z, y, v]
	var seen: Dictionary = {}
	for t: RefCounted in bot.threats:
		if t.v < 0.2 or t.z.gone or t.z.outside() or t.z.tiny:
			continue
		var key: int = int(t.pos.x / 1.5) * 1000 + int(t.pos.z / 1.5)
		if seen.has(key):
			continue
		seen[key] = true
		ts.append([t.pos.x, t.pos.z, t.pos.y, t.v])
		if ts.size() >= 14:
			break
	var danger: Array = bot.magic.bad_ground()
	var sp: float = speed * 0.5
	var goal_at: Vector3 = Vector3.INF
	if not goal.is_empty():
		goal_at = ways.mid[goal.keys()[0]]
	elif ways.camp >= 0:
		goal_at = ways.mid[ways.camp]
	var dist: Dictionary = {from: 0.0}
	var back: Dictionary = {from: -1}
	var low: Dictionary = {from: 9.0}
	var buckets: Array = [[from]]
	var b: int = 0
	var looked: int = 0
	var best: float = -INF
	var end: int = -1
	while b < buckets.size() and looked < MOST:
		if buckets[b] != null:
			for a: int in buckets[b]:
				var d: float = dist[a]
				if int(d) != b:
					continue
				looked += 1
				var at: Vector3 = ways.mid[a]
				var t: float = d / sp
				var gap: float = 12.0
				for z: Array in ts:
					var dx: float = at.x - z[0]
					var dz: float = at.z - z[1]
					var g: float = sqrt(dx * dx + dz * dz) + absf(at.y - z[2]) * 1.5 - z[3] * t
					if g < gap:
						gap = g
				if a != from:
					low[a] = minf(low[back[a]], gap)
				var tight: float = low[a] if a != from else gap
				if t > see or (a != from and tight < 0.7 and t > 0.25):
					continue # they are there first
				var room: float = float(ways.wide.get(a, 0.0)) if ways.wide.has(a) else 30.0
				var s: float = minf(gap, 9.0) + 1.6 * minf(tight, 2.5) + minf(room, 90.0) * 0.045 + bot.rng.randf() * 0.5
				if goal_at.is_finite():
					s -= minf(at.distance_to(goal_at), 40.0) * 0.06
				for q: Array in danger:
					if at.distance_to(q[0]) < q[1]:
						s -= 5.0
				if d < 1.0:
					s -= 2.0
				if s > best:
					best = s
					end = a
				var next: PackedInt32Array = ways.open_now[a]
				var cost: PackedFloat32Array = ways.open_cost[a]
				for i: int in next.size():
					var nd: float = d + cost[i]
					if nd < float(dist.get(next[i], INF)):
						dist[next[i]] = nd
						back[next[i]] = a
						var k: int = int(nd)
						while buckets.size() <= k:
							buckets.append(null)
						if buckets[k] == null:
							buckets[k] = []
						buckets[k].append(next[i])
		b += 1
	var out: Array[int] = []
	while end >= 0 and end != from:
		out.push_front(end)
		end = back[end]
	return out

func _walk(speed: float, dt: float) -> void:
	var left: float = speed * dt
	while left > 0.001 and not path.is_empty():
		var n: int = path[0]
		var from: int = here()
		if from >= 0 and from != n:
			var l: Dictionary = sim.nav.link(from, n)
			if not l.is_empty():
				hop = {"to": ways.mid[n], "v": 5.0}
				path.pop_front()
				return
		var to: Vector3 = ways.mid[n] - p.pos
		to.y = 0.0
		var d: float = to.length()
		if d < 0.55 and path.size() > 1:
			path.pop_front()
			continue
		if d < 0.15:
			path.pop_front()
			break
		heading = to / d
		var step: Vector3 = heading * minf(left, d)
		var next: Vector3 = sim.grid.slide(p.pos, step, BODY, 1.8, 1.2)
		var got: float = Vector2(next.x - p.pos.x, next.z - p.pos.z).length()
		stuck = stuck + dt if got < step.length() * 0.35 else 0.0
		next.y = sim.grid.floor_at(next, 1.2)
		if next.y < p.pos.y - 0.7 and not jumping():
			air_end = sim.now + sqrt(2.0 * (p.pos.y - next.y) / 18.0) # falls
		p.pos = next
		sim.module("players").call("set_node", p)
		if stuck > 0.8: # not inside the thing you got stuck at
			stuck = 0.0
			stuck_n += 1
			var where: String = "%d %d %.1f" % [int(p.pos.x / 2.0), int(p.pos.z / 2.0), p.pos.y]
			var log: Dictionary = bot.team["meter"].stuck
			log[where] = int(log.get(where, 0)) + 1
			p.pos = ways.mid[n]
			p.pos.y = sim.grid.floor_at(p.pos, 0.6)
			sim.module("players").call("set_node", p)
			path.pop_front()
			plan_t = 0.0
		break

func _ride(dt: float) -> void:
	var to: Vector3 = hop["to"] - p.pos
	var most: float = float(hop["v"]) * dt
	if to.length() <= most:
		p.pos = hop["to"]
		hop = {}
	else:
		p.pos += to.normalized() * most
	sim.module("players").call("set_node", p)

## Who do I pick up? One helper per friend, two when it gets late.
func _friend() -> void:
	helping = -1
	var best: float = INF
	for q: SimPlayer in sim.active():
		if q == p or not q.down or q.dead or not sim.module("portal").call("below", q) == sim.module("portal").call("below", p):
			continue
		var others: int = 0
		var d: float = q.pos.distance_to(p.pos)
		for b: RefCounted in bot.team["bots"]:
			if b != bot and b.legs.helping == q.id and b.p.pos.distance_to(q.pos) < d:
				others += 1
		if others > (0 if q.bleed > 18.0 else 1):
			continue
		if d < best:
			best = d
			helping = q.id
	if helping >= 0:
		var q: SimPlayer = sim.players[helping]
		if goal_key != "help%d" % helping or sim.ticks % 20 == 0:
			var n: int = sim.nav.standing(q.node) if q.node >= 0 else -1
			go_to("help%d" % helping, {n: true} if n >= 0 else {})
	elif goal_key.begins_with("help"):
		go_to("", {})

func go_to(key: String, nodes: Dictionary) -> void:
	if key == goal_key and nodes.size() == goal.size():
		return
	goal_key = key
	goal = nodes
	plan_t = 0.0
	path.clear()
