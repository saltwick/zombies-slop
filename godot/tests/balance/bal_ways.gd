extends RefCounted
## The map as a walking player sees it: which cell leads where, which door is in the way. One per game, shared by the bots.
## Built from the edges of world/nav.gd, without what only zombies do (climbing ledges).

const JUMP := 1.15              # higher than this nobody gets up without a ladder

var sim: Sim
var n: int
var out: Array[PackedInt32Array] = []        # node -> nodes
var cost: Array[PackedFloat32Array] = []     # the same order: length in cells
var gates: Array[Array] = []                 # the same order: block ids that must be open, [] = none
var mid: PackedVector3Array = []
var open_now: Array[PackedInt32Array] = []   # like out, only what is open right now
var open_cost: Array[PackedFloat32Array] = []
var seen_doors: int = -1
var wide: Dictionary = {}                    # node -> how much room there is around it
var camp: int = -1                           # best place to fight at the moment

func _init(s: Sim) -> void:
	sim = s
	var nav: Nav = sim.nav
	n = sim.grid.node_count()
	out.resize(n)
	cost.resize(n)
	gates.resize(n)
	mid.resize(n)
	for i: int in n:
		out[i] = PackedInt32Array()
		cost[i] = PackedFloat32Array()
		gates[i] = []
		mid[i] = sim.grid.node_center(i)
	var need: Dictionary = {}
	for k: int in range(0, nav._gated.size(), 3):
		var ids: Array = []
		for j: int in range(nav._gated[k + 1], nav._gated[k + 2]):
			ids.append(sim.grid.block_ids[nav._gates[j]])
		need[nav._gated[k]] = ids
	for c: int in n:
		for e: int in range(nav._first[c], nav._first[c + 1]):
			var a: int = nav._from[e]
			var link: Dictionary = nav.link(a, c)
			if link.get("who", "all") == "zombies":
				continue
			var up: float = mid[c].y - mid[a].y
			if link.is_empty() and up > JUMP:
				continue
			out[a].append(c)
			cost[a].append(1.0 if link.is_empty() and mid[a].distance_squared_to(mid[c]) < 6.5 else 1.42 if link.is_empty() else maxf(2.0, mid[a].distance_to(mid[c]) * 0.6))
			gates[a].append(need.get(e, []))
	sync()

## Call every tick: notices opened doors.
func sync() -> void:
	var now_open: int = sim.grid.open.size()
	if now_open == seen_doors:
		return
	seen_doors = now_open
	open_now.resize(n)
	open_cost.resize(n)
	for a: int in n:
		var to: PackedInt32Array = []
		var w: PackedFloat32Array = []
		for i: int in out[a].size():
			if (gates[a][i] as Array).all(func(id: String) -> bool: return sim.grid.open.has(id)):
				to.append(out[a][i])
				w.append(cost[a][i])
		open_now[a] = to
		open_cost[a] = w
	_find_camp()

## Length of the way and the closed doors on it, from a node to any node that `there` accepts. {} = no way.
## Doors count as a detour of their price / 25 cells, so a bot prefers the cheap way round.
func route(from: int, goals: Dictionary, most: float = 400.0) -> Dictionary:
	if from < 0:
		return {}
	var dist: Dictionary = {from: 0.0}
	var back: Dictionary = {}
	var buckets: Array = [[from]]
	var b: int = 0
	while b < buckets.size() and b < most:
		for a: int in buckets[b] if buckets[b] != null else []:
			var d: float = dist[a]
			if int(d) != b:
				continue
			if goals.has(a):
				return _tell(a, d, back)
			for i: int in out[a].size():
				var c: int = out[a][i]
				var w: float = cost[a][i]
				for id: String in gates[a][i]:
					if not sim.grid.open.has(id):
						w += float(sim.grid.doors[id].get("cost", 0)) / 25.0 if sim.grid.doors.has(id) and not sim.grid.doors[id].get("locked", false) else 9999.0
				if w > 999.0 or d + w >= float(dist.get(c, INF)):
					continue
				dist[c] = d + w
				back[c] = [a, i]
				var at: int = int(d + w)
				while buckets.size() <= at:
					buckets.append(null)
				if buckets[at] == null:
					buckets[at] = []
				buckets[at].append(c)
		b += 1
	return {}

func _tell(at: int, d: float, back: Dictionary) -> Dictionary:
	var doors: Array[String] = []
	var goal: int = at
	while back.has(at):
		var s: Array = back[at]
		for id: String in gates[s[0]][s[1]]:
			if not sim.grid.open.has(id) and not doors.has(id):
				doors.push_front(id)
		at = s[0]
	return {"goal": goal, "len": d, "doors": doors}

## Nodes to stand on to reach a thing at pos.
func around(pos: Vector3, reach: float = 3.0) -> Dictionary:
	var got: Dictionary = {}
	for ring: float in [reach, reach + 1.2]:
		for i: int in n:
			if absf(mid[i].y - pos.y) < 2.2 and Vector2(mid[i].x - pos.x, mid[i].z - pos.z).length() < ring and sim.nav.standing(i) == i:
				got[i] = true
		if not got.is_empty():
			break
	return got

## The most open place everybody can reach: many cells within 8 steps, few dead ends.
func _find_camp() -> void:
	# Nav.reachable checks the opposite direction and allows zombie-only
	# drops. The slide tower can reach spawn long before a player can enter.
	var seen: Dictionary = {sim.grid.spawn_node: true}
	var queue: Array[int] = [sim.grid.spawn_node]
	for node: int in queue:
		for next: int in open_now[node]:
			if not seen.has(next):
				seen[next] = true
				queue.append(next)
	wide.clear()
	var best: float = -1.0
	var i: int = 0
	while i < n:
		if sim.nav.reachable(i) and sim.nav.standing(i) == i and not sim.grid.in_arena(mid[i]):
			var room: float = _room_at(i)
			wide[i] = room
			if room > best and seen.has(i):
				best = room
				camp = i
		i += 3

func _room_at(from: int) -> float:
	var seen: Dictionary = {from: true}
	var edge: Array = [from]
	for k: int in 8:
		var next: Array = []
		for a: int in edge:
			for c: int in open_now[a]:
				if not seen.has(c):
					seen[c] = true
					next.append(c)
		edge = next
	return seen.size() + 2.0 * edge.size() # ways on at the rim count double: that is where a loop goes
