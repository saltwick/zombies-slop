extends "res://tests/scenarios/toys_show.gd"
## Two real clients: one uses every toy, the other films it. First --scenario=toys_mates --port=8461, then --scenario=toys_mates --to=localhost:8461.
## Frames of the guest go to .shots/toys_mates/NNN_<weapon>.jpg, 10 a second.

func needs_game() -> bool:
	return not Args.has("to")

func run(c: Ctx) -> void:
	if Args.has("to"):
		await _watch()
	else:
		await _act(c)

func _act(_c: Ctx) -> void:
	dev("god")
	await wait(0.6)
	_find_room()
	at = _fwd(4.0) # out of the doorway, so that somebody can stand beside me
	await tp(at, yaw)
	check(await until(func() -> bool: return ctx.players.size() >= 1, 50.0), "a guest came")
	await wait(3.0)
	if Args.text("only") == "freezer":
		check(await until(func() -> bool:
			return not ctx.players.is_empty() and ctx.row(ctx.players.keys()[0]).get("ready", false), 45.0), "guest finished loading")
		await _give("freezer")
		await _crowd(9)
		_aim(6.5, 0.15, 0.95)
		await press("fire", 3.65)
		await wait(0.6)
		await press("fire")
		await wait(1.0)
		return
	await _crowd(9)
	dev("gum", {"n": 1, "v": 15})
	await wait(1.6)
	_aim()
	await press("fire")
	await wait(0.6)
	await press("ads", 0.1)
	await wait(1.2)
	await _crowd(9)
	_aim()
	await press("melee")
	hold("fire", true)
	await wait(1.6)
	hold("fire", false)
	dev("gum", {"n": 1, "v": 0.1})
	await wait(0.5)
	await _give("shield")
	await _crowd(9)
	_aim()
	hold("ads", true)
	await wait(0.8)
	hold("ads", false)
	await wait(0.3)
	await press("fire")
	await wait(2.4)
	await _give("cards")
	for id: String in ["bunny", "moth", "gary"]:
		await _crowd(9)
		_aim(8.0)
		await _card(id)
		await press("fire")
		await wait(4.6 if id == "gary" else 2.0)
	for id: String in ["violet", "gust", "freezer", "hole"]:
		await _give(id)
		await _crowd(9)
		_aim(6.5, 0.0, 0.8)
		await press("fire", 3.5 if id == "freezer" else 1.2 if id == "violet" else 0.05)
		await wait(0.9 if id != "hole" else 2.0)
	await wait(1.0)

func _watch() -> void:
	App.join(Args.text("to"), {"name": "Guest", "color": 2})
	check(await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 40.0), "in the running game")
	ctx = App.ctx
	if ctx == null:
		return
	ctx.player.auto = true
	dev("god")
	check(await until(func() -> bool: return ctx.players.size() >= 1, 5.0), "I see the host")
	if Args.text("only") == "freezer":
		ctx.send({"t": "ready"})
	var pics: Array[PackedByteArray] = []
	var names: PackedStringArray = []
	var t0: int = Time.get_ticks_msec()
	var seen: Dictionary = {}
	for ev: String in ["card", "cfx", "gum", "lid", "flame", "cold_ray", "cold_snap", "wonder"]:
		ctx.on(ev, func(_e: Dictionary) -> void: seen[ev] = int(seen.get(ev, 0)) + 1)
	var toys: Toys = get_tree().root.find_child("Toys", true, false) as Toys
	var most: float = 0.0
	while App.state == "game" and Time.get_ticks_msec() - t0 < 100000:
		if ctx.players.is_empty():
			break
		var q: PView = ctx.players.values()[0]
		var f := Vector3(-sin(q.yaw), 0.0, -cos(q.yaw))
		var r := Vector3(cos(q.yaw), 0.0, -sin(q.yaw))
		if ctx.player.pos.distance_to(q.pos - f * 2.5) > 3.0:
			ctx.player.teleport(q.pos - f * 2.5, q.yaw, 0.0)
		var eye: Vector3 = q.pos - f * 1.5 + r * 2.6 + Vector3(0, 2.0, 0)
		var head: Vector3 = q.pos + Vector3(0, 1.7, 0)
		camera(head + (eye - head).normalized() * minf(eye.distance_to(head), ctx.grid.ray(head, (eye - head).normalized(), 4.0) - 0.3), q.pos + f * 3.0 + Vector3(0, 1.1, 0), 80.0)
		await RenderingServer.frame_post_draw
		if is_instance_valid(toys):
			most = maxf(most, toys.cost)
		if (Time.get_ticks_msec() - t0) * 0.01 >= pics.size():
			var img: Image = get_viewport().get_texture().get_image()
			img.resize(800, 450)
			pics.append(img.save_jpg_to_buffer(0.88))
			names.append("noodles" if q.hands == PView.H.FISTS else q.weapon)
	print("[scenario] toys cost of the watcher: at most %.3f ms per frame" % most)
	var expected := ["cold_ray", "cold_snap"] if Args.text("only") == "freezer" else ["card", "cfx", "gum", "lid", "flame", "cold_ray", "cold_snap", "wonder"]
	for ev: String in expected:
		check(seen.has(ev), "heard %s (%d)" % [ev, seen.get(ev, 0)])
	var dir: String = ProjectSettings.globalize_path("res://.shots/toys_mates")
	DirAccess.make_dir_recursive_absolute(dir)
	for i: int in pics.size():
		var out: FileAccess = FileAccess.open(dir.path_join("%03d_%s.jpg" % [i, names[i]]), FileAccess.WRITE)
		out.store_buffer(pics[i])
