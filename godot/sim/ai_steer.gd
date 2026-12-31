class_name AiSteer
extends RefCounted
## Decides where a zombie walks: straight at the target when the way is free, else along the flow field, around fire
## when a short detour exists. Expensive parts (fields, walk tests, detour searches) have a budget per tick.

const STEP := 0.6

## Somebody or something zombies walk to: a player or a decoy.
class Goal:
	extends RefCounted
	var p: SimPlayer = null
	var pos: Vector3
	var want: int = -1        # node it stands on now
	var node: int = -1        # node whose flow field we use, may lag behind a little
	var floor_y: float = 0.0
	var swings: int = 0       # zombies winding up against it during the last tick
	var count: int = 0        # same, still being counted
	var limit: int = 4
	var seen: int = 0         # tick of the last new field
	var version: int = -1     # of the map the field was made for
	var dist: PackedFloat32Array   # the field in use, shared with Nav
	var next: PackedInt32Array
	var bite_t: float = 0.0                # the next dog may start after this
	var pulled: Dictionary[int, int] = {}   # node -> furthest node to walk straight to, shared by everybody passing there

var sim: Sim
var map: AiMap
var goals: Dictionary[int, Goal] = {}
var ticks: int = 0
var fire: SimModule = null    # surfaces, null while nothing burns

var _every: float
var _spread: float
var _fields: int
var _lag: int
var _walks: int
var _slots: float
var _slots_round: float
var _slots_max: float
var _fc: Dictionary
var _flank_from: float
var _flank_to: float
var _flank_wide: float
var _searches: int = 0
var _detour: Dictionary[int, int] = {}       # node -> next node around the fire
var _detour_t: Dictionary[int, float] = {}   # node -> valid until, also set for failed searches

func setup(sim_: Sim, map_: AiMap, conf: Dictionary) -> void:
	sim = sim_
	map = map_
	_every = float(conf["think"]["every"])
	_spread = float(conf["think"]["spread"])
	_fields = int(conf["think"]["fields_per_tick"])
	_walks = int(conf["think"]["walks_per_tick"])
	_lag = int(float(conf["think"]["field_lag"]) / 0.05)
	_slots = float(conf["attack"]["slots"])
	_slots_round = float(conf["attack"]["slots_per_round"])
	_slots_max = float(conf["attack"]["slots_max"])
	_flank_from = float(conf["flank"]["from"])
	_flank_to = float(conf["flank"]["to"])
	_flank_wide = float(conf["flank"]["wide"])
	_fc = conf["fire"]

func reset() -> void:
	goals.clear()
	_detour.clear()
	_detour_t.clear()

## Once per tick before anybody thinks.
func begin() -> void:
	ticks += 1
	map.budget = _walks
	_searches = int(_fc["searches_per_tick"])
	var left: int = _fields
	var limit: int = int(minf(_slots_max, _slots + float(sim.G.get("round", 1)) * _slots_round))
	var stale: Goal = null
	for p: SimPlayer in sim.standing():
		var g: Goal = goals.get(p.id)
		if g == null:
			g = Goal.new()
			g.p = p
			goals[p.id] = g
		g.pos = p.pos
		g.limit = limit
		g.swings = g.count
		g.count = 0
		if p.node >= 0 and p.node != g.want:
			g.want = p.node
			g.floor_y = map.height(p.node, p.pos.x, p.pos.z)
		if g.want >= 0 and (g.node != g.want or g.version != map.nav.version):
			if g.version != map.nav.version or map.has_field(g.want):
				_use(g, g.want)
			elif (ticks - g.seen > _lag or g.dist[g.want] > 2.5) and (stale == null or g.seen < stale.seen):
				stale = g # one step behind is close enough for a moment, two are not
	if stale != null and left > 0: # the field that is behind the longest
		_use(stale, stale.want)
	fire = map.fire_module()
	if fire == null and not _detour_t.is_empty():
		_detour.clear()
		_detour_t.clear()

func _use(g: Goal, node: int) -> void:
	g.node = node
	g.seen = ticks
	g.version = map.nav.version
	var f: FlowField = map.nav.field(node)
	g.pulled.clear()
	g.dist = f.dist
	g.next = f.next

func goal_of(p: SimPlayer) -> Goal:
	return goals.get(p.id)

## A decoy as a goal. Decoys stand still, so their field is made once.
func decoy_goal(d: Dictionary) -> Goal:
	var g: Goal = d.get("goal")
	if g == null:
		g = Goal.new()
		g.pos = d["pos"]
		g.want = int(d.get("node", -1))
		if g.want < 0:
			g.want = map.grid.node_at(g.pos)
		g.floor_y = g.pos.y
		g.limit = 99
		d["goal"] = g
	if g.want >= 0 and g.version != map.nav.version:
		_use(g, g.want)
	return g

## Sets b.spot and friends. Called when the last decision is used up.
func choose(z: Zom, b: AiBrain, g: Goal, now: float) -> void:
	var c: int = z.node
	z.aim_t = now + _every + sim.rng.randf() * _spread
	b.goal = g
	b.from_node = c
	b.next_node = -1
	b.follow = false
	b.has_spot = false
	if c < 0 or g.node < 0:
		return
	z.path_d = g.dist[c]
	if z.path_d < b.near_d - 1.0 or z.path_d < 4.0 or now - b.near_seen > 1.0 or g.pos.distance_squared_to(b.near_at) > 9.0:
		b.near_d = z.path_d
		b.near_t = now
		b.near_at = g.pos
	b.near_seen = now
	var straight: bool = c == g.want or c == g.node
	if not straight and z.path_d < 9.0 and absf(z.pos.y - g.floor_y) < 6.0:
		straight = map.straight(c, z.pos, g.want, b.wide)
	if fire != null and not z.big and now >= b.brave_t and _fire(z, b, g, now, straight):
		return
	b.has_spot = true
	if straight:
		b.follow = true
		b.spot = g.pos
		return
	var n: int = g.next[c]
	if n < 0:
		b.has_spot = false
		return
	var held: float = maxf(now - z.stuck_t, now - b.near_t - 2.0)   # caught on the corner of a machine: no shortcuts, and in the end back to the middle of the cell first
	if held > 1.0 and not map.kind_of(c) == 3:
		b.spot = map.center(c if held > 2.5 and fmod(held, 2.0) < 1.0 and map.nav.standing(c) == c else n)
		b.next_node = n if b.spot == map.center(n) else -1
		return
	var far: int = g.pulled.get(c, -1) if not b.wide else -1
	if far < 0:
		far = n
		if n != g.node and map.is_step(c, n):
			var m: int = n
			for k: int in 4:
				m = g.next[m]
				if m < 0 or not map.straight(c, z.pos, m, b.wide):
					break
				far = m
				if m == g.node:
					break
		if not b.wide and map.budget > 0 and map.kind_of(c) != 3:
			g.pulled[c] = far
	if fire != null and far != n and _burns(z.pos, map.center(far), c):
		far = n # no shortcuts through fire
	b.spot = map.center(far)
	if far == n:
		b.next_node = n
	if map.budget <= 0:
		z.aim_t = now + 0.05 + sim.rng.randf() * 0.05 # out of budget: a better answer soon

## Point to walk to while following: some come in from the side so a crowd spreads around its victim.
func flank_spot(z: Zom, b: AiBrain, g: Goal, dx: float, dz: float, d: float) -> Vector3:
	if not b.flank or d < _flank_from or d > _flank_to:
		return g.pos
	var k: float = b.side * minf(_flank_wide, (d - _flank_from) * 0.6) / d
	return Vector3(g.pos.x + dz * k, g.pos.y, g.pos.z - dx * k)

# ---- fire ----
func _burns(from: Vector3, to: Vector3, node: int) -> bool:
	return _first_fire(from, to, node) > 0

## Steps of about 1.2 m along a straight line until the first burning spot, 0 = none.
func _first_fire(from: Vector3, to: Vector3, node: int) -> int:
	var steps: int = ceili(Vector2(to.x - from.x, to.z - from.z).length() / 1.2)
	for i: int in range(1, steps + 1):
		var n: int = map.node_from(node, from.lerp(to, float(i) / steps))
		if n >= 0 and map.burn(fire, n) > 0.0:
			return i
	return 0

## Is there fire on the way? True = b is set (walk around, or wait at the edge).
func _fire(z: Zom, b: AiBrain, g: Goal, now: float, straight: bool) -> bool:
	var c: int = z.node
	if map.burn(fire, c) > 0.0:
		return false # already in it: run on
	var last_ok: int = c
	var past: int = -1
	var hit: bool = false
	var near_it: bool = false
	if straight:
		var i: int = _first_fire(z.pos, g.pos, c)
		hit = i > 0
		near_it = hit and i <= 2
	var m: int = c
	if hit or not straight:
		for i: int in 14:
			m = g.next[m]
			if m < 0:
				break
			if map.burn(fire, m) > 0.0:
				if not hit:
					near_it = i == 0
				hit = true
			elif hit:
				past = m
				break
			else:
				last_ok = m
			if m == g.node or (not hit and i >= int(_fc["look"])):
				break
	if not hit:
		b.fire_t = 0.0
		return false
	var way: int = _around(c, past, g, now)
	if way >= 0:
		b.has_spot = true
		b.spot = map.center(way)
		b.next_node = way
		b.fire_t = 0.0
		return true
	if not near_it and last_ok != c:
		return false # still some way to go: decide at the edge
	if b.fire_t <= 0.0:
		b.fire_t = now + sim.rng.randf() * float(_fc["patience_spread"])
	elif now - b.fire_t > float(_fc["patience"]):
		b.fire_t = 0.0
		b.brave_t = now + float(_fc["brave"])
		return false
	z.stuck_t = now # waiting on purpose
	b.near_t = now
	return true

## Next node of a way around the fire, -1 when none is short enough. One search serves everybody on that way.
func _around(from: int, past: int, g: Goal, now: float) -> int:
	if _detour_t.get(from, 0.0) > now:
		return _detour.get(from, -1)
	if past < 0 or _searches <= 0:
		return -1
	_searches -= 1
	map.build_out()
	var keep: float = now + float(_fc["keep"])
	_detour_t[from] = keep
	_detour.erase(from)
	# best first, guided by the flow field: it only spreads out where the fire is in the way
	var best: float = g.dist[past] + 0.5
	var most: float = g.dist[from] + float(_fc["detour"])
	var cost: Dictionary[int, float] = {from: 0.0}
	var back: Dictionary[int, int] = {}
	var open_f: PackedFloat32Array = [g.dist[from]]
	var open_n: PackedInt32Array = [from]
	for turn: int in int(_fc["nodes"]):
		if open_n.is_empty():
			return -1
		var at: int = 0
		for i: int in range(1, open_f.size()):
			if open_f[i] < open_f[at]:
				at = i
		var c: int = open_n[at]
		open_n.remove_at(at)
		open_f.remove_at(at)
		if c != from and g.dist[c] <= best:
			while back.has(c):
				_detour[back[c]] = c
				_detour_t[back[c]] = keep
				c = back[c]
			return _detour.get(from, -1)
		for e: int in range(map.out_first[c], map.out_first[c + 1]):
			var n: int = map.out_to[e]
			var k: float = cost[c] + map.edge_cost(map.out_edge[e])
			if k == INF or map.burn(fire, n) > 0.0:
				continue
			if k >= cost.get(n, INF):
				continue
			# A diagonal past a burning corner cuts into one of the two
			# neighbouring cells as soon as a runner is off centre.
			var a := map.center(c)
			var b := map.center(n)
			if a.x != b.x and a.z != b.z and (map.burn(fire, map.node_from(c, Vector3(a.x, a.y, b.z))) > 0.0 or map.burn(fire, map.node_from(c, Vector3(b.x, a.y, a.z))) > 0.0):
				continue
			var f: float = k + g.dist[n]
			if f > most:
				continue
			cost[n] = k
			back[n] = c
			open_f.append(f)
			open_n.append(n)
	return -1
