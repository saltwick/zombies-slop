extends Scenario
## THE ROTFATHER in the real arena. --only=one|two|three|end plays that stage and films it from where a player stands.
## Five frames a second go to .shots/creatures_boss/<part>_NNN_<clip>.jpg. --pov keeps my own eyes and the HUD.

var _pics: Array[PackedByteArray] = []
var _names: PackedStringArray = []
var _t0: int = 0
var _view: BossView
var _far: float = 13.0
var _side: float = 0.0
var _filming: bool = false

func options() -> Dictionary:
	return {"map": "classic", "seed": 5}

func part(id: String) -> bool:
	return Args.text("only", "one") == id

func _process(_dt: float) -> void:
	if ctx == null or _view == null or _view.rot == null or not is_instance_valid(_view.rot):
		return
	var z: ZView = _view.rot.z
	if _mark.is_finite():
		ctx.camera.look_at_from_position(_mark + Vector3(1.0, 1.7, 5.0), _mark + Vector3.UP * 1.2)
	elif not Args.has("pov"):
		var way := Vector3(sin(_side), 0.0, cos(_side))
		var chest: Vector3 = z.pos + Vector3.UP * 3.0
		var eye: Vector3 = z.pos + way * minf(_far, ctx.grid.ray(chest, way, _far + 1.0) - 0.8)
		eye.y = z.pos.y + 1.7
		_eye = eye if _eye == Vector3.ZERO or _eye.distance_to(eye) > 25.0 else _eye.lerp(eye, 0.06)
		ctx.camera.look_at_from_position(_eye, z.pos + Vector3.UP * 3.0)
	if _filming and (Time.get_ticks_msec() - _t0) * 0.005 >= _pics.size():
		_grab()

var _home: Vector3
var _eye: Vector3
var _mark: Vector3 = Vector3.INF

func _grab() -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.resize(960, 540)
	_pics.append(img.save_jpg_to_buffer(0.9))
	_names.append(_view.rot.rig.clip if _view.rot else "none")

func save() -> void:
	var dir: String = ProjectSettings.globalize_path("res://.shots/creatures_boss")
	DirAccess.make_dir_recursive_absolute(dir)
	for i: int in _pics.size():
		var f: FileAccess = FileAccess.open(dir.path_join("%s_%03d_%s.jpg" % [Args.text("only", "one"), i, _names[i]]), FileAccess.WRITE)
		f.store_buffer(_pics[i])

func move(id: String, secs: float) -> void:
	await until(func() -> bool: return ctx.time > _view.rot._until + 0.3, 5.0)
	dev("bossmove", {"w": id})
	await wait(secs)

func run(_c: Ctx) -> void:
	dev("god")
	await wait(0.5)
	for n: Node in get_tree().root.find_children("*", "", true, false):
		if n is BossView:
			_view = n
	check(_view != null, "the boss module is there")
	if _view == null:
		return
	if not Args.has("pov"):
		ctx.hud.visible = false
		ctx.weapons.set_process(false)
		ctx.weapons.view.visible = false
		ctx.weapons.view.set_process(false)
		ctx.player.free_cam = true
	dev("story", {"n": {"one": 5, "two": 51, "three": 52, "end": 52, "shoot": 51}[Args.text("only", "one")]})
	check(await until(func() -> bool: return _view.rot != null, 6.0), "he is here")
	if _view.rot == null:
		return
	_home = _view.rot.z.pos
	_t0 = Time.get_ticks_msec()
	_filming = true
	var c: Array[float] = [0.0, 0.0, 0.0] # sum, worst, frames
	var count := func() -> void:
		c[0] += _view.cost
		c[1] = maxf(c[1], _view.cost)
		c[2] += 1.0
	get_tree().process_frame.connect(count)
	match Args.text("only", "one"):
		"one":
			await wait(6.6)
			await move("circles", 3.4)
			await move("throw", 4.0)
			dev("story", {"n": 51})
			await wait(6.4)
		"two":
			await wait(6.8)
			await move("charge", 3.5)
			_far = 8.0
			_mark = _view.hearts[0].z.pos if not _view.hearts.is_empty() else Vector3.INF
			await wait(1.6)
			dev("story", {"n": 53})
			await wait(1.5)
			_mark = Vector3.INF
			_far = 13.0
			await wait(2.0)
			dev("story", {"n": 52})
			await wait(6.6)
		"three":
			await wait(6.4)
			await move("rain", 5.0)
			await move("rain", 5.0)
			await move("sweep", 4.0)
		"shoot": # with --pov: what my bullets say to him, shield up and then down
			await wait(6.8)
			dev("freeze", {"on": true})
			for i: int in 2:
				for k: int in 24:
					look_at(_view.rot.z.pos + Vector3.UP * 2.6)
					await press("fire")
					await wait(0.12)
				for z: ZView in ctx.zombies.values():
					if z.pos.distance_to(ctx.player.pos) < 5.0:
						print("[scenario] ok   next to me: %s %d seed %d state %d %.1f m" % [z.type, z.id, z.seed, z.state, z.pos.distance_to(ctx.player.pos)])
				dev("story", {"n": 53})
				await wait(1.5)
		"end":
			await wait(7.0)
			_far = 14.0
			dev("story", {"n": 54})
			await wait(7.5)
	get_tree().process_frame.disconnect(count)
	check(c[0] / maxf(1.0, c[2]) < 0.3, "bosses cost %.3f ms per frame, at most %.3f (%d frames)" % [c[0] / maxf(1.0, c[2]), c[1], c[2]])
	_filming = false
	save()
