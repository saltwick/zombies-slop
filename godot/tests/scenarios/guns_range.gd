extends Scenario
## Every gun in my hands in an empty test space: hip, aiming, reload at three moments, sprint, shot, packed. Sheets in .shots/guns_range/.
## --only=pistol,ak  picks guns.  --sheet=stills|moves|inspect|gloves|knives|all (default all)

const CELL := Vector2i(480, 270)
const MOVES: Array[float] = [0.12, 0.25, 0.38, 0.52, 0.66, 0.8, 0.92]

var rig: GunsRig

func needs_game() -> bool:
	return false

func run(_ctx: Ctx) -> void:
	for c: Node in get_tree().root.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
	rig = GunsRig.new()
	add_child(rig)
	rig.setup(CELL * 2)
	_space(rig.ctx.scene)
	var ids: Array[String] = []
	ids.assign(Data.t("weapons").keys())
	if Args.has("only"):
		ids.assign(str(Args.text("only")).split(","))
	var what: String = Args.text("sheet", "all")
	if what in ["all", "stills"]:
		for i: int in range(0, ids.size(), 6):
			await _stills(ids.slice(i, i + 6), i / 6)
	if what in ["all", "moves"]:
		for i: int in range(0, ids.size(), 7):
			await _moves(ids.slice(i, i + 7), i / 7)
	if what in ["all", "inspect"]:
		for i: int in range(0, ids.size(), 10):
			await _inspect(ids.slice(i, i + 10), i / 10)
	if what in ["all", "gloves"]:
		await _gloves()
	if what in ["all", "knives"]:
		await _knives()

func _space(root: Node3D) -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("39475c")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("8fa3c4")
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_color = Color("ffe6c0")
	sun.light_energy = 1.3
	root.add_child(sun)
	var kit := PrimKit.new()
	for x: int in range(-6, 6):
		for z: int in range(-12, 2):
			kit.box(Color("7d8a78") if (x + z) % 2 == 0 else Color("6a7668"), x * 2.0 + 1.0, -0.05, z * 2.0 + 1.0, 2.0, 0.1, 2.0)
	kit.box(Color("8c7a6b"), 0, 2, -24, 24, 4, 0.3)
	for i: int in 3:
		kit.box(Color("c65b4a"), -3.0 + i * 3.0, 0.9, -8.0 - i * 5.0, 0.7, 1.8, 0.3)
	root.add_child(kit.node(PrimKit.paint(), "range"))

func _fresh(id: String, more: Dictionary = {}) -> void:
	rig.w._start_over()
	rig.w._release()
	var p: GunsRig.Body = rig.ctx.player
	p.vel = Vector3.ZERO
	p.sprint = false
	rig.give(id, more)
	rig.step(0.7)

func _put(sheet: Image, col: int, row: int) -> void:
	var img: Image = await rig.grab()
	img.convert(sheet.get_format())
	img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(col, row) * CELL)

func _sheet(cols: int, rows: int) -> Image:
	return Image.create(CELL.x * cols, CELL.y * rows, false, Image.FORMAT_RGB8)

func _save(img: Image, file: String) -> void:
	var dir: String = ProjectSettings.globalize_path("res://.shots/guns_range")
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_jpg(dir.path_join(file + ".jpg"), 0.88)
	shots += 1
	print("[range] ", dir.path_join(file + ".jpg"))

func _stills(ids: Array[String], n: int) -> void: # hip, aim, shot, sprint, packed
	var sheet: Image = _sheet(5, ids.size())
	print("[range] stills_%d rows: " % n, ids)
	for r: int in ids.size():
		_fresh(ids[r])
		await _put(sheet, 0, r)
		rig.w.right = true
		rig.step(0.12 if rig.w.slots.active().def.has("zoom") else 0.5)
		await _put(sheet, 1, r)
		rig.w._release()
		rig.step(0.5)
		rig.w.press("fire")
		rig.step(0.034, 0.017)
		rig.w._release()
		await _put(sheet, 2, r)
		rig.step(1.2)
		rig.ctx.player.vel = Vector3(0, 0, -7.4)
		rig.ctx.player.sprint = true
		rig.step(0.6)
		await _put(sheet, 3, r)
		_fresh(ids[r], {"pap": true, "tier": 4, "el": ["fire", "ice", "shock", "holy", "toon", "fire"][r % 6]})
		await _put(sheet, 4, r)
	_save(sheet, "stills_%d" % n)

func _moves(ids: Array[String], n: int) -> void: # the reload in seven moments
	var sheet: Image = _sheet(MOVES.size(), ids.size())
	print("[range] moves_%d rows: " % n, ids)
	for r: int in ids.size():
		_fresh(ids[r])
		var s: WeaponSlot = rig.w.slots.active()
		s.mag = 0
		s.reserve = maxi(s.reserve, s.capacity)
		rig.w.start_reload()
		for c: int in MOVES.size():
			if rig.w.reloading:
				var left: float = rig.w.reload_left - (1.0 - MOVES[c]) * rig.w.reload_total
				rig.step(left, minf(1.0 / 60.0, left / 8.0) if left > 0.0 else 0.01)
			await _put(sheet, c, r)
	_save(sheet, "moves_%d" % n)

func _inspect(ids: Array[String], n: int) -> void: # four moments, then the bolt or pump after a shot, then the slide on empty
	var sheet: Image = _sheet(6, ids.size())
	print("[range] inspect_%d rows: " % n, ids)
	for r: int in ids.size():
		_fresh(ids[r])
		rig.w.press("inspect")
		var t: float = 0.0
		var secs: float = rig.w.view._run_dur
		for c: int in 4:
			rig.step(secs * [0.2, 0.42, 0.62, 0.84][c] - t)
			t = secs * [0.2, 0.42, 0.62, 0.84][c]
			await _put(sheet, c, r)
		_fresh(ids[r])
		rig.w.press("fire")
		rig.w._release()
		rig.w.clicked = 0.1
		rig.step(0.42)
		await _put(sheet, 4, r)
		_fresh(ids[r])
		rig.w.slots.active().mag = 1
		rig.w.slots.active().reserve = 0
		rig.w.press("fire")
		rig.step(0.03)
		rig.w._release()
		rig.step(0.5)
		await _put(sheet, 5, r)
	_save(sheet, "inspect_%d" % n)

func _gloves() -> void: # every pair on the revolver: inspect, loading, knife
	var ids: Array = Data.t("gloves").keys()
	var sheet: Image = _sheet(6, ceili(ids.size() / 2.0))
	print("[range] gloves, two per row: ", ids)
	for n: int in ids.size():
		_fresh("bigiron")
		rig.ctx.me["gloves"] = ids[n]
		var at := Vector2i(n % 2 * 3, n / 2)
		rig.w.press("inspect")
		rig.step(0.7)
		await _put(sheet, at.x, at.y)
		rig.w.view.stop_inspect()
		rig.w.slots.active().mag = 0
		rig.w.start_reload()
		rig.step(rig.w.reload_total * 0.25)
		await _put(sheet, at.x + 1, at.y)
		rig.step(rig.w.reload_total)
		rig.w.press("slot4")
		rig.step(1.2)
		await _put(sheet, at.x + 2, at.y)
		rig.w.knife.put_away()
	rig.ctx.me["gloves"] = "plain"
	_save(sheet, "gloves")

func _knives() -> void:
	var ids: Array = Data.t("knives").keys()
	var sheet: Image = _sheet(7, ids.size())
	print("[range] knives rows: ", ids)
	_fresh("pistol")
	for r: int in ids.size():
		rig.ctx.me["knife"] = ids[r]
		rig.w.sync()
		rig.w.knife.take_out()
		rig.step(1.4)
		await _put(sheet, 0, r)
		var v: KnifeView = rig.w.knife.view
		var c: int = 1
		for at: Array in [["slash", 0.3, 0], ["slash", 0.42, 1], ["stab", 0.42, 0], ["draw", 0.4, 0], ["inspect", 0.2, 0], ["inspect", 0.45, 0]]:
			v.freeze(ids[r], at[0], at[1], at[2])
			v._hand_turn = 0.0
			v.update(0.0001, ids[r], true)
			await _put(sheet, c, r)
			c += 1
	_save(sheet, "knives")
