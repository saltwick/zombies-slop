extends TestCase
## Rooms over rooms and map links, on the example map of docs/MAPS.md: hall, bridge above it, store with a ladder to the loft.

const Rig := preload("res://tests/ai_rig.gd")

func _rig(kind: String = "ladder") -> Rig:
	var g: MapGrid = MapGrid.compile({"size": [1, 1], "rooms": {}, "spawns": {}})
	var raw: Dictionary = MapLoader.read("res://tests/data/example_map.json").duplicate(true)
	raw["links"][0]["kind"] = kind
	raw["test"] = true # Sim.start() keeps this grid
	Layout.roll(raw, 1, {"bridge": "whole", "store": "shut", "rules": []}).apply(g)
	var r := Rig.new("classic", 1, 4, g)
	r.player().god = true
	return r

func _chase(kind: String, from: Vector3, to: Vector3, secs: float) -> void:
	var r := _rig(kind)
	var p: SimPlayer = r.player()
	p.pos = to
	p.node = r.sim.grid.node_at(to)
	r.sim.touch_standing()
	var z: Zom = r.sim.add_zombie("runner", from, 0.0)
	var linked := [0]
	var wild := [0.0]
	var last := [z.pos]
	var there: bool = r.until(secs, func() -> bool:
		linked[0] += 1 if z.climb.has("link") else 0
		wild[0] = maxf(wild[0], z.pos.distance_to(last[0]))
		last[0] = z.pos
		return not z.atk.is_empty())
	ok(there, "%s: never arrived, at %s st %d" % [kind, z.pos, z.state])
	ok(linked[0] > 3, "%s: %d ticks on the link" % [kind, linked[0]])
	ok(wild[0] < 0.9, "%s: jumped %.2f m in one tick" % [kind, wild[0]])
	near(z.pos.y, to.y, 0.3, kind + ": floor")
	r.done()

func test_links_up_and_down() -> void:
	for kind: String in ["ladder", "vault", "pipe", "drop"]:
		_chase(kind, Vector3(5, 4, 5), Vector3(5, 0, 5), 14.0)
		_chase(kind, Vector3(5, 0, 5), Vector3(5, 4, 5), 14.0)

func test_long_way_round_a_shut_door() -> void:
	_chase("ladder", Vector3(13, 0, 13), Vector3(5, 0, 5), 40.0)

## Right above or below each other is not close.
func test_no_hits_through_the_bridge() -> void:
	var r := _rig()
	var p: SimPlayer = r.player()
	p.god = false
	p.pos = Vector3(15, 4, 7)
	p.node = r.sim.grid.node_at(p.pos)
	var hp: float = p.hp
	var z: Zom = r.sim.add_zombie("runner", Vector3(15, 0, 7), 0.0)
	r.until(1.5, func() -> bool: return z.pos.y > 2.0)
	near(p.hp, hp, 0.01, "hit through the floor")
	ok(r.until(20.0, func() -> bool: return p.hp < hp), "never came up: %s" % z.pos)
	ok(z.pos.y > 3.5, "hit from below: %s" % z.pos)
	r.done()

func test_queue_at_the_ladder() -> void:
	var r := _rig()
	var p: SimPlayer = r.player()
	p.pos = Vector3(5, 4, 5)
	p.node = r.sim.grid.node_at(p.pos)
	for i: int in 12:
		r.sim.add_zombie("runner", Vector3(3 + i % 4 * 1.4, 0, 4 + i / 4 * 1.4), 0.0)
	r.step(20 * 25)
	var up: int = 0
	for z: Zom in r.sim.zombies.values():
		up += 1 if z.pos.y > 3.0 else 0
	eq(up, 12, "up the ladder after 25 s")
	r.done()
