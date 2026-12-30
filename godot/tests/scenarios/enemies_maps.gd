extends "res://tests/scenarios/creatures_crowd.gd"
## Who walks about on this map: six classes side by side, a mixed crowd, 3 / 10 / 20 m, a walk through the LODs, death. --map= --look=dark --only=cast|far|crowd|lod|dead
## Also checks that only the bodies of this map were loaded.
## Pictures: .shots/enemies_maps/<map>[_dark]_<part>.png

const STAGE: Dictionary = {     # good views, metres: camera, direction. Other maps, or --lane: the longest empty strip is searched
	"classic": [Vector3(17.0, 0.0, 57.0), Vector3.BACK],
	"big": [Vector3(35.0, 0.0, 47.0), Vector3.RIGHT],
	"resort": [Vector3(59.0, 0.0, 19.0), Vector3.RIGHT],
}
const ROW: Array = [["walker", -2.7], ["runner", -1.8], ["hound", -0.85], ["brute", 0.55], ["spitter", 1.95], ["dummy", 2.8]]     # a brute needs room
var from: Vector3
var ahead: Vector3
var side: Vector3
var tag: String

func run(_c: Ctx) -> void:
	ctx.on("snapshot", func(_s: Dictionary) -> void:
		for id: int in _own:
			ctx.zombies[id] = _own[id])
	dev("god")
	dev("power")
	dev("calm", {"on": true})
	dev("killall")
	dev("freeze", {"on": true})
	await wait(2.0)
	ctx.hud.visible = false
	ctx.weapons.set_process(false)
	ctx.weapons.view.visible = false
	ctx.weapons.view.set_process(false)
	ctx.player.free_cam = true
	for o: Node in ctx.crowd.get_children():
		if o is CanvasLayer or o is Control:
			o._toggle(false)
	var map: String = Args.text("map", "classic")
	tag = map + ("_dark" if Args.text("look") == "dark" else "") + "_"
	var place: Array = STAGE[map] if STAGE.has(map) and not Args.has("lane") else _lane()
	if Args.has("from"):
		var n: PackedStringArray = Args.text("from").split(",")
		place = [Vector3(float(n[0]), 0.0, float(n[1])), Vector3(float(n[2]), 0.0, float(n[3])).normalized()]
	from = place[0]
	ahead = place[1]
	side = Vector3.UP.cross(-ahead)
	for kind: String in TYPES:
		check(ResourceLoader.exists(ctx.crowd.Model.body(kind, Data.map(map)["cast"])), "a body for " + kind)
		for people: String in ["town", "pier"]:
			if people != Data.map(map)["cast"]:
				check(not ResourceLoader.has_cached("res://client/crowd/baked/%s_%s.res" % [kind, people]), "%s of the %s stays on the disk" % [kind, people])
	if part("cast"): # the camera zooms in, so show the near models
		ctx.crowd.debug_lod = 0
		for k: int in 2:
			_row(7.0, 1.3, k * 7 + 1)
			_look(1.25)
			ctx.camera.fov = 38.0
			await wait(0.5)
			await shot(tag + "cast_%d" % k)
	ctx.crowd.debug_lod = -1
	ctx.camera.fov = 70.0
	if part("far"):
		for far: float in [3.0, 10.0, 20.0]:
			_row(far, 0.95 if far < 5.0 else 1.05, 3)
			_look(1.3)
			await wait(0.5)
			await shot(tag + "far_%d" % int(far))
	if part("crowd"):
		clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		for i: int in 34:
			var z: ZView = _put(TYPES[0] if i % 2 == 0 else TYPES[(i / 2) % 6], lerpf(4.0, 15.0, i / 33.0), rng.randf_range(-1.0, 1.0) * lerpf(2.4, 6.5, i / 33.0), 900 + i)
			z.seed = rng.randi_range(0, 999)
		_look(1.3)
		await wait(0.6)
		await shot(tag + "crowd")
	if part("lod"):
		_row(26.0, 1.05, 2)
		_look(1.3)
		for far: float in [25.0, 22.5, 12.0, 10.5, 9.0, 4.5]:
			for z: ZView in mine():
				_at(z, far, ROW[z.id - 900][1] * 1.05)
			await wait(0.35)
			await shot(tag + "lod_%d" % int(far))
	if part("dead"):
		_row(6.0, 1.75, 4)
		_look(0.8)
		await wait(0.4)
		for z: ZView in mine():
			ctx.zombies.erase(z.id)
			_own.erase(z.id)
			var e: Dictionary = {"id": z.id, "ty": z.type, "pos": z.pos, "how": ""}
			ctx.emit("zkilled", {"z": z, "e": e})
			ctx.emit("zdie", e)
		for k: int in 3:
			await wait([0.35, 0.5, 1.2][k])
			await shot(tag + "dead_%d" % k)

## The longest dry, flat and empty strip of the map, 5.5 m wide from 5 m on: [where the camera stands, which way it looks].
func _lane() -> Array:
	var best: Array = [ctx.player.pos, Vector3.RIGHT]
	var most: float = 0.0
	for x: int in range(1, ctx.grid.width * 2, 2):
		for zz: int in range(1, ctx.grid.depth * 2, 2):
			var p := Vector3(x, 0.0, zz)
			var room: String = ctx.grid.room_at(p)
			if room == "" or room == "void":
				continue
			p.y = ctx.grid.floor_at(p + Vector3.UP)
			for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				var free: float = 0.0
				while free < 26.0 and _clear(p, way, free):
					free += 1.0
				if free > most:
					most = free
					best = [p, way]
	print("[scenario] lane of %d m at %s, %s" % [most, best[0], best[1]])
	return best

func _clear(p: Vector3, way: Vector3, far: float) -> bool:
	for aside: float in ([-2.7, -1.3, 0.0, 1.3, 2.7] if far >= 5.0 else [-0.8, 0.0, 0.8]):
		var q: Vector3 = p + way * far + Vector3.UP.cross(way) * aside
		if absf(ctx.grid.floor_at(q + Vector3.UP) - p.y) > 0.05 or ctx.grid.blocked(q, 0.3) or ctx.grid.water_at(q) > p.y + 0.05:
			return false
	return true

func _put(ty: String, far: float, aside: float, id: int) -> ZView:
	var z: ZView = add(ty, Vector3.ZERO, id)
	_at(z, far, aside)
	face(z, atan2(ahead.x, ahead.z) + (0.0 if ty != "hound" else 0.7) + PI)
	return z

func _at(z: ZView, far: float, aside: float) -> void:
	var p: Vector3 = from + ahead * far + side * aside
	p.y = ctx.grid.floor_at(p + Vector3.UP)
	z.pos = p
	z.p0 = p
	z.p1 = p

func _row(far: float, gap: float, dice: int) -> void:
	clear()
	for i: int in ROW.size():
		_put(ROW[i][0], far, ROW[i][1] * gap, 900 + i).seed = dice + i * 5

func _look(y: float) -> void:
	var eye: Vector3 = from + Vector3.UP * (ctx.grid.floor_at(from + Vector3.UP) + 1.65)
	ctx.camera.look_at_from_position(eye, from + ahead * 8.0 + Vector3.UP * (ctx.grid.floor_at(from + Vector3.UP) + y))
