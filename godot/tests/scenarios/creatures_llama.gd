extends "res://tests/scenarios/creatures_boss.gd"
## SUGAR CRASH and The Idiot from where a player stands. --only=llama|idiot. Frames go to .shots/creatures_boss/llama_NNN_<clip>.jpg.

var _who: ZView
var _llama: LlamaView

func _process(_dt: float) -> void:
	if ctx == null or _who == null or not is_instance_valid(ctx.camera):
		return
	var chest: Vector3 = _who.pos + Vector3.UP * (2.0 if _who.type == "llama" else 1.3)
	var way := Vector3(sin(_who.yaw + _side), 0.0, cos(_who.yaw + _side))
	var eye: Vector3 = _who.pos + way * minf(_far, ctx.grid.ray(chest, way, _far + 1.0) - 0.5)
	eye.y = _who.pos.y + 1.7
	_eye = eye if _eye == Vector3.ZERO else _eye.lerp(eye, 0.05)
	if _eye.distance_to(chest) < 1.5:
		_eye = eye
	ctx.camera.look_at_from_position(_eye, chest)
	if _filming and (Time.get_ticks_msec() - _t0) * 0.005 >= _pics.size():
		var img: Image = get_viewport().get_texture().get_image()
		img.resize(960, 540)
		_pics.append(img.save_jpg_to_buffer(0.9))
		_names.append(_llama.rig.clip if is_instance_valid(_llama) and _llama else "act%d" % _who.act)

func run(_c: Ctx) -> void:
	dev("god")
	await wait(0.6)
	ctx.hud.visible = false
	ctx.weapons.set_process(false)
	ctx.weapons.view.visible = false
	ctx.weapons.view.set_process(false)
	ctx.player.free_cam = true
	var ty: String = Args.text("only", "llama")
	ctx.on("zspawn", func(e: Dictionary) -> void:
		if e["z"].type == ("llama" if ty == "llama" else "dummy") and _who == null:
			_who = e["z"])
	dev("dummy") if ty == "idiot" else dev("llama")
	check(await until(func() -> bool: return _who != null, 8.0), "it is here")
	if _who == null:
		return
	for n: Node in get_tree().root.find_children("*", "", true, false):
		if n is BossView and not n.llamas.is_empty():
			_llama = n.llamas[0]
	_t0 = Time.get_ticks_msec()
	_filming = true
	_far = 8.0 if ty == "llama" else 3.4
	_side = 0.5
	if ty == "llama":
		await wait(7.0)
		ctx.on("snapshot", func(_e: Dictionary) -> void: _who.hp = 20) # furious without shooting at it for a minute
		await wait(5.0)
		dev("killall")
		await wait(3.0)
	else:
		await wait(14.0)
	_filming = false
	save()
