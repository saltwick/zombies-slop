extends Scenario
## Pictures of every special weapon in the real game. --part=cards|big|lid|noodle|flame|wonder (default all). Zombies stand still unless a part says otherwise.

var at: Vector3
var yaw: float = 0.0
var pre: String = ""

func options() -> Dictionary:
	return {"map": "classic", "seed": 5, "round": 6}

func run(_c: Ctx) -> void:
	var part: String = Args.text("part", "all")
	dev("god")
	await wait(1.0)
	_find_room()
	await tp(at, yaw)
	if part == "film":
		await _film()
	if part == "load":
		await _load()
	for p: String in ["cards", "big", "lid", "noodle", "flame", "wonder"]:
		if part == p or part == "all":
			pre = p + "_"
			await call("_" + p)
	var toys: Toys = ctx.scene.find_child("Toys", true, false) as Toys
	if toys == null:
		toys = get_tree().root.find_child("Toys", true, false) as Toys
	check(toys != null, "toys module runs")
	if toys:
		print("[scenario] toys cost %.3f ms per frame" % toys.cost)

## Short clips: --part=film --only=bunny,gary,lid,... Frames go to .shots/toys_film/<name>/, 15 a second.
func _film() -> void:
	for id: String in Args.text("only", "bunny,lid,noodle").split(","):
		var gun: String = {"lid": "shield", "flame": "violet", "noodle": ""}.get(id, "cards" if Data.t("cards").has(id) else id)
		if gun != "" and ctx.weapons.current != gun:
			await _give(gun)
		if id != "noodle" and float(ctx.me.get("gum", 0.0)) > 0.0: # somebody dropped a pickle
			dev("gum", {"n": 1, "v": 0.05})
			await wait(0.5)
		await _crowd(10)
		dev("freeze", {"on": false})
		_aim(7.0, 0.0, 1.1)
		match id:
			"lid":
				await _roll(id, 3.6, [[0.2, func() -> void: hold("ads", true)], [0.7, func() -> void: ctx.emit("block", {"k": "block", "pid": ctx.my_id})],
					[1.2, func() -> void: hold("ads", false)], [1.4, func() -> void: press("melee")], [2.0, func() -> void: press("fire")]])
			"noodle":
				dev("gum", {"n": 1, "v": 60})
				await _roll(id, 4.6, [[1.0, func() -> void: press("fire")], [1.6, func() -> void: press("ads", 0.1)],
					[2.7, func() -> void: hold("fire", true)], [4.1, func() -> void: hold("fire", false)]])
			"freezer":
				dev("freeze", {"on": true})
				_aim(6.5, 0.15, 0.95)
				await _roll(id, 5.6, [[0.3, func() -> void: hold("fire", true)], [3.95, func() -> void: hold("fire", false)], [4.58, func() -> void: press("fire")]])
			"flame":
				await _roll(id, 3.0, [[0.3, func() -> void: hold("fire", true)], [2.3, func() -> void: hold("fire", false)]])
			_:
				if gun == "cards":
					await _card(id)
				await _roll(id, {"gary": 5.4, "rent": 6.0, "moth": 4.0, "kettle": 4.0, "hole": 4.6, "bees": 4.0}.get(id, 2.8), [[0.3, func() -> void: press("fire")]])

## Seven bots and me, everybody with the same kind of toy, plus as many guests as the server allows. Needs --bots=7.
func _load() -> void:
	var toys: Toys = get_tree().root.find_child("Toys", true, false) as Toys
	check(await until(func() -> bool: return ctx.players.size() >= 7, 8.0), "%d teammates" % ctx.players.size())
	var ids: Array = [ctx.my_id] + ctx.players.keys()
	var foam: Array[bool] = [false]
	ctx.on("snapshot", func(_s: Dictionary) -> void:
		for r: Dictionary in ctx.G["players"]:
			r["gum"] = 60.0 if foam[0] else 0.0
			r["fists"] = 1)
	var most: Dictionary = Data.t("card_rules")["limit"]
	var say := func(e: Dictionary) -> void: ctx.emit("cfx", e)
	await _crowd(24)
	for what: String in ["nothing", "gum", "flame", "wonder"]:
		foam[0] = what == "gum"
		if what != "nothing":
			for ty: String in ["moth", "kettle", "pal"]:
				for i: int in int(most[ty + "s"]):
					say.call({"a": "sum", "id": 9000 + i + 20 * ty.length(), "ty": ty, "pid": ids[i], "pap": false, "s": 6.0, "pos": _fwd(4.0, i - 3.0)})
			for i: int in int(most["bunnies"]) / 4:
				say.call({"a": "bun", "id": 9500 + i * 4, "n": 4, "pos": at, "yaw": yaw})
			say.call({"a": "gary", "pos": at + Vector3(0, 1.6, 0), "yaw": yaw, "dir": 1, "c": 5.0})
			say.call({"a": "rent", "pos": _fwd(9.0), "yaw": yaw, "h": 5.0, "wait": 2.6})
		await wait(0.6)
		var spent: float = 0.0
		var n: int = 0
		toys.watch.resize(toys.list.size())
		toys.watch.fill(0)
		var t0: int = Time.get_ticks_msec()
		var next: float = 0.0
		var f0: int = Engine.get_frames_drawn()
		while Time.get_ticks_msec() - t0 < 3500:
			var t: float = (Time.get_ticks_msec() - t0) * 0.001
			if t >= next:
				next += 0.1
				for i: int in ids.size():
					var d: Vector3 = (_fwd(6.0, i - 3.5) - at).normalized()
					if what == "gum" and i > 0:
						ctx.emit("gum", {"pid": ids[i], "a": "g", "d": d, "l": 5.0})
					elif what == "flame":
						ctx.emit("flame", {"pid": ids[i], "pap": i % 2 == 0, "d": d})
					elif what == "wonder" and int(t * 10.0) % 8 == i:
						ctx.emit("wonder", {"pid": ids[i], "pos": _fwd(7.0, i - 3.5) + Vector3(0, 1, 0), "fx": ["gust", "shrink", "hole", "bees"][i % 4], "r": 5.0, "dir": d, "dur": 2.0, "f": 9900 + i})
			await get_tree().process_frame
			spent += toys.last
			n += 1
		print("[scenario] load %s: toys %.3f ms per frame (mean of %d), %.1f frames a second" % [what, spent / n, n, (Engine.get_frames_drawn() - f0) / 3.5])
		var each: String = ""
		for i: int in toys.list.size():
			each += " %s %d" % [toys.list[i].name, toys.watch[i] / n]
		print("[scenario]   microseconds each:" + each)
		toys.watch.clear()
		await shot("load_" + what)
		await wait(3.0)

func _roll(id: String, secs: float, cues: Array) -> void:
	var got: Array[Image] = []
	var t0: int = Time.get_ticks_msec()
	var next: int = 0
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		await RenderingServer.frame_post_draw
		var t: float = (Time.get_ticks_msec() - t0) * 0.001
		if next < cues.size() and t >= float(cues[next][0]):
			(cues[next][1] as Callable).call()
			next += 1
		if t * 15.0 >= got.size():
			got.append(get_viewport().get_texture().get_image())
	var dir: String = ProjectSettings.globalize_path("res://.shots/toys_film/" + id)
	DirAccess.make_dir_recursive_absolute(dir)
	for i: int in got.size():
		got[i].resize(800, 450)
		got[i].save_jpg(dir.path_join("%03d.jpg" % i), 0.9)
	print("[scenario] film %s: %d frames" % [id, got.size()])

## The longest free view from around the start, so effects have room.
func _find_room() -> void:
	var best: float = 0.0
	var from: Vector3 = ctx.player.pos
	for ix: int in range(-6, 7):
		for iz: int in range(-6, 7):
			var p: Vector3 = from + Vector3(ix * 1.5, 0.0, iz * 1.5)
			if ctx.grid.blocked(p, 0.5, 1.8, 0.1) or absf(ctx.grid.floor_at(p + Vector3(0, 0.5, 0), p.y) - from.y) > 0.1:
				continue
			for a: int in 8:
				var y: float = a * TAU / 8.0
				var d := Vector3(-sin(y), 0.0, -cos(y))
				var l: float = INF
				for s: float in [-0.25, 0.0, 0.25]:
					l = minf(l, ctx.grid.ray(p + Vector3(0, 1.2, 0), d.rotated(Vector3.UP, s), 26.0))
				if l > best:
					best = l
					at = p
					yaw = y
	print("[scenario] room of %.1f m at %s" % [best, at])

func _fwd(m: float, side: float = 0.0) -> Vector3:
	return at + Vector3(-sin(yaw), 0.0, -cos(yaw)) * m + Vector3(cos(yaw), 0.0, -sin(yaw)) * side

func _crowd(n: int = 10, ty: String = "walker") -> void:
	await tp(at, yaw)
	dev("killall")
	await wait(0.3)
	dev("freeze", {"on": false})
	for i: int in n:
		dev("spawn", {"n": 1, "ty": ty, "pos": _fwd(4.5 + 1.6 * int(i / 3), (i % 3 - 1) * 1.8 + 0.4 * (i % 2))})
	await wait(1.3)
	dev("freeze", {"on": true})
	await wait(0.2)

func _aim(m: float = 7.0, side: float = 0.0, up: float = 1.0) -> void:
	look_at(_fwd(m, side) + Vector3(0, up, 0))

## Grabs first and saves later: writing a picture takes longer than most of these last.
func _snap(n: String, times: Array, start: Callable) -> void:
	start.call()
	var t0: int = Time.get_ticks_msec()
	var got: Array[Image] = []
	for t: float in times:
		while Time.get_ticks_msec() - t0 < int(t * 1000.0):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		got.append(get_viewport().get_texture().get_image())
	var dir: String = ProjectSettings.globalize_path("res://.shots/" + scenario)
	DirAccess.make_dir_recursive_absolute(dir)
	for i: int in got.size():
		got[i].save_png(dir.path_join("%s%s_%03d.png" % [pre, n, roundi(float(times[i]) * 100.0)]))

func _give(id: String, pap: bool = false) -> void:
	dev("weapon", {"w": id, "tier": 3, "pap": pap})
	check(await until(func() -> bool: return ctx.weapons.current == id, 4.0), "got " + id)
	await wait(0.8)

func _card(id: String) -> void:
	dev("card", {"l": [id], "free": true})
	await wait(0.1)

func _cards() -> void:
	await _give("cards")
	for id: String in Args.text("only", "bunny,mat,clamp,bill,moth,kettle,nurse,debt").split(","):
		await _crowd(9)
		_aim(7.0, 0.0, 0.8)
		await _card(id)
		if id == "mat":
			_aim(4.0, 0.0, 0.0)
		var times: Array = {"bunny": [0.35, 0.9, 1.4], "mat": [0.8, 1.5], "clamp": [0.8, 1.2], "bill": [0.85, 1.1], "moth": [1.3, 1.9], "kettle": [1.4, 2.0], "nurse": [0.8, 1.3], "debt": [0.3, 1.2]}[id]
		var hit: Array[bool] = [false]
		if id == "mat":
			ctx.on("cfx", func(e: Dictionary) -> void: hit[0] = hit[0] or e["a"] == "snap")
		await _snap(id, times, func() -> void: press("fire"))
		if id == "mat":
			dev("freeze", {"on": false})
			check(await until(func() -> bool: return hit[0], 6.0), "somebody stepped on the mat")
			await _snap("snap", [0.05, 0.2, 0.5], func() -> void: pass)
		if id in ["moth", "kettle"]:
			camera(_fwd(8.5, 1.5) + Vector3(0, 1.7, 0), _fwd(2.0) + Vector3(0, 1.9, 0))
			await wait(0.3)
			await shot(pre + id + "_out")
			camera(Vector3.INF)

func _big() -> void:
	await _give("cards")
	for id: String in ["gary", "rent"]:
		await _crowd(12)
		_aim(9.0, 0.0, 1.6)
		await _card(id)
		await _snap(id, [0.9, 1.4, 2.1, 2.9, 3.6, 4.4] if id == "gary" else [1.3, 2.0, 2.9, 3.2, 3.6, 4.6, 5.3], func() -> void: press("fire"))
		await wait(1.0)

func _lid() -> void:
	await _give("shield")
	await _crowd(9)
	_aim()
	await shot(pre + "idle")
	hold("ads", true)
	await wait(0.4)
	await shot(pre + "guard")
	ctx.emit("block", {"k": "block", "pid": ctx.my_id})
	await wait(0.22)
	await shot(pre + "ouch")
	hold("ads", false)
	await wait(0.5)
	await _snap("bash", [0.09, 0.2], func() -> void: press("melee"))
	await wait(0.7)
	await _snap("throw", [0.05, 0.14, 0.24, 0.4, 0.7, 1.1], func() -> void: press("fire"))
	await until(func() -> bool: return not ctx.weapons.kinds["shield"].out, 6.0)
	await wait(0.05)
	await shot(pre + "home")

func _noodle() -> void:
	await _crowd(9)
	_aim(5.0, 0.0, 1.1)
	await _snap("eat", [0.25, 0.45, 0.75, 1.3], func() -> void: dev("gum", {"n": 1, "v": 60}))
	await wait(0.8)
	await _snap("poke", [0.05, 0.11, 0.2, 0.35, 0.6], func() -> void: press("fire"))
	await wait(0.4)
	await _snap("clap", [0.25, 0.37, 0.45, 0.62, 0.9], func() -> void: press("ads", 0.1))
	await _crowd(9)
	hold("fire", true)
	await _snap("flail", [0.5, 0.62, 0.9], func() -> void: pass)
	hold("fire", false)
	await wait(1.6)
	dev("killall")
	await wait(0.4)
	ctx.player.yaw = yaw + 0.55 # the wall beside the crowd
	ctx.player.pitch = 0.25
	await _snap("yoink", [0.08, 0.2, 0.4], func() -> void: press("ads", 0.1))
	await wait(1.0)
	dev("gum", {"n": 1, "v": 3})
	await wait(2.6)
	await shot(pre + "limp")
	await wait(1.5)

func _flame() -> void:
	await _give("violet")
	await _crowd(9)
	_aim(6.0, -1.0, 1.0)
	hold("fire", true)
	await _snap("pour", [0.15, 0.5, 0.9], func() -> void: pass)
	ctx.player.yaw += 0.5
	await wait(0.1)
	await shot(pre + "turn")
	hold("fire", false)
	await wait(0.2)
	await shot(pre + "off")

func _wonder() -> void:
	for id: String in Args.text("only", "gust,freezer,shrink,hole,bees,raygun,goose").split(","):
		await _give(id)
		await _crowd(9)
		_aim(6.5, 0.0, 0.7)
		if id == "freezer":
			_aim(6.5, 0.15, 0.95)
			await _snap(id, [0.35, 1.6, 2.68, 3.55], func() -> void: hold("fire", true))
			hold("fire", false)
			continue
		await _snap(id, {"gust": [0.08, 0.2, 0.45], "shrink": [0.15, 0.3, 0.8], "hole": [0.3, 0.8, 2.0], "bees": [0.3, 1.0, 1.8], "raygun": [0.12, 0.2], "goose": [0.25, 0.4]}[id], func() -> void: press("fire"))
