class_name WorldView
extends Node3D
## The world you see. Client module: setup(ctx) builds everything from ctx.grid, afterwards it only follows ctx.G and events.
## Order: shell (floors, walls) -> trims (kit) -> openings (doors, windows) -> lamps -> dressing -> chunks -> baked light.
## Others may use: bind_light(material) for shaders with world_light.gdshaderinc, adopt(model), lamp_level(), env.

const THEMES := "res://world/view/themes.json"
var ctx: Ctx
var mats: WorldMats
var shell: WorldShell
var trims: WorldTrims
var lights: WorldLights
var sky: SkyView
var openings: WorldOpenings
var props: PropsView
var pickups: PickupsView
var env: Environment
var stats: Dictionary = {}                # build times and triangle counts, for the bench
var _themes: Dictionary
var _room: String = ""
var _look: float = 0.0
var _film: ColorRect
var _eye_was: Vector3
var _waters: Array[MeshInstance3D] = []
var _statics := Node3D.new()
var sight := RoomSight.new()
var _chunks: Array[MeshInstance3D] = []
var _spinners: Array[MeshInstance3D] = []  # carousel, big wheel: turn while there is power

func prepare(c: Ctx, density: float, foliage: bool) -> void:
	ctx = c
	ctx.world = self
	name = "WorldView"
	add_to_group(WorldLook.GROUP)
	var t0: int = Time.get_ticks_msec()
	_themes = Data.read_json(THEMES)
	mats = WorldMats.new()
	sky = SkyView.new()
	add_child(sky)
	sky.setup(mats)
	env = sky.env
	_statics.name = "statics"
	add_child(_statics)
	_build(density, foliage)
	stats["ms"] = Time.get_ticks_msec() - t0

func setup(c: Ctx) -> void:
	if ctx == null:
		prepare(c, float(Settings.value("decor_density")), bool(Settings.value("foliage")))
	else:
		Settings.apply(get_viewport(), env)
	ctx.on("g", _state)
	ctx.on("poweron", func(_e: Dictionary) -> void: lights.set_power(true))
	Settings.changed.connect(_setting)
	var layer := CanvasLayer.new()
	layer.layer = 1 # between the world and HUD
	add_child(layer)
	_film = ColorRect.new()
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/film.gdshader")
	_film.material = mat
	layer.add_child(Ui.full(_film))
	_grade()
	_setting("quality")
	_state({})
	openings.sync()
	props._state()
	pickups._state()
	_enter(_room_here(), true)
	print("[world] built in %d ms (plan %d, light %d): %d chunks, %dk triangles, %d lamps" % [stats["ms"], stats["plan_ms"], stats["bake_ms"], stats["chunks"], int(stats["tris"]) / 1000, lights.lamps.size()])

func _build(density: float, foliage: bool) -> void:
	var t00: int = Time.get_ticks_msec()
	var g: MapGrid = ctx.grid
	var bin := MeshBin.new()
	bin.level_height = 1000.0 if g.node_count() == _open_cells(g) else 8.0
	shell = WorldShell.new()
	shell.storeys = bin.level_height < 1000.0
	shell.build(g, bin, _themes)
	trims = WorldTrims.new()
	trims.build(shell)
	var frames := FunBlocks.new()
	if SteamView.panes(_statics, mats, frames, g.map.get("edges", []), "gallery"):
		_statics.add_child(frames.commit(mats))
	openings = WorldOpenings.new()
	openings.name = "openings"
	add_child(openings)
	openings.build(shell, mats, ctx)
	var dress := WorldDressing.new()
	dress.density = clampf(density, 0.0, 1.0)
	dress.foliage = foliage
	dress.build(trims, _statics, mats)
	_spinners = dress.spinners
	lights = WorldLights.new()
	lights.name = "lights"
	add_child(lights)
	lights.plan(shell, trims, dress.glows)
	stats["plan_ms"] = Time.get_ticks_msec() - t00
	stats["tris"] = bin.tris
	Trail.mark("world: mesh chunks")
	_chunks = bin.flush(_statics, mats)
	stats["chunks"] = _chunks.size()
	Trail.mark("world: room visibility")
	sight.build(g)
	for n: Node in _statics.get_children():
		if n.has_meta("water"):
			_waters.append(n)
	var t: int = Time.get_ticks_msec()
	Trail.mark("world: light volume")
	mats.set_light(LightVolume.new().bake(shell, lights.lamps))
	stats["bake_ms"] = Time.get_ticks_msec() - t
	Trail.mark("world: props and pickups")
	props = PropsView.new()
	props.name = "props"
	add_child(props)
	props.setup(ctx, mats)
	pickups = PickupsView.new()
	pickups.name = "pickups"
	add_child(pickups)
	pickups.setup(ctx, props)
	lights.start(mats, bool(ctx.G.get("power", false)))
	lights.set_dim(float(g.flags.get("light_mul", 1.0)))
	var fog: float = float(g.flags.get("fog", 0.0))
	sky.fog_mul = 1.0 if fog <= 0.0 else fog / 0.016

static func _open_cells(g: MapGrid) -> int:
	var n: int = 0
	for c: int in g.cell_count:
		n += 1 if c > 0 else 0
	return n

# ---- for other modules

## A ShaderMaterial that includes world_light.gdshaderinc: gets the light volumes and the power level, now and later.
func bind_light(m: ShaderMaterial) -> void:
	mats.bind(m)

## Gives a loaded model the look of the world (vertex colours or textures, baked light, toy ramp).
func adopt(model: Node) -> void:
	mats.adopt(model)

func lamp_level() -> float:
	return lights.level

## Pools: live = 0..1 electrified, frozen = 0..1. id of the water row in the map, "" = all.
func set_water(id: String, live: float, frozen: float = 0.0) -> void:
	for w: MeshInstance3D in _waters:
		if id == "" or str((w.get_meta("water") as Dictionary).get("id", "")) == id:
			w.set_instance_shader_parameter("live", live)
			w.set_instance_shader_parameter("frozen", frozen)

# ---- state

func _state(_e: Dictionary) -> void:
	if ctx.G.has("power"):
		lights.set_power(bool(ctx.G["power"]), ctx.time < 0.5)

func _setting(key: String) -> void:
	if key in ["quality", "shadows", "shadow_lights"]:
		lights.apply_settings()
		mats.world.set_shader_parameter("detail", 0.0 if Settings.value("quality") == "low" else 1.0)
	if key in ["quality", "ssao", "glow"]:
		sky.apply_look()
	if key in ["quality", "shadows", "shadow_distance"]:
		sky.moon.shadow_enabled = Settings.value("shadows") != "off"
		sky.moon.directional_shadow_max_distance = maxf(float(Settings.value("shadow_distance")), 8.0)

## The dev panel picked the other look: nothing is rebuilt, shaders, sky and lamps just read it again.
func _grade() -> void:
	mats.set_light(WorldLook.light_params())
	var v := WorldLook.values()
	_film.visible = v.vignette > 0.0 or v.grain > 0.0
	for key: String in ["grain", "vignette"]:
		(_film.material as ShaderMaterial).set_shader_parameter(key, v[key])

func look_changed() -> void:
	_grade()
	sky.apply_look()
	lights.apply_look()
	lights.tick(0.0, _eye()) # the game can be paused while editing
	_enter(_room, true)

func _eye() -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else ctx.camera
	return cam.global_position if cam else Vector3.ZERO

func _room_here() -> String:
	return ctx.grid.room_at(_eye() - Vector3(0, 0.8, 0))

func _enter(room: String, instant: bool = false) -> void:
	if room == "":
		return
	_room = room
	_show_rooms(shell.room_ix(room))
	var fog: Array = shell.theme_of(room).get("fog", ["#252a48", 0.014])
	var color := Color(str(fog[0]))
	var density: float = float(fog[1])
	var own: Dictionary = ctx.grid.map.get("fog", {})
	if float(ctx.grid.flags.get("fog", 0.0)) > 0.0 and own.has("color"):
		color = color.lerp(Color(str(own["color"])), 0.65)
	sky.set_fog(color, density, instant)
	mats.set_light({"figure_rim": _rim_of(shell.theme_of(room), bool(ctx.grid.rooms[room].get("sky", false)))})
	sky.set_moon(bool(ctx.grid.rooms[room].get("sky", false)) and str(ctx.grid.rooms[room].get("theme", "")) != "void", instant)

## The colour that outlines bodies in this room: warm before cold walls and the night, cold before warm ones. themes.json or rooms.json may name one ("rim").
static func _rim_of(th: Dictionary, night: bool) -> Vector3:
	var wall := Color(str(th["wall"][1]))
	var c := Color(str(th.get("rim", "#ffc890" if night or wall.b > wall.r else "#b4d2ff"))).srgb_to_linear()
	return Vector3(c.r, c.g, c.b) * 0.85

## Switches off what cannot be seen from this room.
func _show_rooms(from: int) -> void:
	for c: MeshInstance3D in _chunks + _spinners:
		c.visible = sight.sees(from, c.get_meta("room", -1))
	props.show_rooms(sight, from)
	openings.show_rooms(sight, from)
	lights.show_rooms(sight, from, shell)

func _process(dt: float) -> void:
	if ctx == null:
		return
	var eye: Vector3 = _eye()
	_look -= dt
	if _look <= 0.0 or eye.distance_squared_to(_eye_was) > 2.0: # a Blip: what is behind the next corner has to be there at once
		_look = 0.3
		var room: String = _room_here()
		if room != _room:
			_enter(room)
	_eye_was = eye
	lights.tick(dt, eye)
	sky.tick(dt, eye)
	openings.tick(dt)
	props.tick(dt, lights.level)
	pickups.tick(dt)
	for m: MeshInstance3D in _spinners:
		if not m.visible:
			continue
		if m.has_meta("carousel"):
			m.rotation.y = ctx.carousel_angle()
		else:
			m.rotate_object_local(m.get_meta("axis"), m.get_meta("spin") * dt * lights.level)
