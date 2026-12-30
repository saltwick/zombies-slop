extends Scenario
## The crowd in the real game: every type and every clip as a player sees it. --only=types|clips|walk|attack runs a part.
## The sim is frozen and the views are posed by hand where a state would be hard to catch.

const TYPES: Array[String] = ["walker", "runner", "brute", "hound", "spitter", "dummy"]
var _own: Dictionary[int, ZView] = {}   # put back after every snapshot, the server knows nothing of them

func options() -> Dictionary:
	return {"map": Args.text("map", "classic"), "seed": 5}

func part(id: String) -> bool:
	return not Args.has("only") or Args.text("only") == id

func run(_c: Ctx) -> void:
	ctx.on("snapshot", func(_s: Dictionary) -> void:
		for id: int in _own:
			ctx.zombies[id] = _own[id])
	dev("god")
	dev("power")
	dev("freeze", {"on": true})
	await wait(0.6)
	var here: Vector3 = ctx.player.pos + Vector3(0.0, 0.0, 1.0)
	here.y = ctx.grid.floor_at(here)
	if ctx.hud:
		ctx.hud.visible = false
	if ctx.weapons:
		ctx.weapons.set_process(false)
		ctx.weapons.view.visible = false
		ctx.weapons.view.set_process(false)
	ctx.player.free_cam = true
	if part("types"):
		for ty: String in TYPES:
			await line_up(ty, here)
			await shot("type_" + ty)
	if part("clips"):
		for ty: String in ["walker", "hound", "brute"]:
			await line_up(ty, here)
			await states(ty)
	if part("move"):
		await move(here)
	if Args.has("probe"): # floor heights around x,z: a zombie was seen in the air there
		for dz: int in range(-4, 5):
			var row: String = ""
			for dx: int in range(-4, 5):
				var q: PackedStringArray = Args.text("probe").split(",")
				row += " %5.2f" % ctx.grid.floor_at(Vector3(float(q[0]) + dx * 0.5, float(q[2]), float(q[1]) + dz * 0.5))
			print("[scenario] ok   floor" + row)
	if part("mark"):
		await mark(here)
	if part("attack"):
		await attack(here)

## Eight of a kind across the view, my own copies that the server does not know.
func line_up(ty: String, at: Vector3, n: int = 8) -> void:
	clear()
	var wide: float = 1.7 if ty == "brute" else 1.1
	for i: int in n:
		var z: ZView = add(ty, at + Vector3((i - (n - 1) * 0.5) * wide, 0.0, 0.0), 900 + i)
		z.seed = i * 5
		face(z, PI if ty != "hound" else PI + 0.7)
	ctx.camera.look_at_from_position(at + Vector3(0.0, 1.65, -(6.5 if ty == "brute" else 4.6)), at + Vector3(0.0, 0.95, 0.0))
	await wait(0.35)

func add(ty: String, at: Vector3, id: int) -> ZView:
	var z := ZView.new()
	z.id = id
	z.type = ty
	z.type_ix = E.ZTYPES.find(ty)
	var d: Dictionary = Data.row("zombies", ty)
	z.radius = float(d["radius"])
	z.height = float(d["height"])
	z.pos = at
	z.p0 = at
	z.p1 = at
	z.state = E.ZS.CHASE
	ctx.zombies[id] = z
	_own[id] = z
	return z

## The snapshot reader blends y0 and y1 into yaw every frame.
func face(z: ZView, yaw: float) -> void:
	z.yaw = yaw
	z.y0 = yaw
	z.y1 = yaw

func clear() -> void:
	for id: int in _own:
		ctx.zombies.erase(id)
	_own.clear()

func mine() -> Array[ZView]:
	return _own.values()

func states(ty: String) -> void:
	var rows: Array = [["stun", E.ZS.STUN, 0], ["frozen", E.ZS.FROZEN, 4], ["burning", E.ZS.CHASE, 1], ["wet_shock", E.ZS.STUN, 24], ["marked", E.ZS.CHASE, 32], ["flat", E.ZS.CHASE, 64],
		["tiny", E.ZS.TINY, 128], ["blinded", E.ZS.CHASE, 512], ["tripped", E.ZS.STUN, 1024], ["climb", E.ZS.CLIMB, 0], ["window", E.ZS.WINDOW, 0]]
	for i: int in 8:
		mine()[i].state = rows[i][1]
		mine()[i].status = rows[i][2]
	await wait(0.5)
	await shot(ty + "_states_a")
	for i: int in 8:
		mine()[i].state = rows[mini(i, 2) + 8][1]
		mine()[i].status = rows[mini(i, 2) + 8][2]
	await wait(0.5)
	await shot(ty + "_states_b")

## The exclamation mark from close by: readable, never in the way.
func mark(at: Vector3) -> void:
	for far: float in [1.2, 2.0, 3.0, 5.0, 9.0]:
		clear()
		var z: ZView = add("walker", at, 900)
		z.seed = 5
		face(z, PI)
		ctx.camera.look_at_from_position(at + Vector3(0.0, 1.65, -far), at + Vector3(0.0, 1.5, 0.0))
		await wait(0.4)
		z.state = E.ZS.ATTACK
		await wait(0.3)
		await shot("mark_%d" % roundi(far * 10.0))

var _path: Callable                     # (z, seconds) -> Vector3, for the staged walks
var _began: float

func _process(_dt: float) -> void:
	if not _path.is_valid() or ctx == null:
		return
	for z: ZView in mine():
		var p: Vector3 = _path.call(z, ctx.time - _began)
		z.pos = p
		z.p0 = p
		z.p1 = p

## One of a kind past a camera that stands still, at the speed of the data: feet have to stick to the boards.
## Then through a window, up a ledge, up a ladder and down again, the way sim/ai_moves.gd moves them.
func move(at: Vector3) -> void:
	for ty: String in ["walker", "runner", "hound", "brute"]:
		var v: float = float(Data.row("zombies", ty)["speed"])
		await _stage(ty, "go_" + ty, at, 8, 0.1, func(z: ZView, t: float) -> Vector3:
			z.state = E.ZS.CHASE
			return at + Vector3(-v * 0.6 + v * t, 0.0, 0.0))
	await _stage("walker", "vault", at, 8, 0.1, func(z: ZView, t: float) -> Vector3:
		var u: float = clampf((t - 0.3) / 0.75, 0.0, 1.0)
		z.state = E.ZS.WINDOW if t < 0.3 else E.ZS.CLIMB if u < 1.0 else E.ZS.CHASE
		return at + Vector3(lerpf(-0.9, 0.9, u), sin(u * PI) * 1.1, 0.0))
	await _stage("walker", "ladder", at, 8, 0.14, func(z: ZView, t: float) -> Vector3:
		z.state = E.ZS.CLIMB
		return at + Vector3(0.0, minf(2.2, 1.9 * t), 0.0))
	await _stage("walker", "drop", at, 6, 0.08, func(z: ZView, t: float) -> Vector3:
		z.state = E.ZS.CLIMB if t < 0.45 else E.ZS.CHASE
		return at + Vector3(minf(t, 0.45) * 2.0 - 0.5, maxf(0.0, 2.2 - 11.0 * t * t), 0.0))
	_path = Callable()

func _stage(ty: String, id: String, at: Vector3, n: int, gap: float, path: Callable) -> void:
	clear()
	_began = ctx.time
	_path = path
	var z: ZView = add(ty, path.call(ZView.new(), 0.0), 900)
	z.seed = 5
	z.speed = float(Data.row("zombies", ty)["speed"])
	face(z, PI * 0.5)
	ctx.camera.look_at_from_position(at + Vector3(0.0, 1.0, -3.9), at + Vector3(0.0, 0.9, 0.0))
	var pics: Array[Image] = []
	while pics.size() < n:
		await RenderingServer.frame_post_draw
		if ctx.time - _began >= 0.2 + pics.size() * gap:
			pics.append(get_viewport().get_texture().get_image())
	for i: int in n:
		pics[i].save_png(ProjectSettings.globalize_path("res://.shots/creatures_crowd/move_%s_%d.png" % [id, i]))

## A swing seen from 6 m, one row behind another. Contact comes at data/ai.json windup.
func attack(at: Vector3) -> void:
	for ty: String in TYPES:
		clear()
		for i: int in 5:
			var z: ZView = add(ty, at + Vector3((i - 2) * (2.0 if ty == "brute" else 1.3), 0.0, 0.0), 900 + i)
			z.seed = i * 7 + 2 * (i % 2)
			face(z, PI)
			var f: ZView = add("walker", at + Vector3((i - 2) * 1.3 + 0.35, 0.0, -1.0), 920 + i)
			face(f, PI)
			if i > 2:
				ctx.zombies.erase(f.id)
				_own.erase(f.id)
		ctx.camera.look_at_from_position(at + Vector3(0.0, 1.65, -6.0), at + Vector3(0.0, 1.1, 0.0), Vector3.UP)
		await wait(0.4)
		for z: ZView in mine():
			if z.id < 920:
				z.state = E.ZS.ATTACK
		for k: int in 4:
			await wait(0.13)
			await shot("attack_%s_%d" % [ty, k])
