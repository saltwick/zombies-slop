extends Scenario
## The parts of the resort that work: diving board, lazy river, pumps, wave button, steam room. Real keys where a player would press one.
## tools/run.sh --scenario=resort_rides --port=8285 --part=board|river|pumps|wave|eyes|steam [--seed=1 frozen pool, 2 drained, 5 flooded] [--time=1 with wave: frame times instead of pictures]

const STEP := 0.09

func options() -> Dictionary:
	return {"map": "resort", "difficulty": "normal", "seed": 5, "round": 6}

func run(_c: Ctx) -> void:
	ctx.player.auto = true
	dev("calm", {"on": true})
	dev("god")
	dev("points", {"n": 20000})
	dev("doors")
	await wait(0.6)
	var part: String = Args.text("part", "board")
	if not part.begins_with("pumps"):
		dev("power")
		dev("pumps", {"on": true})
	await wait(1.2)
	for one: String in part.split("+"):
		await call("_" + one)

var _film: Array[Image] = []
var _own: Camera3D

## camera() that the zombies are drawn for as well: the crowd only fills what ctx.camera sees.
func film(from: Vector3, at: Vector3 = Vector3.ZERO, fov: float = 60.0) -> void:
	if _own == null:
		_own = ctx.camera
	if not from.is_finite():
		ctx.camera = _own
	camera(from, at, fov)
	if from.is_finite():
		ctx.camera = _cam
	for n: Node in ctx.scene.find_children("*", "DiveOverlay", true, false): # what my own eyes see does not belong in it
		(n as CanvasLayer).visible = not from.is_finite()


## Pictures one after the other, for a strip. Kept in memory and written afterwards, or the writing would spoil the timing.
func strip(tag: String, n: int, every: float = STEP) -> void:
	_film.clear()
	for i: int in n:
		await RenderingServer.frame_post_draw
		_film.append(get_viewport().get_texture().get_image())
		await wait(every)
	var dir: String = ProjectSettings.globalize_path("res://.shots/" + scenario)
	var save: Callable = func(i: int) -> void:
		_film[i].shrink_x2()
		_film[i].save_png(dir.path_join("%s_%02d.png" % [tag, i]))
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(save, n))
	print("[rides] strip ", tag)

func hud(on: bool) -> void:
	ctx.hud.visible = on

func use(secs: float = 0.05) -> void:
	await wait(0.25)
	print("[rides] F would use %s, prompt %s" % [ctx.interact.target.get("id", "-"), ctx.interact.target.get("prompt", {}).get("key", "")])
	await press("interact", secs)

func _board() -> void:
	await tp(Vector3(30, 4, 9), -PI * 0.5)
	film(Vector3(39, 6.4, 17), Vector3(36, 4.4, 9), 55.0)
	await wait(0.6)
	await shot("0_board_rest")
	var top: Array = [0.0, 0.0]
	var watch: Callable = func() -> void: top[0] = maxf(top[0], ctx.player.pos.y)
	get_tree().process_frame.connect(watch)
	film(Vector3(41, 6.0, 20), Vector3(39, 5.2, 9), 62.0)
	hold("move_forward", true)
	hold("sprint", true)
	await until(func() -> bool: return ctx.player.pos.x > 34.6, 3.0)
	press("jump")
	await strip("side", 14, 0.07)
	hold("move_forward", false)
	hold("sprint", false)
	await wait(0.8)
	get_tree().process_frame.disconnect(watch)
	print("[rides] highest %.2f m over the board, ended at %s" % [top[0] - 4.0, ctx.player.pos])
	check(top[0] > 6.4, "thrown higher than an ordinary jump (%.2f)" % (top[0] - 4.0))
	film(Vector3.INF)
	await tp(Vector3(30.5, 4, 9), -PI * 0.5)
	ctx.player.pitch = -0.25
	await wait(0.4)
	hold("move_forward", true)
	await until(func() -> bool: return ctx.player.pos.x > 34.8, 3.0)
	press("jump")
	await strip("eyes", 14, 0.08)
	hold("move_forward", false)
	await wait(0.5)

## The guest jumps (resort_rides_guest.gd), I watch.
func _friend() -> void:
	check(await until(func() -> bool: return ctx.players.size() >= 1 and ctx.players.values().any(func(q: PView) -> bool: return q.id != ctx.my_id), 40.0), "a friend is here")
	var q: PView = ctx.players.values().filter(func(v: PView) -> bool: return v.id != ctx.my_id)[0]
	await tp(Vector3(50, 0, 22), 0.0)
	hud(false)
	film(Vector3(40.5, 5.2, 15), Vector3(38, 5.0, 9), 62.0)
	await until(func() -> bool: return q.pos.x > 33.6 and q.pos.y > 3.8, 40.0)
	await strip("friend", 20, 0.05)
	var up: Array = [0.0]
	var watch: Callable = func() -> void: up[0] = maxf(up[0], q.pos.y)
	get_tree().process_frame.connect(watch)
	film(Vector3(46, 2.4, 19), Vector3(45, 1.6, 9), 62.0)
	await until(func() -> bool: return q.pos.y < 3.5, 10.0)
	await until(func() -> bool: return q.pos.x > 33.6 and q.pos.y > 4.6, 20.0)
	await wait(0.5)
	await strip("splash", 16, 0.05)
	get_tree().process_frame.disconnect(watch)
	check(up[0] > 6.4, "I see the friend %.2f m above the board" % (up[0] - 4.0))
	film(Vector3.INF)
	hud(true)

func _river() -> void:
	await tp(Vector3(10, 0, 5), 0.0)
	hud(false)
	for i: int in 48:
		dev("spawn", {"n": 1, "ty": "walker", "pos": Vector3(7.0 + (i % 3) * 1.0, 0.0, 18.0 + (i / 3) * 1.0)})
	film(Vector3(5.4, 3.5, 36.4), Vector3(10, -0.5, 14), 70.0)
	await wait(0.6)
	await strip("above", 12, 0.75)
	film(Vector3.INF)
	hud(true)

func _near() -> void:
	await tp(Vector3(8, 0, 13), 0.0)
	look_at(Vector3(9, -0.4, 6))
	await wait(0.3)
	await strip("near", 4, 0.5)

func _pumps() -> void:
	await tp(Vector3(28.6, 4, 9), PI * 0.5)
	look_at(Vector3(27, 5.4, 9))
	await wait(0.5)
	await shot("pump_0_button_no_power")
	dev("power")
	await wait(4.5)
	await shot("pump_1_button_dry")
	await use()
	await tp(Vector3(33.6, -4, 47), PI * 0.5)
	look_at(Vector3(32, -2.6, 47))
	await wait(0.4)
	await shot("pump_2_blue_wheel")
	hold("interact", true)
	await wait(1.5)
	await shot("pump_3_blue_turning")
	await wait(2.0)
	hold("interact", false)
	check(ctx.G["pumps"]["pump_blue"] == true and ctx.G["pumps"]["boiler"] == false, "only the blue pump runs")
	await shot("pump_4_blue_runs")
	await tp(Vector3(43, -4, 48.6), PI * 0.5)
	look_at(Vector3(40, -2.6, 47))
	await wait(0.3)
	await tp(Vector3(42.7, -4, 47), PI * 0.5)
	look_at(Vector3(40.6, -2.6, 47))
	await wait(0.4)
	await shot("pump_5_boiler")
	hold("interact", true)
	await wait(3.6)
	hold("interact", false)
	check(ctx.G["pumps"]["boiler"] == true, "the boiler runs")
	await shot("pump_6_boiler_runs")
	await tp(Vector3(28.6, 4, 9), PI * 0.5)
	look_at(Vector3(27, 5.4, 9))
	await wait(1.0)
	await shot("pump_7_button_ready")
	await tp(Vector3(12.4, 4, 51), PI * 0.5)
	look_at(Vector3(10.4, 5.4, 51))
	await wait(1.0)
	await shot("pump_8_valve_ready")

## The painted signs, from where one walks up to them.
func _signs() -> void:
	for v: Array in [["wave", Vector3(30.6, 4, 9), Vector3(28.2, 4.4, 9)], ["steam", Vector3(16.2, 4, 51), Vector3(11.4, 4.6, 51)],
			["blue", Vector3(37.4, -4, 47.4), Vector3(33, -3.6, 47)], ["boiler", Vector3(47.2, -4, 49.6), Vector3(42.4, -3.6, 47.6)], ["deep", Vector3(43, 0.2, 22), Vector3(42, -1.4, 10)]]:
		await tp(v[1], 0.0)
		look_at(v[2])
		await wait(1.0)
		await shot("sign_" + v[0])

func _crowd(n: int) -> void:
	for i: int in n:
		dev("spawn", {"n": 1, "ty": ["walker", "walker", "runner", "spitter"][i % 4], "pos": Vector3(30.0 + (i % 10) * 2.2, 0.3, 25.0 + (i / 10) * 1.4)})
	dev("spawn", {"n": 1, "ty": "brute", "pos": Vector3(44, 0.2, 34)})

func _wave() -> void:
	await until(func() -> bool: return str(ctx.G["surges"]["wave"]["s"]) in ["ready", "rest"], 12.0)
	dev("killall")
	dev("surge", {"id": "wave"})
	await tp(Vector3(28.6, 4, 9), PI * 0.5)
	look_at(Vector3(27, 5.4, 9))
	_crowd(60)
	await wait(0.8)
	print("[rides] zombies ", ctx.zombies.size(), " ", ctx.zombies.values().slice(0, 3).map(func(z: ZView) -> Vector3: return z.pos))
	var had: int = int(ctx.me["points"])
	var price: int = int(ctx.interact.target.get("prompt", {}).get("cost", 0)) # house rules change prices
	var timed: bool = Args.text("time", "") != ""
	var frames := PackedFloat32Array()
	var watch: Callable = func() -> void: frames.append(get_process_delta_time() * 1000.0)
	if timed: # the same view with everybody alive, to compare with
		film(Vector3(53, 5.6, 38.5), Vector3(38, 0.4, 16), 70.0)
		await wait(1.5)
		get_tree().process_frame.connect(watch)
		await wait(4.0)
		_frame_times("before", frames)
		frames.clear()
		await use()
		await _rest()
		_frame_times("wave", frames)
		for i: int in 2: # again with a new crowd: what only the first one shows is loading, the rest is the wave
			dev("killall")
			dev("surge", {"id": "wave"})
			_crowd(60)
			await wait(1.5)
			frames.clear()
			dev("surge", {"id": "wave", "go": true})
			await _rest()
			_frame_times("wave %d, %d left of 61" % [i + 2, ctx.zombies.size()], frames)
		get_tree().process_frame.disconnect(watch)
	else:
		await use()
		await wait(0.4)
		hud(false)
		await shot("wave_0_alarm")
		film(Vector3(53, 5.6, 38.5), Vector3(38, 0.4, 16), 70.0)
		await wait(2.0)
		await strip("wave", 24, 0.2)
		await wait(2.5)
	hud(true)
	film(Vector3.INF)
	await wait(1.0)
	await shot("wave_9_after")
	var zone: SurgeZone = SurgeZone.of(ctx.grid, ctx.grid.items["wave"])
	var left: Array = ctx.zombies.values().filter(func(z: ZView) -> bool: return zone.holds(z.pos, 2.0)).map(func(z: ZView) -> String: return z.type)
	var brute: bool = ctx.zombies.values().any(func(z: ZView) -> bool: return z.type == "brute") # may have walked up to me by now
	check(brute and left.count("brute") == left.size(), "who is left on the floor: %s, up here: %d" % [left, ctx.zombies.size() - left.size()])
	check(timed or price >= 1000 and int(ctx.me["points"]) == had - price + 800, "paid %d, got 800 back (%d)" % [price, int(ctx.me["points"]) - had])

## Until the running wave is over.
func _rest() -> void:
	await wait(1.0)
	await until(func() -> bool: return str(ctx.G["surges"]["wave"]["s"]) == "rest", 16.0)

## Average, worst and when the slow ones came, in seconds after the start.
func _frame_times(what: String, frames: PackedFloat32Array) -> void:
	var sum: float = 0.0
	var worst: float = 0.0
	var slow: Array[String] = []
	for ms: float in frames:
		sum += ms
		worst = maxf(worst, ms)
		if ms > 40.0:
			slow.append("%.0f ms at %.2f s" % [ms, sum / 1000.0])
	print("[rides] %s: %.1f ms a frame, worst %.1f ms, %d frames, slow: %s" % [what, sum / maxi(1, frames.size()), worst, frames.size(), ", ".join(slow)])

func _eyes() -> void:
	dev("surge", {"id": "wave"})
	await tp(Vector3(46, 0, 27), 0.0)
	look_at(Vector3(44, 1.8, 8))
	_crowd(20)
	await wait(0.6)
	var hp: float = float(ctx.me["hp"])
	dev("surge", {"id": "wave", "go": true})
	await wait(3.4)
	await strip("eyes_wave", 24, 0.16)
	await wait(1.0)
	check(float(ctx.me["hp"]) >= hp and not ctx.player.down, "not hurt")
	check(ctx.grid.node_at(ctx.player.pos) >= 0, "on the map at %s" % ctx.player.pos)
	var at: Vector3 = ctx.player.pos
	await press("move_forward", 0.5)
	check(ctx.player.pos.distance_to(at) > 0.8, "I can walk again")

func _steam() -> void:
	dev("surge", {"id": "steam"})
	await tp(Vector3(14.4, 4, 47.4), PI * 0.5)
	look_at(Vector3(7, 5.2, 53))
	for i: int in 10:
		dev("spawn", {"n": 1, "ty": "walker", "pos": Vector3(5.6 + (i % 3) * 1.5, 4, 51.4 + (i / 3) * 1.2)})
	await wait(1.0)
	hud(false)
	await shot("steam_0_before")
	hud(true)
	await tp(Vector3(12.4, 4, 51), PI * 0.5)
	look_at(Vector3(10.4, 5.4, 51))
	await wait(0.3)
	await shot("steam_1_valve")
	await use(0.9)
	check(str(ctx.G["surges"]["steam"]["s"]) == "warn", "the valve turned: %s" % [ctx.G["surges"]["steam"]])
	await until(func() -> bool: return str(ctx.G["surges"]["steam"]["s"]) == "rest", 9.0)
	await tp(Vector3(5.2, 4, 53), -PI * 0.5)       # the bait: they follow me into the glass room
	look_at(Vector3(12, 5, 51))
	hud(false)
	film(Vector3(13.6, 6.3, 48.2), Vector3(7.4, 4.9, 53), 60.0)
	await until(func() -> bool: return ctx.zombies.values().filter(func(z: ZView) -> bool: return z.pos.x < 10.0 and z.pos.z > 50.0).size() >= 8, 8.0)
	dev("surge", {"id": "steam"})
	dev("surge", {"id": "steam", "go": true})
	await strip("steam", 20, 0.4)
	film(Vector3.INF)
	hud(true)
	await shot("steam_9_after")
	var zone: SurgeZone = SurgeZone.of(ctx.grid, ctx.grid.items["steam"])
	print("[rides] left inside ", ctx.zombies.values().filter(func(z: ZView) -> bool: return zone.holds(z.pos, 2.0)).size(), " of ", ctx.zombies.size())
	await until(func() -> bool: return str(ctx.G["surges"]["steam"]["s"]) == "rest", 6.0)
	dev("surge", {"id": "steam"})
	dev("surge", {"id": "steam", "go": true})
	await wait(3.4)
	await shot("steam_8_from_inside")

## The guest stands in the steam, goes down, I pick them up. God mode is only mine.
func _rescue() -> void:
	check(await until(func() -> bool: return ctx.players.values().any(func(v: PView) -> bool: return v.id != ctx.my_id), 40.0), "a friend is here")
	var q: PView = ctx.players.values().filter(func(v: PView) -> bool: return v.id != ctx.my_id)[0]
	dev("surge", {"id": "steam"})
	await tp(Vector3(12.4, 4, 51), PI * 0.5)
	check(await until(func() -> bool: return q.pos.distance_to(Vector3(8, 4, 53)) < 1.5, 30.0), "they are in the glass room")
	look_at(Vector3(10.4, 5.4, 51))
	await use(0.9)
	check(await until(func() -> bool: return q.has("DOWN"), 9.0), "they went down in the steam")
	look_at(Vector3(8, 4.4, 53))
	await shot("rescue_0_down")
	await until(func() -> bool: return str(ctx.G["surges"]["steam"]["s"]) == "rest", 8.0)
	await tp(Vector3(9.2, 4, 53.0), PI * 0.5)
	look_at(Vector3(q.pos.x, 4.3, q.pos.z))
	await wait(0.4)
	hold("interact", true)
	await wait(1.0)
	await shot("rescue_1_reviving")
	check(await until(func() -> bool: return not q.has("DOWN"), 8.0), "back on their feet")
	hold("interact", false)
	await wait(0.4)
	await shot("rescue_2_up")

## A new run in the same session, as the dev panel starts it: everything of mine has to let go of the old world.
func _again() -> void:
	dev("surge", {"id": "wave", "go": true})
	await tp(Vector3(46, 0, 27), 0.0)
	await wait(4.5)
	var old: int = ctx.get_instance_id()
	dev("layout", {"group": "pool", "option": "drained"})
	check(await until(func() -> bool: return App.state == "game" and App.ctx != null and App.ctx.get_instance_id() != old and not App.ctx.me.is_empty(), 50.0), "a new run with the pool %s" % (App.ctx.layout.picks.get("pool") if App.ctx and App.ctx.layout else "?"))
	ctx = App.ctx
	await wait(1.0)
	check(ctx.G["pumps"].values() == [false, false], "pumps are off again: %s" % [ctx.G["pumps"]])
	check(AudioServer.get_bus_effect_count(AudioServer.get_bus_index("SFX")) == 1, "nothing left on the sound bus")
	await shot("again")
