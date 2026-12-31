class_name PaidArea
extends RefCounted
## Which floor belongs to somebody who paid for it: everything you can walk to from the start through open doors.
## Every jump that skips the walking (Blip, Pocket Hole) asks allows(): it may cut corners inside what is paid, never past a shut door.
## A walk is what a player can do: no climbing a wall like the zombies do, no walking up a water slide.
## Places no walk ever leads to (the neon sign, an extractor hood) stay free: they are what a Blip is for.
## Lives on its MapGrid (MapGrid.paid), so the client's preview and the sim's answer are the same.

const LEAP := 1.25                      # metres somebody gets up without a ladder: data/movement.json, 6.4 against 18

var _g: MapGrid
var _n: int
var _first: PackedInt32Array            # ways OUT of a node: _to[_first[a]] .. _to[_first[a + 1] - 1]
var _to: PackedInt32Array
var _gate: PackedInt32Array             # index in _need, -1: always open
var _need: Array[PackedInt32Array] = [] # blocks that all have to be open
var _alias: PackedInt32Array
var _now: PackedByteArray               # reached with the doors as they are
var _ever: PackedByteArray              # reached with all of them open
var _leaks: PackedByteArray             # never walked to, but from here you drop into what is not paid
var _area: PackedInt32Array             # floors joined by open ways have the same number
var _seen: Dictionary = {}              # the doors _now was made for

static func of(g: MapGrid) -> PaidArea:
	if g.paid == null:
		g.paid = PaidArea.new(g)
	return g.paid

func _init(g: MapGrid) -> void:
	_g = g
	_n = g.node_count()
	var b := NavBuilder.new()
	b.build(g)
	_alias = b.alias
	var gate_of: Dictionary = {}
	for k: int in range(0, b.gated.size(), 3):
		gate_of[b.gated[k]] = _need.size()
		_need.append(b.gates.slice(b.gated[k + 1], b.gated[k + 2]))
	var walks: PackedByteArray = []          # what only zombies can do is left out
	walks.resize(b.from.size())
	walks.fill(1)
	_first.resize(_n + 1)
	_first.fill(0)
	for c: int in _n:
		for e: int in range(b.first[c], b.first[c + 1]):
			var a: int = b.from[e]
			var l: Dictionary = b.links.get(a * _n + c, {})
			if not l.is_empty():
				walks[e] = 0 if l.get("who", "all") == "zombies" or (str(l["kind"]) == "slide" and g.node_center(c).y > g.node_center(a).y) else 1
			elif b.cost[e] > 5.0 + LEAP * 2.5:
				walks[e] = 0
			_first[a + 1] += walks[e]
	for i: int in _n:
		_first[i + 1] += _first[i]
	_to.resize(_first[_n])
	_gate.resize(_first[_n])
	var at: PackedInt32Array = _first.duplicate()
	for c: int in _n:
		for e: int in range(b.first[c], b.first[c + 1]):
			if walks[e] == 0:
				continue
			var k: int = at[b.from[e]]
			at[b.from[e]] = k + 1
			_to[k] = c
			_gate[k] = gate_of.get(e, -1)
	_ever = _walk(true)

func allows(from: Vector3, to: Vector3) -> bool:
	if _g.spawn_node < 0 or _g.doors.is_empty():
		return true
	_fresh()
	var b: int = _node(to)
	if b < 0 or _now[b] == 1 or (_ever[b] == 0 and _leaks[b] == 0):
		return true
	var a: int = _node(from)                 # somebody who is behind a shut door already is not locked in place
	return a >= 0 and _now[a] == 0 and _area[a] == _area[b]

## Up a water slide with a Blip: only when whoever is at its foot could walk to the top.
func may_climb(q: SlidePath) -> bool:
	return q.top_node < 0 or allows(q.foot_at, _g.node_center(q.top_node))

func paid(at: Vector3) -> bool:
	_fresh()
	var n: int = _node(at)
	return n >= 0 and _now[n] == 1

func _node(p: Vector3) -> int:
	var n: int = _g.node_at(p)
	return _alias[n] if n >= 0 else -1

func _fresh() -> void:
	if not _area.is_empty() and _seen == _g.open:
		return
	_seen = _g.open.duplicate()
	_now = _walk(false)
	_leaks.resize(_n)
	_leaks.fill(0)
	var more: bool = true
	while more:
		more = false
		for a: int in _n:
			if _ever[a] == 1 or _leaks[a] == 1:
				continue
			for k: int in range(_first[a], _first[a + 1]):
				var c: int = _to[k]
				if (_leaks[c] == 1 or (_ever[c] == 1 and _now[c] == 0)) and _way(k):
					_leaks[a] = 1
					more = true
					break
	_area.resize(_n)
	for i: int in _n:
		_area[i] = i
	for a: int in _n:
		for k: int in range(_first[a], _first[a + 1]):
			if _way(k):
				var x: int = _root(a)
				var y: int = _root(_to[k])
				if x != y:
					_area[y] = x
	for i: int in _n:
		_area[i] = _root(i)

func _root(i: int) -> int:
	while _area[i] != i:
		_area[i] = _area[_area[i]]
		i = _area[i]
	return i

func _way(k: int) -> bool:
	if _gate[k] >= 0:
		for b: int in _need[_gate[k]]:
			if not _g.open.has(_g.block_ids[b]):
				return false
	return true

func _walk(all: bool) -> PackedByteArray:
	var out: PackedByteArray = []
	out.resize(_n)
	out.fill(0)
	if _g.spawn_node < 0:
		return out
	var todo: PackedInt32Array = [_alias[_g.spawn_node]]
	out[todo[0]] = 1
	while not todo.is_empty():
		var a: int = todo[-1]
		todo.remove_at(todo.size() - 1)
		for k: int in range(_first[a], _first[a + 1]):
			var c: int = _to[k]
			if out[c] == 0 and (all or _way(k)):
				out[c] = 1
				todo.append(c)
	return out
