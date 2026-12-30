extends Scenario
## Every spell in the real game, from my own eyes. --only=fireball,ward,... (default all) --part=spells|blip|ground|react|inside|pools|film, --map=...
## Frames of one cast land in .shots/spells_show/<spell>_<hundredths>.png.

const ORDER := ["fireball", "firewall", "frost_shot", "ice_wall", "chain_lightning", "rush", "smite", "halo", "toon_trouble", "pocket_hole", "ward", "bubble"]
## seconds after the press that are worth a picture
const TIMES := {"fireball": [0.06, 0.18, 0.3, 0.45], "firewall": [0.25, 0.7, 1.5, 2.6], "frost_shot": [0.08, 0.2, 0.32, 0.9], "ice_wall": [0.2, 0.5, 0.65, 0.8, 1.4],
	"chain_lightning": [0.05, 0.12, 0.2, 0.35], "rush": [0.1, 0.3, 0.8, 1.4], "smite": [0.06, 0.4, 0.62, 0.75], "halo": [0.12, 0.35, 1.2, 3.0], "toon_trouble": [0.1, 0.4, 0.7, 0.95, 1.3],
	"pocket_hole": [0.12, 0.5, 1.5], "ward": [0.15, 0.5, 1.2, 2.2, 2.6], "bubble": [0.12, 0.4, 1.5]}

var at: Vector3
var yaw: float = 0.0

func options() -> Dictionary:
	return {"map": "classic", "seed": 5, "round": 6}

func run(_c: Ctx) -> void:
	dev("god")
	await wait(1.0)
	_find_room()
	at = _fwd(5.0, 2.6) # out of the doorway
	await tp(at, yaw)
	dev("freeze", {"on": true})
	var part: String = Args.text("part", "spells")
	await call("_" + part)
	print("[scenario] spells cost %.3f ms per frame" % ctx.abilities.cost)

func _names() -> PackedStringArray:
	var only: String = Args.text("only", "")
	return PackedStringArray(ORDER) if only == "" else only.split(",")

func _learn(id: String) -> void:
	dev("spell", {"id": id, "slot": 0})
	check(await until(func() -> bool: return ctx.abilities.carries(id), 3.0), "carries " + id)
	ctx.abilities.select("x", id)
	await wait(0.1)

func _spells() -> void:
	for id: String in _names():
		await _crowd(9)
		await _learn(id)
		await _fresh(id)
		_aim(7.0, 0.0, {"fireball": 0.9, "frost_shot": 0.9, "chain_lightning": 1.1}.get(id, 0.05))
		dev("freeze", {"on": id not in ["ward", "chain_lightning"]})
		await _snap(id, TIMES[id], func() -> void: _cast(id))
		hold("move_forward", false)
		await wait(0.8)

func _fresh(id: String) -> void:
	await wait(0.4)
	await until(func() -> bool: return ctx.abilities.refuses(id) == "", 8.0)

func _cast(id: String) -> void:
	hold("cast", true)
	var secs: float = {"firewall": 1.6, "fireball": 0.06, "ice_wall": 0.55, "smite": 0.12, "halo": 0.12, "pocket_hole": 0.12, "bubble": 0.3, "ward": 2.4}.get(id, 0.06)
	if id == "rush":
		hold("move_forward", true)
		get_tree().create_timer(1.5).timeout.connect(func() -> void: hold("move_forward", false))
	if id == "firewall":
		var tw: Tween = create_tween()
		tw.tween_method(func(k: float) -> void: ctx.player.yaw = yaw + k, 0.4, -0.45, 1.3)
	get_tree().create_timer(secs).timeout.connect(func() -> void: hold("cast", false))

# ---- Blip ----
func _blip() -> void:
	await _crowd(3)
	for up: String in Args.text("ups", "").split(",", false):
		dev("learn", {"school": "blip", "up": up})
	for a: Array in [["near", 6.0, 0.0], ["zombies", 8.0, 0.0], ["far", 40.0, 6.0], ["wall", 30.0, 1.5]]:
		_aim(a[1], 0.0, a[2])
		hold("blip", true)
		await wait(0.35)
		await shot("blip_aim_" + a[0])
		hold("blip", false)
		await wait(0.02)
		if a[0] == "near":
			await _snap("blip_go", [0.0, 0.03, 0.08, 0.2, 0.4], func() -> void: pass)
			ctx.player.yaw += PI
			await _snap("blip_back", [0.02, 0.15], func() -> void: pass)
		await wait(1.4)
		await tp(at, yaw)
		await _fresh("blip")

# ---- patches ----
func _ground() -> void:
	dev("killall")
	for kind: String in Args.text("only", "ice,water,live_water,fire,holy,hole,steam,gas,holy_fire,bubble,tesla_dome,flame_dome").split(","):
		await tp(at, yaw)
		dev("surf", {"kind": kind, "r": 2.2})
		await wait(0.35)
		ctx.player.yaw = yaw - 0.75
		await wait(0.12)
		dev("surf", {"kind": kind, "r": 1.5})
		await wait(0.1)
		_aim(5.0, 0.6, 0.0)
		dev("killall")
		await wait(0.9)
		await shot("ground_" + kind)
		camera(_fwd(4.5) + Vector3(0.3, 5.0, 0.0), _fwd(4.6))
		await wait(0.1)
		await shot("ground_" + kind + "_top")
		camera(_fwd(-2.0) + Vector3(0.0, 0.7, 0.0), _fwd(5.0) + Vector3(0.0, 0.3, 0.0))
		await wait(0.1)
		await shot("ground_" + kind + "_low")
		camera(Vector3.INF)
		at = at.lerp(_fwd(-0.0), 1.0)
		await _clean()

func _clean() -> void: # nobody can take patches away: wait until they are gone
	await until(func() -> bool: return ctx.abilities.ground.patches.is_empty(), 14.0)

## Two elements one after the other.
func _react() -> void:
	for pair: String in Args.text("only", "ice+fireball,water+chain_lightning,live_water+frost_shot,fire+frost_shot,holy+fireball,hole+fireball,gas+fireball,bubble+chain_lightning,bubble+fireball,water+frost_shot").split(","):
		var a: String = pair.get_slice("+", 0)
		var b: String = pair.get_slice("+", 1)
		await _crowd(2 if b == "chain_lightning" else 0) # that one wants somebody to jump to
		dev("surf", {"kind": a, "r": 2.4})
		await wait(0.8)
		await _learn(b)
		await _fresh(b)
		_aim(6.0 if b == "chain_lightning" else 4.0, 0.0, 1.1 if b == "chain_lightning" else 0.0)
		if b == "chain_lightning": # a dome may have pushed them aside
			await _face_nearest()
		var got: Array = []
		var on: Callable = func(e: Dictionary) -> void: got.append(e.get("kind"))
		ctx.on("react", on)
		await _snap("react_%s_%s" % [a, b], [0.12, 0.3, 0.5, 0.9, 1.6], func() -> void: _cast(b))
		check(not got.is_empty(), "%s: %s" % [pair, got])
		await wait(1.0)
		await _clean()

## Standing in the middle of things: zombies have to stay readable.
func _inside() -> void:
	for kind: String in Args.text("only", "bubble,tesla_dome,flame_dome,steam,gas,fire,holy").split(","):
		await _crowd(6)
		var home: Vector3 = at
		await tp(_fwd(-4.0), yaw) # dev patches come four metres ahead
		dev("surf", {"kind": kind, "r": 3.0})
		await wait(0.3)
		await tp(home, yaw)
		_aim(6.0, 0.0, 1.1)
		await wait(0.9)
		await shot("inside_" + kind)
		_aim(6.0, 0.0, 4.0)
		await wait(0.1)
		await shot("inside_" + kind + "_up")
		await _clean()

## The map's own water: --part=pools --map=resort.
func _pools() -> void:
	dev("calm", {"on": true})
	dev("killall")
	check(not ctx.grid.waters.is_empty(), "the map has water")
	for w: Dictionary in ctx.grid.waters.slice(0, 2):
		var a := Vector3(float(w["x0"]), 0.0, float(w["z0"])) * MapGrid.CELL
		var b := Vector3(float(w["x1"]) + 1.0, 0.0, float(w["z1"]) + 1.0) * MapGrid.CELL
		var mid: Vector3 = (a + b) * 0.5
		mid.y = float(w["level"])
		for how: Array in [["frost_shot", "ice"], ["chain_lightning", "live_water"]]:
			await _learn(how[0])
			await tp(Vector3(a.x + 1.0, mid.y + 0.6, mid.z), -PI * 0.5) # in the water, a metre from the edge
			dev("killall")
			await wait(0.4)
			await _fresh(how[0])
			look_at(ctx.player.pos + Vector3(4.0, 0.0, 0.0))
			if how[0] == "chain_lightning": # it wants somebody, and they stand in the water
				dev("freeze", {"on": false})
				dev("spawn", {"n": 1, "ty": "walker", "pos": ctx.player.pos + Vector3(4.0, 0.0, 0.0)})
				await wait(1.2)
				dev("freeze", {"on": true})
				await _face_nearest()
			_cast(how[0])
			var n: String = "pool_%s_%d" % [how[1], roundi(a.x)]
			check(await until(func() -> bool: return ctx.abilities.ground.patches.values().any(func(q: GroundView.Patch) -> bool: return q.pool and GroundView.KINDS[q.kind] == how[1]), 2.0), n)
			await _snap(n, [0.1, 0.8], func() -> void: pass)
			camera(ctx.player.pos + Vector3(-1.0, 5.5, 0.0), ctx.player.pos + Vector3(2.5, 0.0, 0.0))
			await wait(0.2)
			await shot(n + "_top")
			camera(Vector3.INF)
			await _clean()

# ---- film ----
func _film() -> void:
	for id: String in _names():
		if id == "blip":
			await _crowd(0)
			await _fresh(id)
			_aim(8.0, 0.0, 0.0)
			await _roll(id, 2.4, [[0.15, func() -> void: hold("blip", true)], [0.9, func() -> void: hold("blip", false)], [1.0, func() -> void: ctx.player.yaw += PI]])
			continue
		await _crowd(9)
		await _learn(id)
		await _fresh(id)
		dev("freeze", {"on": false})
		_aim(7.0, 0.0, 0.6)
		await _roll(id, {"firewall": 3.4, "ice_wall": 3.0, "ward": 3.4}.get(id, 2.2), [[0.15, func() -> void: _cast(id)]])
		hold("move_forward", false)
		await wait(0.6)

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
	var dir: String = ProjectSettings.globalize_path("res://.shots/%s_film/%s" % [scenario, id])
	DirAccess.make_dir_recursive_absolute(dir)
	for i: int in got.size():
		got[i].resize(800, 450)
		got[i].save_jpg(dir.path_join("%03d.jpg" % i), 0.9)

# ---- tools ----
func _face_nearest() -> void:
	var near: Vector3 = Vector3.INF
	for z: Object in ctx.zombies.values():
		near = z.pos if z.pos.distance_to(ctx.player.pos) < near.distance_to(ctx.player.pos) else near
	if near.is_finite():
		look_at(near + Vector3.UP * 1.1)
	await wait(0.1)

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
		dev("spawn", {"n": 1, "ty": ty, "pos": _fwd(6.0 + 1.6 * int(i / 3), (i % 3 - 1) * 1.8 + 0.4 * (i % 2))})
	await wait(1.3 if n > 0 else 0.1)
	dev("freeze", {"on": true})
	await wait(0.2)

func _aim(m: float = 7.0, side: float = 0.0, up: float = 1.0) -> void:
	look_at(_fwd(m, side) + Vector3(0, up, 0))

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
		got[i].save_png(dir.path_join("%s_%03d.png" % [n, roundi(float(times[i]) * 100.0)]))
