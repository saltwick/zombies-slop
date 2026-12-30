class_name AiCrowd
extends RefCounted
## Keeps bodies apart: zombies from each other and from players. Pairs come from a spatial hash and are reused for
## two ticks; the relaxing works on packed arrays because it is the hottest loop of the game.

const HASH := 3.0             # bucket size, at least twice the contact distance: a body then touches 4 buckets at most
const TOUCH := 1.47           # contact distance of the two widest normal bodies, with some slack
const SLOTS := 2048
const PASSES := 5

var _head := PackedInt32Array()
var _next := PackedInt32Array()
var _used := PackedInt32Array()
var _list: Array[Zom] = []
var _brains: Array[AiBrain] = []
var _p := PackedVector2Array()
var _a := PackedInt32Array()  # pairs
var _b := PackedInt32Array()
var _sum := PackedFloat32Array()   # full contact distance
var _hard := PackedFloat32Array()  # never closer than this
var _share := PackedFloat32Array() # how much of the push a takes
var _pl := PackedInt32Array()      # zombie index near a player
var _pp := PackedVector2Array()
var _pr := PackedFloat32Array()
var _age: int = 9
var pairs: int = 0

func _init() -> void:
	_head.resize(SLOTS)
	_head.fill(-1)

func reset() -> void:
	_age = 9
	_list.clear()
	_brains.clear()

static func loose(z: Zom) -> bool:
	return z.state != E.ZS.SPAWN and z.win.is_empty() and z.hop.is_empty() and z.climb.is_empty() and z.speed > 0.0

func add(z: Zom, b: AiBrain) -> void:
	_list.append(z)
	_brains.append(b)

## True when this tick wants a fresh list: call begin() then add() for every free zombie.
func begin() -> void:
	_list.clear()
	_brains.clear()

func solve(dt: float, players: Array[SimPlayer], map: AiMap, rng: RandomNumberGenerator) -> void:
	var n: int = _list.size()
	_p.resize(n)
	for i: int in n:
		var q: Vector3 = _list[i].pos
		_p[i] = Vector2(q.x, q.z)
	_find_pairs(n)
	_find_players(n, players)
	pairs = _a.size()
	var soft: float = minf(0.5, dt * 6.0)
	var give: float = 1.44 * dt
	var np: int = _pl.size()
	for turn: int in PASSES:
		var moved: bool = false
		for i: int in pairs:
			var a: int = _a[i]
			var b: int = _b[i]
			var v: Vector2 = _p[b] - _p[a]
			var sum: float = _sum[i]
			var l2: float = v.length_squared()
			if l2 >= sum * sum:
				continue
			var real: float = sqrt(l2)
			var hard: float = _hard[i] - real
			if turn > 0 and hard <= 0.0:
				continue
			if real < 0.01:
				v = Vector2.from_angle(rng.randf() * TAU)
			else:
				v /= real
			v *= maxf(hard, 0.0 if turn > 0 else (sum - real) * soft)
			var s: float = _share[i]
			_p[a] -= v * s
			_p[b] += v * (1.0 - s)
			moved = true
		for i: int in np:
			var k: int = _pl[i]
			var v: Vector2 = _p[k] - _pp[i]
			var r: float = _pr[i]
			var l2: float = v.length_squared()
			if l2 >= r * r:
				continue
			var real: float = sqrt(l2)
			v = Vector2.from_angle(_list[k].id) if real < 0.05 else v / real
			_p[k] += v * minf(r - real, give)
			moved = true
		if not moved:
			break
	for i: int in n:
		var z: Zom = _list[i]
		var q: Vector2 = _p[i]
		z.pos.x = q.x
		z.pos.z = q.y
		map.fit(z, _brains[i].rad, dt)

func _find_pairs(n: int) -> void:
	_a.clear()
	_b.clear()
	_sum.clear()
	_hard.clear()
	_share.clear()
	for k: int in _used:
		_head[k] = -1
	_used.clear()
	_next.resize(n)
	var big: PackedInt32Array = []
	for i: int in n:
		var ra: float = _brains[i].rad
		if ra > 0.62: # few of these: everybody is checked against them
			big.append(i)
			_next[i] = -1
			continue
		var p: Vector2 = _p[i]
		var y: float = _list[i].pos.y
		var x0: int = int((p.x - TOUCH) / HASH)
		var z0: int = int((p.y - TOUCH) / HASH)
		var x1: int = int((p.x + TOUCH) / HASH)
		var z1: int = int((p.y + TOUCH) / HASH)
		for h: int in 4:
			if (h & 1 and x1 == x0) or (h & 2 and z1 == z0):
				continue
			var o: int = _head[((x1 if h & 1 else x0) * 73 + (z1 if h & 2 else z0) * 1153) & (SLOTS - 1)]
			while o >= 0:
				var rb: float = _brains[o].rad
				var sum: float = (ra + rb) * 1.05
				if p.distance_squared_to(_p[o]) < (sum + 0.2) * (sum + 0.2) and absf(_list[o].pos.y - y) <= 1.6:
					_a.append(o)
					_b.append(i)
					_sum.append(sum)
					_hard.append(maxf(0.84, (ra + rb) * 0.88))
					_share.append(ra / (ra + rb))
				o = _next[o]
		var key: int = (int(p.x / HASH) * 73 + int(p.y / HASH) * 1153) & (SLOTS - 1)
		if _head[key] < 0:
			_used.append(key)
		_next[i] = _head[key]
		_head[key] = i
	for i: int in big:
		var ra: float = _brains[i].rad
		for o: int in n:
			var rb: float = _brains[o].rad
			if o == i or (rb > 0.62 and o < i):
				continue
			var sum: float = (ra + rb) * 1.05
			if _p[i].distance_squared_to(_p[o]) < (sum + 0.3) * (sum + 0.3) and absf(_list[o].pos.y - _list[i].pos.y) <= 1.6:
				_a.append(o)
				_b.append(i)
				_sum.append(sum)
				_hard.append((ra + rb) * 0.88)
				_share.append(ra / (ra + rb))

func _find_players(n: int, players: Array[SimPlayer]) -> void:
	_pl.clear()
	_pp.clear()
	_pr.clear()
	for p: SimPlayer in players:
		if p.dead:
			continue
		var at := Vector2(p.pos.x, p.pos.z)
		var y: float = p.pos.y
		for i: int in n:
			var r: float = _brains[i].ring
			if _p[i].distance_squared_to(at) < (r + 0.8) * (r + 0.8) and absf(_list[i].pos.y - y) <= 2.0:
				_pl.append(i)
				_pp.append(at)
				_pr.append(r)
