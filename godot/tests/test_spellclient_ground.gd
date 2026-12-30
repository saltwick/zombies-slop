extends TestCase
## Patches on the ground: the pictures and my feet know the same ones.

var rig: SpellRig

func _start() -> void:
	await tree.process_frame
	rig = SpellRig.new()
	tree.root.add_child(rig)
	rig.start()

func _done() -> void:
	rig.queue_free()
	await tree.process_frame

func _add(id: int, kind: String, x: float, more: Dictionary = {}) -> void:
	rig.ctx.emit("surf", {"k": "surf", "a": "add", "id": id, "kind": kind, "pos": Vector3(40 + x, 0, 40), "r": 2.0, "by": 1, "ttl": 5.0, "power": 1.0}.merged(more, true))

func test_the_same_kind_melts_and_other_kinds_do_not() -> void:
	await _start()
	var g: GroundView = rig.ab.ground
	_add(1, "ice", 0.0)
	_add(2, "ice", 3.0)
	_add(3, "fire", 1.0)
	_add(4, "ice", 30.0)
	eq(Array(g.patches[1].near), [g.patches[2].slot], "one knows its neighbour")
	eq(Array(g.patches[2].near), [g.patches[1].slot], "both do")
	eq(g.patches[3].near.size(), 0, "fire is no neighbour of ice")
	rig.ctx.emit("surf", {"k": "surf", "a": "morph", "id": 2, "kind": "water", "pos": g.patches[2].pos, "r": 2.0})
	eq(g.patches[1].near.size(), 0, "water is none either")
	rig.ctx.emit("surf", {"k": "surf", "a": "end", "ids": [1, 2, 3, 4], "how": "end"})
	rig.run(1.0)
	eq(g.patches.size(), 0, "all gone")
	eq(g._by_slot.filter(func(p: Variant) -> bool: return p != null).size(), 0, "and their places are free")
	await _done()

func test_many_come_and_go_and_none_is_left() -> void:
	await _start()
	var g: GroundView = rig.ab.ground
	for i: int in 400:
		_add(1000 + i, ["ice", "fire", "water", "holy", "gas", "hole", "bubble"][i % 7], (i * 7) % 30)
		if i >= 60:
			rig.ctx.emit("surf", {"k": "surf", "a": "end", "ids": [1000 + i - 60], "how": "end"})
		rig.frame(0.02)
	eq(g.patches.size(), 60, "sixty at a time")
	rig.ctx.emit("surf", {"k": "surf", "a": "list", "list": []})
	eq(g.patches.size(), 0, "a new list replaces all")
	await _done()

func test_gifts_and_the_edge_of_a_pool() -> void:
	await _start()
	_add(1, "ice", 0.0, {"speed": 0.2, "clip": Rect2(39, 39, 1.0, 3.0), "pool": 0, "ttl": -1.0})
	_add(2, "holy", 10.0, {"reload": 0.6})
	var plain: float = float(GroundPatches._row("ice")["speed"])
	near(float(rig.ctx.ground.at(Vector3(39.5, 0, 40))["speed"]), plain + 0.2, 0.001, "the owner's gift is everybody's")
	ok(rig.ctx.ground.at(Vector3(40.5, 0, 40)).is_empty(), "no ice outside the pool")
	near(rig.ctx.ground.reload_at(Vector3(50, 0, 40)), 0.6, 0.001, "quick hands on holy ground")
	near(rig.ctx.ground.reload_at(Vector3(60, 0, 40)), 1.0, 0.001, "only there")
	rig.run(2.0)
	ok(rig.ab.ground.patches.has(1), "ttl -1 stays")
	await _done()

func test_the_nearest_hole_with_a_way_out() -> void:
	await _start()
	_add(1, "hole", 0.0)
	eq(rig.ab.ground.hole_near(Vector3(40, 0, 40)), 0, "no way out, no way in")
	_add(1, "hole", 0.0, {"exit": Vector3(50, 0, 40)})
	eq(rig.ab.ground.hole_near(Vector3(42.5, 0, 40)), 1, "from its edge")
	eq(rig.ab.ground.hole_near(Vector3(45, 0, 40)), 0, "not from far")
	await _done()
