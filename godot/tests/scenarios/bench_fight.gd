extends Scenario
## tools/fight.sh [map] [quality] [count] [--bench-secs=15] [--picture=name] [--no-magic]
## Real module callbacks, timed in scene-tree order without replacing any game code.
class Stamp extends Node:
	var us: int
	func _process(_dt: float) -> void:
		us = Time.get_ticks_usec()

var _starts: Array[Stamp] = []
var _ends: Array[Stamp] = []
var _names: Array[String] = []
var _totals := PackedFloat64Array()
var _spots := PackedVector3Array()
var _rng := RandomNumberGenerator.new()
var _count: int
var _next: int
var _cast: int
var _casts: int
var _kills: int
var _target: ZView
var _pre: int
var _main: int
var _casting: bool
var _magic := true

func options() -> Dictionary:
	return {"seed": 5, "round": 12}

func _bracket(n: Node, key: String) -> void:
	var parent := n.get_parent()
	var a := Stamp.new()
	var b := Stamp.new()
	parent.add_child(a)
	parent.add_child(b)
	parent.move_child(a, n.get_index())
	parent.move_child(b, n.get_index() + 1)
	_names.append(key)
	_starts.append(a)
	_ends.append(b)
	_totals.append(0.0)

func _prepare() -> void:
	_count = clampi(Args.num("zombies", 200), 1, 240)
	_magic = not Args.has("no-magic")
	_rng.seed = int(ctx.G.seed)
	seed(_rng.seed)
	dev("god")
	dev("give", {"w": "ak", "tier": 4, "pap": true})
	dev("perk", {"id": "speed"})
	if _magic:
		dev("learn", {"school": "fire"})
	ctx.on("cast", func(_e: Dictionary) -> void: _casts += 1)
	ctx.on("zdie", func(_e: Dictionary) -> void: _kills += 1)
	# Optional arena sample. Use a known clear floor position so rebuilds compare the same encounter.
	if Args.has("fight-at"):
		var point := Args.text("fight-at").split_floats(",")
		dev("doors")
		await wait(0.5)
		await tp(Vector3(point[0], point[1], point[2]))
		await wait(0.3)
		print("[fight] arena ", ctx.grid.room_at(ctx.player.eye_pos() - Vector3.UP), " ", ctx.player.eye_pos())
	var eye := ctx.player.eye_pos()
	for i in ctx.grid.node_count():
		var p := ctx.grid.node_center(i)
		var ray := p + Vector3.UP - eye
		if ray.length() < 4.0 or ray.length() > 18.0 or absf(ray.y) > 2.0:
			continue
		if not ctx.grid.blocked(p, 0.4, 1.8) and ctx.grid.ray(eye, ray.normalized(), ray.length()) >= ray.length():
			_spots.append(p)
	check(not _spots.is_empty(), "spawn points in sight")
	await wait(0.35)
	if _magic:
		ctx.abilities.select("fire", "fireball")
	for i in 8:
		_refill()
		await wait(0.1)
	hold("fire", true)

func _refill() -> void:
	var missing := _count - int(App.server.stats().get("zombies", 0))
	for i in mini(32, missing):
		var p := _spots[_rng.randi_range(0, _spots.size() - 1)]
		dev("spawn", {"pos": p, "ty": "runner" if _rng.randf() < 0.33 else "walker"})

func _drive(now: int) -> void:
	if now >= _next:
		_next = now + 100000
		_refill()
		_target = ctx.weapons.hits.pick(ctx.player.eye_pos(), ctx.player.look_dir(), 30.0, -1.0)
	if _target:
		look_at(_target.pos + Vector3.UP * _target.height * 0.73)
	if _magic and now >= _cast:
		_cast = now + (2400000 if _casting else 160000)
		_casting = not _casting
		hold("cast", _casting)

func _before_draw() -> void:
	_main = Time.get_ticks_usec() - _pre

func _pipelines() -> PackedInt64Array:
	var counts := PackedInt64Array()
	for key in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		counts.append(int(Performance.get_monitor(key)))
	return counts

func _low(samples: PackedFloat64Array, fraction: float) -> float:
	var n := maxi(1, ceili(samples.size() * fraction))
	var total := 0.0
	for i in n:
		total += samples[-1-i]
	return 1000.0 * n / total

func run(c: Ctx) -> void:
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	check(c.game.failed.is_empty() and c.hud != null and c.audio != null and c.fx != null, "full client")
	_bracket(c.game.get_node("EntitySync"), "decode")
	for node: Node in [c.crowd, c.fx, c.world, c.audio, c.hud, c.weapons, c.game.get_node("Toys"), c.abilities]:
		_bracket(node, str(node.name))
	var a := Stamp.new()
	var b := Stamp.new()
	a.process_priority = -101
	b.process_priority = -99
	add_child(a)
	add_child(b)
	_starts.append(a)
	_ends.append(b)
	_names.append("poll_events")
	_totals.append(0.0)
	var initial := _pipelines()
	await _prepare()
	if _spots.is_empty():
		return
	RenderingServer.frame_pre_draw.connect(_before_draw)
	var warm := Time.get_ticks_usec()
	var picture := Args.text("picture")
	while Time.get_ticks_usec() - warm < Args.num("warm", 10) * 1000000:
		_drive(Time.get_ticks_usec())
		if picture != "" and Time.get_ticks_usec() - warm > 2000000:
			await shot(picture)
			picture = ""
		await get_tree().process_frame
	var start_counts := _pipelines()
	var samples := PackedFloat64Array()
	var peak := 0.0
	var peak_main := 0.0
	var peak_at := 0.0
	var peak_times := PackedFloat64Array()
	peak_times.resize(_names.size())
	var main := 0.0
	var render := 0.0
	var gpu := 0.0
	var alive := 0.0
	var visible := 0.0
	var draws := 0.0
	var over := Vector3i.ZERO
	var kills := _kills
	var casts := _casts
	var start := Time.get_ticks_usec()
	var prev := start
	var end := start + clampi(Args.num("bench-secs", 15), 1, 35) * 1000000
	print("[fight] sampling")
	while prev < end:
		_pre = Time.get_ticks_usec()
		_drive(_pre)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - prev) * 0.001
		prev = now
		samples.append(ms)
		over += Vector3i(int(ms > 6.25), int(ms > 16), int(ms > 30))
		if ms > peak:
			peak = ms
			peak_at = (now - start) * 0.000001
			peak_main = _main * 0.001
			for i in _names.size():
				peak_times[i] = (_ends[i].us - _starts[i].us) * 0.001
		main += _main * 0.001
		render += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		alive += c.zombies.size()
		visible += c.crowd.visible_count
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		for i in _names.size():
			_totals[i] += (_ends[i].us - _starts[i].us) * 0.001
	hold("fire", false)
	hold("cast", false)
	RenderingServer.frame_pre_draw.disconnect(_before_draw)
	var final := _pipelines()
	for i in final.size():
		final[i] -= start_counts[i]
		start_counts[i] -= initial[i]
	samples.sort()
	var n := samples.size()
	var cpu := {}
	var worst := {}
	for i in _names.size():
		worst[_names[i]] = snappedf(peak_times[i], 0.001)
		cpu[_names[i]] = snappedf(_totals[i] / n, 0.001)
	print("[fight] map=%s quality=%s seed=%s count=%d alive=%.1f submitted=%.1f kills=%d casts=%d frames=%d" % [c.G.map, Settings.value("quality"), c.G.seed, _count, alive/n, visible/n, _kills-kills, _casts-casts, n])
	print("[fight] fps=%.1f low1=%.1f low0.1=%.1f worst_ms=%.2f over6.25=%d over16=%d over30=%d main_ms=%.3f render_ms=%.3f gpu_ms=%.3f draws=%.0f" % [n*1e6/(prev-start), _low(samples,0.01), _low(samples,0.001), samples[-1], over.x, over.y, over.z, main/n, render/n, gpu/n, draws/n])
	print("[fight] CPU ms ", cpu, " sim ", App.server.stats())
	print("[fight] slowest at %.3f s, %.3f ms on main " % [peak_at, peak_main], worst)
	print("[fight] pipelines canvas mesh surface draw specialization warm=", start_counts, " play=", final)
	check(gpu > 0.0 and alive/n > _count*0.85 and _kills > 0 and (not _magic or _casts > 0), "GPU, horde, deaths and spells")
