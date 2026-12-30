extends "res://tests/scenarios/env_tour.gd"
## Things that move in the world view, without the game: door, boards, power coming on, claw machine, blockers, house rules, low quality.
## godot --path . res://tests/env_view.tscn -- --view=env_events

func run(_ctx: Ctx) -> void:
	_open("classic")
	await wait(0.4)
	await _door()
	await _boards()
	await _power()
	await _box()
	await _rules()
	for p: Array in [["classic", "tunnels:west"], ["big", "rubble:casino"], ["big", "rubble:west"], ["resort", "slide:jammed,closed:river"]]:
		await _blocked(p[0], p[1])
	_hold.queue_free()

func _look(at: Vector3, from: Vector3) -> void:
	_cam.look_at_from_position(from, at)
	ctx.camera.global_transform = _cam.global_transform
	world._enter(ctx.grid.room_at(from), true)

func _door() -> void:
	for id: String in ctx.grid.doors:
		if ctx.G["doors"].get(id, false) or not world.openings._doors.has(id):
			continue
		var d: Dictionary = world.openings._doors[id]
		var leaf: Node3D = d["leaves"][0][0]
		var n: Vector3 = leaf.global_basis.z
		_look(leaf.global_position + Vector3(0, 1.4, 0), leaf.global_position + n * 4.2 + Vector3(0, 1.7, 0))
		await frames(8)
		await shot("ev_door0")
		var before: float = leaf.rotation.y
		ctx.G["doors"][id] = true
		ctx.emit("door", {"id": id, "by": 1})
		await wait(0.15)
		await shot("ev_door1")
		await wait(2.4)
		await shot("ev_door2")
		check(absf(leaf.rotation.y - before) > 1.0, "door %s swings open" % id)
		return
	check(false, "a closed door to open")

func _boards() -> void:
	var id: String = world.openings._win_ix.keys()[0]
	var row: Dictionary = world.openings._windows[0]
	var b: Basis = row["basis"]
	ctx.emit("board", {"id": id, "n": 6})
	await wait(1.0)
	_look(row["pos"] + Vector3(0, 1.3, 0), row["pos"] + b.z * 4.0 + b.x * 1.2 + Vector3(0, 1.65, 0))
	await frames(8)
	check(int(row["n"]) == 6, "window is boarded up")
	await shot("ev_board0")
	ctx.emit("board", {"id": id, "n": 3})
	await wait(0.22)
	await shot("ev_board1")
	await wait(1.2)
	await shot("ev_board2")
	check(world.openings._moving.is_empty(), "boards come to rest")

func _power() -> void:
	var stop: Array = _stops("works")[0]
	ctx.G["power"] = false
	world.lights.set_power(false, true)
	world.mats.set_power(0.0)
	_look(stop[1], stop[0])
	await frames(10)
	await shot("ev_power0")
	ctx.G["power"] = true
	ctx.emit("poweron", {"by": 1})
	var low: float = 1.0
	var flips: int = 0
	var was: float = 0.0
	for k: int in 150:
		await get_tree().process_frame
		var l: float = world.lights.level
		if l < was - 0.02:
			flips += 1
			low = minf(low, l)
		was = l
	await wait(1.5)
	check(world.lights.level == 1.0, "power stays on")
	check(flips > 0, "lamps flicker while they wake")
	await shot("ev_power1")

func _box() -> void:
	var at: String = ctx.G["box"]["at"]
	var node: Node3D = world.props.by_id[at]["node"]
	_look(node.global_position + Vector3(0, 1.2, 0), node.global_position + node.global_basis.z * 3.6 + Vector3(0.6, 1.7, 0))
	for st: Array in [["idle", 0.8], ["roll", 1.1], ["ready", 1.2], ["moving", 0.6]]:
		ctx.G["box"] = {"at": at, "state": st[0], "weapon": "ak", "tier": 2, "by": 1}
		ctx.emit("g", ctx.G)
		await wait(st[1])
		await shot("ev_box_" + st[0])
	var spots: Array = ctx.grid.items_of("box").filter(func(i: Dictionary) -> bool: return i["id"] != at)
	ctx.G["box"] = {"at": spots[0]["id"], "state": "idle", "weapon": "", "tier": 0}
	ctx.emit("g", ctx.G)
	await frames(3)
	check(world.props.boxes.has(spots[0]["id"]) and not world.props.boxes.has(at), "claw machine moves house")

func _rules() -> void:
	var stop: Array = _stops("courtyard")[1]
	_look(stop[1], stop[0])
	world.lights.set_dim(0.35)
	world.sky.fog_mul = 3.0
	world._enter("courtyard", true)
	await frames(12)
	await shot("ev_dark_fog")
	world.lights.set_dim(1.0)
	world.sky.fog_mul = 1.0
	Settings.put("quality", "low")
	world._enter("courtyard", true)
	await frames(20)
	await shot("ev_low")
	check(not world.env.ssao_enabled, "low quality drops ssao")
	Settings.put("quality", "high")

## A passage that is shut this time has to look shut, from both sides.
func _blocked(map_id: String, picks: String) -> void:
	_open(map_id, picks)
	await wait(0.3)
	var blocks: Dictionary = world.openings._blocks
	check(not blocks.is_empty(), "%s %s puts something in the way" % [map_id, picks])
	for id: String in blocks:
		var node: Node3D = blocks[id]["node"]
		check(node.get_child_count() > 0, "blocker %s is visible" % id)
		var pos: Vector3 = blocks[id]["pos"]
		var dir: Vector3 = ctx.grid.blockers[id]["dir"] if ctx.grid.get("blockers") is Dictionary else Vector3(0, 0, 1)
		for k: int in 2:
			_look(pos + Vector3(0, 1.2, 0), pos + dir * (5.0 if k else -5.0) + Vector3(0, 1.7, 0))
			await frames(8)
			await shot("ev_block_%s_%s%d" % [map_id, id, k])
