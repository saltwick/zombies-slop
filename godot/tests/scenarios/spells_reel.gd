extends "res://tests/scenarios/spells_show.gd"
## Moving pictures of the spells: --only=a,b --tag=after --fps=30 [--view=me|side] [--map=..] [--look=dark]. Frames and their times land in
## .shots/spells/<tag>/<view>/<spell>/, tools/spell_film.sh makes clips of them. --part=door films the Fire Wall round a door frame.

const SECS := {"firewall": 4.6, "halo": 3.4, "thunder": 2.4, "pocket_hole": 4.6, "bubble": 3.4, "frost_shot": 2.4, "ice_wall": 4.0, "toon_trouble": 3.0, "ward": 4.0}

func run(c: Ctx) -> void:
	dev("god")
	await wait(1.0)
	_find_room()
	at = _fwd(5.0, 2.6)
	await tp(at, yaw)
	for up: String in Args.text("ups", "").split(",", false):
		dev("glow", {"id": up})
	await call("_" + Args.text("part", "reel"))
	print("[scenario] spells cost %.3f ms per frame" % c.abilities.cost)

func _reel() -> void:
	var side: bool = Args.text("view", "me") == "side"
	for id: String in _names():
		var blip: bool = id == "blip"
		await _crowd(4 if blip else 9)
		if not blip:
			await _learn(id)
		await _fresh(id)
		dev("freeze", {"on": id in ["smite", "halo"]})
		_aim(7.0, 0.0, {"fireball": 0.9, "frost_shot": 0.9, "chain_lightning": 1.1}.get(id, 0.3))
		if Args.text("view", "me") == "top":
			camera(_fwd(3.4) + Vector3(0, 3.3, 0), _fwd(7.2), 75.0)
		elif side:
			camera(_fwd(-2.6, 3.4) + Vector3(0, 2.3, 0), _fwd(4.0) + Vector3(0, 1.0, 0), 70.0)
		var cues: Array = [[0.25, func() -> void: _cast(id)]]
		if blip:
			_aim(8.0, 0.0, 0.0)
			cues = [[0.15, func() -> void: hold("blip", true)], [0.9, func() -> void: hold("blip", false)], [1.0, func() -> void: ctx.player.yaw += PI]]
		await film(id, float(Args.text("secs", str(SECS.get(id, 2.2)))), cues)
		hold("move_forward", false)
		camera(Vector3.INF)
		await wait(0.6)

## Records what is on screen for so many seconds; cues = [[second, func], ...].
func film(n: String, secs: float, cues: Array) -> void:
	var fps: float = float(Args.text("fps", "30"))
	var dir: String = ProjectSettings.globalize_path("res://.shots/spells/%s/%s/%s" % [Args.text("tag", "after"), Args.text("view", "me"), n])
	DirAccess.make_dir_recursive_absolute(dir)
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	var t0: int = Time.get_ticks_msec()
	var next: int = 0
	var times: PackedStringArray = []
	var jobs: Array[int] = []
	var due: float = 0.0
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		await RenderingServer.frame_post_draw
		var t: float = (Time.get_ticks_msec() - t0) * 0.001
		while next < cues.size() and t >= float(cues[next][0]):
			(cues[next][1] as Callable).call()
			next += 1
		if t >= due:
			due = maxf(due + 1.0 / fps, t - 0.5 / fps)
			var img: Image = get_viewport().get_texture().get_image()
			var path: String = dir.path_join("%04d.jpg" % times.size())
			times.append("%.3f" % t)
			jobs.append(WorkerThreadPool.add_task(func() -> void: img.save_jpg(path, 0.92)))
	for j: int in jobs:
		WorkerThreadPool.wait_for_task_completion(j)
	var f := FileAccess.open(dir.path_join("times.txt"), FileAccess.WRITE)
	f.store_string("\n".join(times))
	print("[scenario] film %s: %d frames in %.1f s" % [n, times.size(), secs])

## The Fire Wall round the frame of a door, and a crowd that comes through it. --door=<id>
func _door() -> void:
	dev("doors")
	await _learn("firewall")
	var id: String = Args.text("door", "")
	var row: Dictionary = {}
	for k: String in ctx.grid.doors:
		var d: Dictionary = ctx.grid.doors[k]
		if k == id or (id == "" and (row.is_empty() or (d["pos"] as Vector3).distance_to(ctx.player.pos) < (row["pos"] as Vector3).distance_to(ctx.player.pos))):
			row = d
	var f: Vector3 = row["dir"]
	var t := Vector3(-f.z, 0.0, f.x)
	var mid: Vector3 = row["pos"]
	var deep: float = absf((row["size"] as Vector3).dot(f)) * 0.5
	var half: float = absf((row["size"] as Vector3).dot(t)) * 0.5
	if ctx.grid.ray(mid + Vector3.UP - f * (deep + 0.3), -f, 9.0) > ctx.grid.ray(mid + Vector3.UP + f * (deep + 0.3), f, 9.0):
		f = -f # from the side with more room
	at = mid + f * (deep + float(Args.text("back", "5.2"))) + t * 0.7
	at.y = ctx.grid.floor_at(at + Vector3.UP)
	yaw = atan2(f.x, f.z)
	dev("killall")
	await tp(at, yaw)
	var side: bool = Args.text("view", "me") == "side"
	if side:
		camera(at + f * 1.6 + t * 2.4 + Vector3.UP * 1.9, mid + f * deep + Vector3.UP * 1.3, 72.0)
	var face: Vector3 = mid + f * deep
	face.y = at.y
	var path: Array[Vector3] = []
	for q: Vector2 in [Vector2(-half - 0.22, 0.1), Vector2(-half - 0.22, 3.18), Vector2(half + 0.22, 3.18), Vector2(half + 0.22, 0.1)]:
		path.append(face + t * q.x * -1.0 + Vector3.UP * q.y)
	_face(path[0])
	await _fresh("firewall")
	var draw: Callable = func(k: float) -> void:
		var all: float = 0.0
		for i: int in 3:
			all += path[i].distance_to(path[i + 1])
		var l: float = k * all
		for i: int in 3:
			var one: float = path[i].distance_to(path[i + 1])
			if l <= one or i == 2:
				_face(path[i].lerp(path[i + 1], minf(1.0, l / one)))
				return
			l -= one
	var cues: Array = [[0.3, func() -> void: hold("cast", true)], [0.5, func() -> void: create_tween().tween_method(draw, 0.0, 1.0, 1.9)], [2.6, func() -> void: hold("cast", false)],
		[2.7, func() -> void: create_tween().tween_method(_face, path[3], face + Vector3.UP * 1.25, 0.5)],
		[2.9, func() -> void:
			for i: int in 9:
				dev("spawn", {"n": 1, "ty": "runner" if i % 3 else "walker", "pos": mid - f * (deep + 2.0 + 0.8 * int(i / 3)) + t * (i % 3 - 1) * 0.9})]]
	await film("firewall_door", float(Args.text("secs", "11.0")), cues)
	camera(Vector3.INF)

## Turns me, not the camera.
func _face(p: Vector3) -> void:
	var o: Vector3 = ctx.player.pos + Vector3.UP * 1.6
	var d: Vector3 = (p - o).normalized()
	ctx.player.yaw = atan2(-d.x, -d.z)
	ctx.player.pitch = asin(d.y)
