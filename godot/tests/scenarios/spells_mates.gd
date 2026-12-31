extends "res://tests/scenarios/spells_show.gd"
## Two real clients: the host casts, the guest films it from the side and, with --part=react, casts into what the host left.
## First --scenario=spells_mates --port=8581 --only=..., then --scenario=spells_mates --to=localhost:8581 --port=8582.
## Frames of the guest: .shots/spells_mates/<spell>_<NN>.jpg, 10 a second.

func needs_game() -> bool:
	return not Args.has("to")

func run(c: Ctx) -> void:
	if Args.has("to"):
		await _watch()
		return
	dev("god")
	await wait(0.6)
	_find_room()
	at = _fwd(5.0, 2.6)
	await tp(at, yaw)
	check(await until(func() -> bool: return ctx.players.size() >= 1, 40.0), "a guest came")
	await wait(2.0)
	if Args.text("part") == "react":
		await _set_up(c)
		return
	for id: String in _names():
		if id == "blip": # three hops there and back
			await _crowd(0)
			for i: int in 3:
				await _fresh(id)
				_aim(5.0, 0.0, 0.0)
				hold("blip", true)
				await wait(0.5)
				hold("blip", false)
				await wait(1.4)
				await tp(at, yaw)
			continue
		await _crowd(6)
		await _learn(id)
		await _fresh(id)
		_aim(6.5, 0.0, {"fireball": 0.9, "frost_shot": 0.9, "chain_lightning": 1.1}.get(id, 0.05))
		dev("freeze", {"on": false})
		_cast(id)
		await wait({"firewall": 2.6, "halo": 1.6, "ward": 3.2, "ice_wall": 2.4, "toon_trouble": 2.2, "thunder": 2.0, "pocket_hole": 2.2}.get(id, 1.5))
	await wait(0.5)

## The host lays something down and says so with its yaw; the guest does the rest.
func _set_up(_c: Ctx) -> void:
	for pair: String in ["ice", "water", "fire", "hole"]:
		await _crowd(0)
		dev("surf", {"kind": pair, "r": 2.4})
		await wait(4.0)
		await _clean()
		await wait(3.0) # the guest's spell needs its rest

func _watch() -> void:
	App.join(Args.text("to"), {"name": "Guest", "color": 2})
	check(await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 40.0), "in the running game")
	ctx = App.ctx
	if ctx == null:
		return
	ctx.player.auto = true
	dev("god")
	check(await until(func() -> bool: return ctx.players.size() >= 1, 5.0), "I see the host")
	if Args.text("part") == "react":
		await _answer()
		return
	var n: Dictionary = {}
	var now: Array = ["", 0.0]
	var dir: String = ProjectSettings.globalize_path("res://.shots/spells_mates")
	DirAccess.make_dir_recursive_absolute(dir)
	ctx.on("cast", func(e: Dictionary) -> void:
		if not e.get("free", false):
			now[0] = str(e["spell"])
			now[1] = 0.0)
	var at_host: Vector3 = ctx.players.values()[0].pos
	ctx.on("blip", func(_e: Dictionary) -> void:
		now[0] = "blip"
		now[1] = 0.0)
	var t0: int = Time.get_ticks_msec()
	var last: int = 0
	var most: float = 0.0
	var jobs: Array[int] = []
	while App.state == "game" and Time.get_ticks_msec() - t0 < 75000:
		if ctx.players.is_empty():
			break
		var q: PView = ctx.players.values()[0]
		var f := Vector3(-sin(q.yaw), 0.0, -cos(q.yaw))
		if ctx.player.pos.distance_to(q.pos) > (9.0 if now[0] == "blip" else 5.0):
			ctx.player.teleport(q.pos - f * 2.5, q.yaw, 0.0)
		var r := Vector3(cos(q.yaw), 0.0, -sin(q.yaw))
		if now[0] == "blip": # stay where it began, to see what is left behind
			camera(at_host - f * 1.8 + r * 3.4 + Vector3(0, 2.0, 0), at_host + f * 2.4 + Vector3(0, 0.9, 0), 80.0)
		else: camera(q.pos - f * 2.2 + r * 2.8 + Vector3(0, 2.1, 0), q.pos + f * 2.6 + Vector3(0, 1.0, 0), 75.0)
		await RenderingServer.frame_post_draw
		if not is_instance_valid(ctx.abilities): # the host has gone home
			break
		most = maxf(most, ctx.abilities.cost)
		var k: int = int(n.get(now[0], 0))
		if now[0] != "" and Time.get_ticks_msec() - last >= 100 and k < 45:
			last = Time.get_ticks_msec()
			n[now[0]] = k + 1
			var img: Image = get_viewport().get_texture().get_image()
			var path: String = dir.path_join("%s_%02d.jpg" % [now[0], k])
			jobs.append(WorkerThreadPool.add_task(func() -> void:
				img.resize(800, 450)
				img.save_jpg(path, 0.88)))
	for j: int in jobs: # leaving the engine with work under way ends in an abort
		WorkerThreadPool.wait_for_task_completion(j)
	print("[scenario] spells cost of the watcher: at most %.3f ms per frame" % most)

## The guest throws the other element into the host's patch: a reaction between two players.
func _answer() -> void:
	var with: Dictionary = {"ice": "fireball", "water": "chain_lightning", "fire": "frost_shot", "hole": "fireball"}
	var heard: Array[String] = []
	ctx.on("react", func(e: Dictionary) -> void: heard.append("%s by %s with %s" % [e.get("kind"), e.get("by"), e.get("with")]))
	for kind: String in with:
		if not await until(func() -> bool: return not ctx.abilities.ground.patches.is_empty(), 16.0):
			break
		var p: GroundView.Patch = ctx.abilities.ground.patches.values()[0]
		var spell: String = with[kind]
		var host: PView = ctx.players.values()[0]
		var side := Vector3(cos(host.yaw), 0, -sin(host.yaw))
		await tp(p.pos + side * 3.6, 0.0)
		look_at(p.pos)
		await _learn(spell)
		await _fresh(spell)
		heard.clear()
		var pic: String = "mates_%s_%s" % [kind, spell]
		await _snap(pic, [0.25, 0.5, 0.9], func() -> void: press("cast"))
		check(not heard.is_empty(), "%s + %s: %s" % [kind, spell, ", ".join(heard)])
		await until(func() -> bool: return ctx.abilities.ground.patches.is_empty(), 16.0)
