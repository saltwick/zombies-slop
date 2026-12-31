class_name MapWalk
extends RefCounted
## What a person can do on foot in one geometry of a map with every door bought: where they get, whether they can come back,
## how many ways out a room has, where a crowd can be led in a circle. Used by MapValidator and the preview, never in a game.

const EYE := 1.65
const BLIP_REACH := 14.0         # the browser game's range
const RUNNER := 1.61             # nav costs up to here are steps and drops (1.6, stored as a 32 bit float); more is a climb, people cannot do that

var grid: MapGrid
var nav: Nav
var there: PackedByteArray       # 1: reachable from the player spawn
var back: PackedByteArray        # 1: the player spawn is reachable from here
var stands: Dictionary = {}      # the machines this was walked with, see MapValidator
var _blip: PackedByteArray
var _out: Array[PackedInt32Array] = []

func setup(map: Dictionary, buy_doors := true) -> void:
	grid = MapGrid.compile(map)
	if buy_doors:
		for id: String in grid.doors:
			grid.set_open(id)
	nav = Nav.new()
	nav.setup(grid)
	var n: int = grid.node_count()
	_out.resize(n)
	for i: int in n:
		_out[i] = PackedInt32Array()
	for c: int in n:
		for e: int in range(nav._first[c], nav._first[c + 1]):
			var a: int = nav._from[e]
			if nav._cost[e] <= RUNNER or (nav._cost[e] < INF and nav._links.has(a * n + c) and nav._links[a * n + c].get("who", "all") != "zombies"):
				_out[a].append(c)
	for l: Dictionary in grid.links:
		if l.get("who", "all") == "players" and l["a"] >= 0 and l["b"] >= 0:
			_out[l["a"]].append(l["b"])
			if l["both"]:
				_out[l["b"]].append(l["a"])
	there = flood(grid.spawn_node, _out)
	var into: Array[PackedInt32Array] = []
	into.resize(n)
	for i: int in n:
		into[i] = PackedInt32Array()
	for a: int in n:
		for c: int in _out[a]:
			into[c].append(a)
	back = flood(grid.spawn_node, into)

func flood(from: int, ways: Array[PackedInt32Array]) -> PackedByteArray:
	var seen: PackedByteArray = []
	seen.resize(grid.node_count())
	if from < 0:
		return seen
	seen[from] = 1
	var queue: PackedInt32Array = [from]
	var k: int = 0
	while k < queue.size():
		for c: int in ways[queue[k]]:
			if seen[c] == 0:
				seen[c] = 1
				queue.append(c)
		k += 1
	return seen

## Can this node be filled without cutting anything off? True when its neighbours still reach each other within two cells.
func harmless(n: int) -> bool:
	if n < 0 or _out[n].is_empty():
		return true
	var x: int = grid.span_cell[n] % grid.width
	var z: int = grid.span_cell[n] / grid.width
	var seen: Dictionary = {n: true, _out[n][0]: true}
	var queue: Array[int] = [_out[n][0]]
	while not queue.is_empty():
		var a: int = queue.pop_back()
		for c: int in _out[a]:
			if not seen.has(c) and steps(c, a) and absi(grid.span_cell[c] % grid.width - x) <= 2 and absi(grid.span_cell[c] / grid.width - z) <= 2:
				seen[c] = true
				queue.append(c)
	for c: int in _out[n]:
		if not seen.has(c):
			return false
	return true

func steps(a: int, b: int) -> bool:
	return _out[a].has(b)

## Middles of the separate ways out of a room (crossings closer than 3 m are one way).
func exits(room: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var groups: Array[Vector3] = []
	for a: int in grid.node_count():
		if grid.span_room[a] != room:
			continue
		for c: int in _out[a]:
			if grid.span_room[c] == room:
				continue
			groups.append((grid.node_center(a) + grid.node_center(c)) * 0.5)
	while not groups.is_empty():              # flood over neighbouring crossings
		var part: Array[Vector3] = [groups.pop_back()]
		var k: int = 0
		while k < part.size():
			for i: int in range(groups.size() - 1, -1, -1):
				if groups[i].distance_to(part[k]) < 3.0:
					part.append(groups[i])
					groups.remove_at(i)
			k += 1
		var sum := Vector3.ZERO
		for p: Vector3 in part:
			sum += p
		out.append(sum / part.size())
	return out

## Longest way from anywhere in the room to its nearest exit, metres.
func deepest(room: int) -> float:
	var dist: Dictionary = {}
	var queue: PackedInt32Array = []
	for a: int in grid.node_count():
		if grid.span_room[a] == room:
			for c: int in _out[a]:
				if grid.span_room[c] != room and not dist.has(a):
					dist[a] = 0.0
					queue.append(a)
	var far: float = 0.0
	var k: int = 0
	while k < queue.size():
		var a: int = queue[k]
		k += 1
		for c: int in _out[a]:
			if grid.span_room[c] == room and not dist.has(c):
				dist[c] = dist[a] + grid.node_center(a).distance_to(grid.node_center(c))
				far = maxf(far, dist[c])
				queue.append(c)
	return far

## The largest rectangle you can run around inside a room as cells, empty when none is at least `metres` long.
func ring(room: int, metres: float = 25.0) -> Rect2i:
	var at: Dictionary = {}
	var box := Rect2i()
	for a: int in grid.node_count():
		if grid.span_room[a] == room and there[a]:
			var p := Vector2i(grid.span_cell[a] % grid.width, grid.span_cell[a] / grid.width)
			box = box.merge(Rect2i(p, Vector2i.ONE)) if not at.is_empty() else Rect2i(p, Vector2i.ONE)
			at[p] = a
	var w: int = box.size.x
	var h: int = box.size.y
	var right: PackedInt32Array = []         # right[z*w+x]: how many steps in a row go on to +x from here
	var down: PackedInt32Array = []
	right.resize(maxi(w * h, 1))
	down.resize(maxi(w * h, 1))
	for z: int in range(h - 1, -1, -1):
		for x: int in range(w - 1, -1, -1):
			var a: int = at.get(box.position + Vector2i(x, z), -1)
			if a < 0:
				continue
			var e: int = at.get(box.position + Vector2i(x + 1, z), -1)
			var s: int = at.get(box.position + Vector2i(x, z + 1), -1)
			right[z * w + x] = right[z * w + x + 1] + 1 if e >= 0 and steps(a, e) and steps(e, a) else 0
			down[z * w + x] = down[(z + 1) * w + x] + 1 if s >= 0 and steps(a, s) and steps(s, a) else 0
	var best := Rect2i()
	var most: int = ceili(metres / 4.0) - 1  # a ring of w x h cells is 2 * 2 * (w - 1 + h - 1) metres long
	for z: int in h:
		for x: int in w:
			for lx: int in range(1, right[z * w + x] + 1):
				for lz: int in range(mini(down[z * w + x], down[z * w + x + lx]), 0, -1):
					if lx + lz <= most:
						break
					if right[(z + lz) * w + x] >= lx:
						most = lx + lz
						best = Rect2i(box.position + Vector2i(x, z), Vector2i(lx + 1, lz + 1))
						break
	return best

## Places a person with Blip gets to: straight looks at the lip of a ledge from where they already are, then on foot from there.
func blip() -> PackedByteArray:
	if not _blip.is_empty():
		return _blip
	_blip = there.duplicate()
	var fresh: bool = true
	while fresh:
		fresh = false
		for n: int in grid.node_count():
			if _blip[n] == 0 and _lip_seen(n):
				fresh = true
				var on: PackedByteArray = flood(n, _out)
				for k: int in on.size():
					_blip[k] |= on[k]
	return _blip

func _lip_seen(goal: int) -> bool:
	var i: int = grid.span_cell[goal]
	var mid: Vector3 = grid.node_center(goal)
	for d: int in 4:
		var way := Vector3(Nav.DX[d], 0, Nav.DZ[d])
		for n: int in range(1, 8):
			var x: int = i % grid.width - Nav.DX[d] * n
			var z: int = i / grid.width - Nav.DZ[d] * n
			if x < 0 or z < 0 or x >= grid.width or z >= grid.depth:
				break
			var c: int = z * grid.width + x
			for s: int in range(grid.cell_first[c], grid.cell_first[c] + grid.cell_count[c]):
				if _blip[s] == 0:
					continue
				var eye: Vector3 = grid.node_center(s) + Vector3(0, EYE, 0)
				var lip: Vector3 = mid - way
				lip.y = mid.y - 0.8
				var l: float = eye.distance_to(lip)
				if l < BLIP_REACH and absf(grid.ray(eye, (lip - eye) / l, BLIP_REACH) - l) < 0.2:
					return true
	return false
