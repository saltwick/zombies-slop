extends Node3D
## The moments of the main quest: a flip-flop picked up, given back to the drain, souls that fill it, dials that turn, the plughole that opens,
## the trip down, the win. Client module, listens only. Things and texts themselves belong to world/view and ui.

const WATER := Color("5ff2dc")
const SOULS := 14
const TRIP := 1.15                    # s the water covers the picture

class Flight:
	extends RefCounted
	var node: Node3D
	var from: Vector3
	var to: Vector3
	var bend: Vector3
	var t: float = 0.0
	var secs: float = 0.6
	var shoe: bool = false
	var home: Callable                # where the end is now, when it moves

var ctx: Ctx
var _runes: Dictionary = {}           # id -> where it lay
var _placed: int = -1
var _step: int = -1
var _flights: Array[Flight] = []
var _balls: Array[Node3D] = []
var _shoes: Array[Node3D] = []
var _basin := MeshInstance3D.new()
var _level: float = 0.0
var _hot: float = 0.0
var _shrine: Dictionary = {}
var _portal: Dictionary = {}
var _pillar := MeshInstance3D.new()
var _open: float = 0.0
var _drip: float = 0.0
var _veil := ColorRect.new()
var _veil_mat := ShaderMaterial.new()
var _veil_t: float = 9.0
var _party: float = 0.0
var _bang: float = 0.0
var _was: Vector3

func setup(c: Ctx) -> void:
	ctx = c
	for it: Dictionary in ctx.grid.items.values():
		match it.get("kind"):
			"shrine": _shrine = it
			"portal": _portal = it if _portal.is_empty() else _portal
	_make()
	ctx.on("g", func(_e: Dictionary) -> void: _state())
	ctx.on("rune", _on_rune)
	ctx.on("soul", func(e: Dictionary) -> void:
		_fly(_take(_balls), (e["from"] as Vector3) + Vector3.UP * 1.2, _mouth(), 0.75, false))
	ctx.on("dial", _on_dial)
	ctx.on("welcome", func(_e: Dictionary) -> void: _party = 0.0)
	ctx.on("win", func(e: Dictionary) -> void: _party = float(e.get("dur", 9.0)))
	ctx.on("tp", _on_tp)

func _make() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.16
	ball.height = 0.32
	ball.radial_segments = 10
	ball.rings = 6
	for i: int in SOULS:
		var m := MeshInstance3D.new()
		m.mesh = ball
		m.material_override = BossShapes.toon(WATER, 1.6)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_balls.append(m)
	var shoe: String = "res://assets/models/props/rune.glb"
	for i: int in 6:
		if ResourceLoader.exists(shoe):
			var n: Node3D = (load(shoe) as PackedScene).instantiate()
			if ctx.world:
				ctx.world.adopt(n)
			_shoes.append(n)
	for n: Node3D in _balls + _shoes:
		n.visible = false
		add_child(n)
	var disc := PlaneMesh.new()
	disc.size = Vector2(2, 2)
	var water := ShaderMaterial.new()
	water.shader = preload("res://client/boss/basin.gdshader")
	_basin.mesh = disc
	_basin.material_override = water
	_basin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_basin.visible = false
	add_child(_basin)
	var light := ShaderMaterial.new()
	light.shader = preload("res://client/boss/pillar.gdshader")
	_pillar.mesh = BossShapes.tube()
	_pillar.material_override = light
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pillar.visible = false
	add_child(_pillar)
	var layer := CanvasLayer.new()
	layer.layer = 4                       # under the HUD
	_veil_mat.shader = preload("res://client/boss/whirl.gdshader")
	_veil.material = _veil_mat
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.visible = false
	layer.add_child(_veil)
	add_child(layer)

func _take(list: Array[Node3D]) -> Node3D:
	for n: Node3D in list:
		if not n.visible:
			return n
	return null

func _fly(n: Node3D, from: Vector3, to: Vector3, secs: float, shoe: bool, home: Callable = Callable()) -> void:
	if n == null:
		return
	var f := Flight.new()
	f.node = n
	f.from = from
	f.to = to
	f.secs = secs
	f.shoe = shoe
	f.home = home
	var side := Vector3(randf() - 0.5, 0.0, randf() - 0.5) * 2.4
	f.bend = Vector3.UP * (1.4 + from.distance_to(to) * 0.12) + side
	n.position = from
	n.visible = true
	_flights.append(f)

func _mouth() -> Vector3:
	return (_shrine["pos"] as Vector3) + Vector3.UP * 1.25 if not _shrine.is_empty() else Vector3.ZERO

# ---- what changed ----
func _state() -> void:
	for r: Dictionary in ctx.G.get("runes", []):
		_runes[str(r["id"])] = r["pos"]
	var q: Dictionary = ctx.G.get("quest", {})
	var step: int = int(q.get("step", 0))
	var placed: int = int(q.get("placed", 0))
	if _placed >= 0 and placed > _placed and step <= 2:
		_give_back(placed - _placed)
	_placed = placed
	if _step >= 0 and step != _step:
		match step:
			3: _full()
			4: _wake_up()
	_step = step

func _on_rune(e: Dictionary) -> void:
	var at: Vector3 = _runes.get(str(e.get("id", "")), Vector3.INF)
	if not at.is_finite():
		return
	var pid: int = int(e.get("by", -1))
	_fly(_take(_shoes), at, at, 0.55, true, func() -> Vector3: return _place(pid) + Vector3.UP * 0.2)
	if ctx.fx:
		ctx.fx.burst(at + Vector3.UP * 0.3, WATER, 14, 3.0, 0.1)
		for i: int in 3:
			ctx.fx.pull(at + Vector3.UP * (0.24 * i), 1.65 - 0.16 * i, WATER, 0.45 + 0.11 * i)
		ctx.fx.shine(at, WATER, 3.0, 5.0, 0.35)

func _place(pid: int) -> Vector3:
	return ctx.player.pos if pid == ctx.my_id or not ctx.players.has(pid) else ctx.players[pid].pos

## Flip-flops out of somebody's pocket into the drain: whoever stands next to it threw them.
func _give_back(n: int) -> void:
	if _shrine.is_empty():
		return
	var from: Vector3 = ctx.player.pos
	for q: PView in ctx.players.values():
		if q.pos.distance_to(_shrine["pos"]) < from.distance_to(_shrine["pos"]):
			from = q.pos
	if from.distance_to(_shrine["pos"]) > 8.0:
		from = (_shrine["pos"] as Vector3) + Vector3(1.5, 0.0, 1.5)
	# Start past my own near plane, so the first few frames never fill my view.
	if from == ctx.player.pos:
		from = from.move_toward(_shrine["pos"], 0.95)
	for i: int in mini(n, 5):
		_fly(_take(_shoes), from + Vector3.UP * (1.1 + i * 0.12), _mouth(), 0.7 + i * 0.14, true)

func _full() -> void:
	if ctx.fx == null or _shrine.is_empty():
		return
	var at: Vector3 = _mouth()
	for i: int in 5:
		ctx.fx.burst(at + Vector3.UP * i * 0.6, WATER, 12, 4.5, 0.18)
	ctx.fx.shockwave(_shrine["pos"], 6.0, WATER, 0.8)
	_shake(0.4, 20.0, at)

func _on_dial(e: Dictionary) -> void:
	for it: Dictionary in ctx.grid.items.values():
		if it.get("kind") != "dial" or int(it.get("dial", 0)) != int(e.get("i", -1)):
			continue
		var at: Vector3 = (it["pos"] as Vector3) + Vector3.UP * 0.8 + Player.facing_of(it) * 0.35
		if ctx.fx:
			ctx.fx.sparks(at, Color("ffd23e"), 8)
			ctx.fx.smoke(at, Color("c9bfae"), 4, 0.35, 0.5)
		_turn(it)

## The wheel swings to the next sign and springs back a little.
func _turn(it: Dictionary) -> void:
	var props: Variant = ctx.world.get("props") if ctx.world else null
	if props == null:
		return
	for row: Dictionary in props.rows:
		if row["it"] == it and row["parts"].has("dial"):
			var n: Node3D = row["parts"]["dial"]
			var home: Transform3D = row["base"]["dial"]
			var tw: Tween = n.create_tween()
			tw.tween_method(func(a: float) -> void: n.transform = Transform3D(home.basis * Basis(Vector3.BACK, a), home.origin), PI * 0.5, 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _wake_up() -> void:
	if _portal.is_empty():
		return
	var at: Vector3 = _portal["pos"]
	_shake(0.8, 70.0, at)
	if ctx.fx:
		ctx.fx.shockwave(at, 9.0, WATER, 1.0)
		for i: int in 6:
			ctx.fx.burst(at + Vector3.UP * (0.6 + i * 0.7), WATER, 12, 6.0, 0.22)
		ctx.fx.smoke(at + Vector3.UP, Color("d6f5ee"), 12, 1.6, 2.2)

## Between the map and a room that hangs apart from it (arena, machine room): the trip through the pipes. All else is the server putting me right.
func _on_tp(e: Dictionary) -> void:
	if int(e.get("pid", -1)) != ctx.my_id:
		return
	var to: Vector3 = e.get("pos", ctx.player.pos)
	var below: bool = _apart(to)
	if below != _apart(_was):
		_veil_t = 0.0
		_veil_mat.set_shader_parameter("up", 0.0 if below else 1.0)
		_veil.visible = true
	_was = to

func _apart(p: Vector3) -> bool:
	return bool((ctx.grid.rooms.get(ctx.grid.room_at(p), {}) as Dictionary).get("apart", false))

func _shake(amount: float, reach: float, at: Vector3) -> void:
	if ctx.player and ctx.camera:
		var d: float = ctx.camera.global_position.distance_to(at)
		if d < reach:
			ctx.player.shake(amount * (1.0 - d / reach))

# ---- every frame ----
func _process(dt: float) -> void:
	if ctx == null:
		return
	_was = ctx.player.pos if ctx.player else _was
	_move(dt)
	_water(dt)
	_plughole(dt)
	_cover(dt)
	_cheer(dt)

func _move(dt: float) -> void:
	for i: int in range(_flights.size() - 1, -1, -1):
		var f: Flight = _flights[i]
		f.t += dt / f.secs
		var to: Vector3 = f.home.call() if f.home.is_valid() else f.to
		var u: float = f.t * f.t * (3.0 - 2.0 * f.t)
		if f.t >= 1.0:
			f.node.visible = false
			_flights.remove_at(i)
			if not f.home.is_valid():
				_hot = 1.0
				if ctx.fx:
					ctx.fx.burst(to, WATER, 7, 2.6, 0.11)
			continue
		f.node.position = f.from.lerp(to, u) + f.bend * 4.0 * u * (1.0 - u)
		if f.shoe:
			f.node.rotation += Vector3(7.0, 9.0, 0.0) * dt
			var size: float = lerpf(0.25, 1.4, smoothstep(0.0, 0.4, u)) if not f.home.is_valid() else lerpf(1.0, 0.12, u)
			f.node.scale = Vector3.ONE * size
		else:
			f.node.scale = Vector3(0.8, 0.8, 0.8) * (1.0 + 0.3 * sin(f.t * 30.0))
			if ctx.fx and Engine.get_process_frames() % 3 == 0:
				ctx.fx.burst(f.node.position, WATER, 1, 0.4, 0.07)

## The water comes up through the grating: the better fed, the wider the pool on the lid.
func _water(dt: float) -> void:
	if _shrine.is_empty():
		return
	var q: Dictionary = ctx.G.get("quest", {})
	var step: int = int(q.get("step", 0))
	var want: float = 0.0
	if step == 1:
		want = 0.3 * float(q.get("placed", 0)) / maxf(1.0, float(q.get("need", 5)))
	elif step == 2:
		want = 0.3 + 0.7 * float(q.get("souls", 0)) / maxf(1.0, float(q.get("soulsNeed", 25)))
	elif step > 2:
		want = 1.0
	_level = lerpf(_level, want, minf(1.0, dt * 2.5))
	_hot = maxf(0.0, _hot - dt * 1.8)
	_basin.visible = _level > 0.02
	if not _basin.visible:
		return
	_basin.position = (_shrine["pos"] as Vector3) + Vector3.UP * BASIN_TOP
	var wide: float = BASIN_R * (0.25 + 0.75 * _level)
	_basin.scale = Vector3(wide, 1.0, wide)
	_basin.set_instance_shader_parameter("hot", _hot)
	_drip -= dt
	if _drip <= 0.0 and step == 2 and ctx.fx and ctx.camera.global_position.distance_to(_basin.position) < 25.0:
		_drip = 0.35
		ctx.fx.burst(_basin.position, WATER, 2, 1.4, 0.07)

const BASIN_TOP := 1.3
const BASIN_R := 0.86

## Step 4: light over the plughole that is seen from everywhere, water that spits.
func _plughole(dt: float) -> void:
	if _portal.is_empty():
		return
	var on: bool = _step == 4
	_open = move_toward(_open, 1.0 if on else 0.0, dt * 0.8)
	_pillar.visible = _open > 0.01
	if not _pillar.visible:
		return
	var at: Vector3 = _portal["pos"]
	_pillar.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled_local(Vector3(1.7, 1.7, 26.0 * _open)), at)
	_pillar.set_instance_shader_parameter("power", _open)
	if ctx.fx and Engine.get_process_frames() % 11 == 0 and ctx.camera.global_position.distance_to(at) < 30.0:
		var f: Vector3 = Player.facing_of(_portal)
		ctx.fx.burst(at + Vector3.UP * 1.6 + f * 0.4, WATER, 3, 3.5, 0.12)

func _cover(dt: float) -> void:
	if not _veil.visible:
		return
	_veil_t += dt
	var k: float = _veil_t / TRIP * 2.0
	if k >= 2.0:
		_veil.visible = false
		return
	k = maxf(k, 0.85)                    # the jump has already happened: start closed, only open
	_veil_mat.set_shader_parameter("k", k)
	_veil_mat.set_shader_parameter("screen", _veil.size)

## It is over: paper and stars over everybody, for a while.
func _cheer(dt: float) -> void:
	if _party <= 0.0:
		return
	_party -= dt
	_bang -= dt
	if _bang > 0.0 or ctx.fx == null:
		return
	_bang = 0.45
	var look: Vector3 = -ctx.camera.global_basis.z
	var spots: Array[Vector3] = [ctx.player.pos + Vector3(look.x, 0.0, look.z).normalized() * 3.6] # mine goes off where I look
	for q: PView in ctx.players.values():
		spots.append(q.pos)
	for p: Vector3 in spots.slice(0, 5):
		var at: Vector3 = p + Vector3(randf_range(-3, 3), randf_range(2.0, 3.6), randf_range(-2, 2))
		ctx.fx.confetti(at, 60)
		ctx.fx.burst(at, [WATER, Color("ff4f9a"), Color("ffd23e"), Color("8be04a")].pick_random(), 10, 5.0, 0.12)
