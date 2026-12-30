extends RefCounted
## Exclusive owner of a detached world until join(). No live Nodes, network or
## application state go to the worker. Keep loaded Resources alive for this match.
const CrowdModel := preload("res://client/crowd/model.gd")
var thread := Thread.new()
var state: Dictionary
var started_build := false
var density := 1.0
var foliage := true
var cancelled := false
var _cancel_lock := Mutex.new()
var inbox: Array[Dictionary] = []
var context := Ctx.new()
var assets: Array[Resource] = []
var started := Time.get_ticks_msec()
var frames := 0
var warm: Node3D
var props: Array[Node3D] = []
var remaining := -1
var before: PackedInt64Array

func configure(g: Dictionary, id: int) -> void:
	density = float(Settings.value("decor_density"))
	foliage = bool(Settings.value("foliage"))
	state = g.duplicate(true)
	context.my_id = id
	context.G = state
	context.me = context.row(id)

func start() -> void:
	started_build = true
	if thread.start(_build) != OK:
		_build()

func cancel() -> void:
	_cancel_lock.lock()
	cancelled = true
	_cancel_lock.unlock()

func _cancelled() -> bool:
	_cancel_lock.lock()
	var stop := cancelled
	_cancel_lock.unlock()
	return stop

func _build() -> void:
	Trail.thread("load")
	Trail.mark("compile the map")
	var map: Dictionary = Data.map(str(state.get("map", "classic")))
	var roll: Dictionary = state.get("layout", {})
	if roll.is_empty():
		context.grid = MapGrid.compile(map)
	else:
		context.grid = MapGrid.new()
		context.layout = Layout.roll(map, int(roll.get("seed", 0)), roll.get("picks", {}))
		context.layout.apply(context.grid)
	for id: String in state.get("doors", {}):
		if state.doors[id]:
			context.grid.set_open(id, true)
	if _cancelled():
		return
	Trail.mark("build the world's look")
	var world := WorldView.new()
	world.prepare(context, density, foliage)
	if _cancelled() or DisplayServer.get_name() == "headless":
		return
	Trail.mark("load sounds and models")
	for row: Dictionary in Data.t("sounds").values():
		for path: String in row.get("files", []):
			_keep(path)
	for path: String in ResourceLoader.list_directory("res://assets/models/props/"):
		if path.begins_with("pickup_") and path.ends_with(".glb"):
			_keep("res://assets/models/props/" + path)
	for icon: String in ResourceLoader.list_directory("res://assets/icons/"):
		if icon.ends_with(".svg"):
			_keep("res://assets/icons/" + icon)
	for actor: String in ["llama", "boss1", "boss2", "boss3", "player"]:
		for suffix: String in ["", "_lod1", "_lod2"]:
			_keep("res://assets/models/chars/" + actor + suffix + ".glb")
	for folder: String in ["res://assets/models/arms/", "res://assets/models/toys/"]:
		for path: String in ResourceLoader.list_directory(folder):
			if path.ends_with(".glb") or path.ends_with(".res"):
				_keep(folder + path)
	for kind: String in E.ZTYPES:
		_keep(CrowdModel.body(kind, map.get("cast", "resort")))
	Trail.mark("bake guns")
	# Box rolls change models several times a second. Bake the single-mesh
	# versions while no other game is using the prototype cache.
	for id: String in Data.t("weapons"):
		if _cancelled():
			return
		if GunModels.has_model(id):
			GunModels.make(id).free()

func _keep(path: String) -> void:
	if not _cancelled() and ResourceLoader.exists(path):
		var res := load(path)
		if res:
			assets.append(res)

func join() -> void:
	var t0: int = Time.get_ticks_msec()
	while thread.is_alive(): # only when somebody ended the tree without App.request_quit
		RenderingServer.force_draw(false)
		OS.delay_msec(2)
		if Time.get_ticks_msec() - t0 > 4000: # it waits for a frame that never comes: better gone than frozen
			Trail.write("HANG", "load did not finish during shutdown. " + Trail.lasts())
			OS.kill(OS.get_process_id())
	if thread.is_started():
		thread.wait_to_finish()

func discard() -> void:
	Trail.mark("discard a loaded world")
	join()
	if context.world and not context.world.get_parent():
		context.world.free()
	# During warm-up the modules still need their connection to detach. App disposes it after remove_child.
	if not is_instance_valid(context.game) or not context.game.is_inside_tree():
		context.dispose()

static func counters() -> PackedInt64Array:
	var out := PackedInt64Array()
	for key in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		out.append(int(Performance.get_monitor(key)))
	return out

func begin_warmup() -> void:
	remaining = 0
	if DisplayServer.get_name() == "headless":
		return
	before = counters()
	warm = Node3D.new()
	context.camera.add_child(warm)
	warm.position.z = -3.0
	warm.scale = Vector3.ONE * 0.08
	# The camera sees real shader/vertex formats, at tiny coverage behind the
	# opaque loading page. Leave all pool counters and simulation state alone.
	for source: Node in context.game.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = source.multimesh
		if not mm or not mm.mesh or mm.instance_count == 0:
			continue
		var copy := MultiMeshInstance3D.new()
		var model := MultiMesh.new()
		model.transform_format = mm.transform_format
		model.use_colors = mm.use_colors
		model.use_custom_data = mm.use_custom_data
		model.mesh = mm.mesh
		model.instance_count = 1
		model.set_instance_transform(0, Transform3D.IDENTITY)
		model.custom_aabb = AABB(Vector3.ONE * -5, Vector3.ONE * 10)
		copy.multimesh = model
		copy.material_override = source.material_override
		copy.cast_shadow = source.cast_shadow
		warm.add_child(copy)
	for id: String in ["pistol", "ak"]:
		warm.add_child(GunModels.make(id, {}, true))
	warm.add_child(ProjectileModels.make("grenade"))
	for id: String in ["llama", "player", "boss1"]:
		warm.add_child(CharRig.make([id], context.world, 1.8 if id == "player" else 4.6))
	var spawn: Array = context.grid.spawns.get("players", [])
	if not spawn.is_empty():
		context.camera.position = spawn[0] + Vector3.UP * 1.6
	if context.abilities:
		_warm_spells()
		for id: String in ["anvil", "mallet", "flag", "key_w", "hoop", "shell", "racket", "piano"]:
			var prop: Node3D = context.abilities.props.take(id)
			prop.global_position = warm.global_position
			prop.scale = warm.scale
			props.append(prop)
	remaining = 6

## The single meshes of the spells (streams, pillars, domes, wards, orbs) lie hidden in their pools: one of each kind, or the first cast stutters.
func _warm_spells() -> void:
	var seen: Dictionary[String, bool] = {}
	for source: Node in context.abilities.find_children("*", "MeshInstance3D", true, false) + context.camera.find_children("*", "MeshInstance3D", true, false):
		if not source.mesh or source.is_ancestor_of(warm) or warm.is_ancestor_of(source) or source.mesh.get_surface_count() == 0:
			continue
		var look: Material = source.get_active_material(0)
		var kind: String = "%d %s %d" % [source.mesh.surface_get_format(0) if source.mesh is ArrayMesh else 0, look.shader.get_rid() if look is ShaderMaterial and look.shader else (look.get_rid() if look else RID()), source.cast_shadow]
		if seen.has(kind):
			continue
		seen[kind] = true
		var copy := MeshInstance3D.new()
		copy.mesh = source.mesh
		copy.material_override = source.material_override
		copy.cast_shadow = source.cast_shadow
		copy.custom_aabb = AABB(Vector3.ONE * -5, Vector3.ONE * 10)
		for i: int in source.get_surface_override_material_count():
			copy.set_surface_override_material(i, source.get_surface_override_material(i))
		warm.add_child(copy)
	for id: String in Data.t("spells"): # what the hand holds is made on the first cast
		var thing: String = str(Data.row("spell_feel", "hands").get(id, {}).get("gadget", ""))
		if thing != "" and not Data.row("spells", id).get("off", false):
			warm.add_child(context.abilities.props.gadget(thing))

func finish() -> void:
	if warm:
		for prop: Node3D in props:
			context.abilities.props.give(prop)
		warm.free()
		context.camera.position = Vector3.ZERO
		var compiled := counters()
		for i in compiled.size():
			compiled[i] -= before[i]
		print("[load] %d ms, %d frames polled, warm pipelines (canvas mesh surface draw specialization) " % [Time.get_ticks_msec()-started, frames], compiled)

static func release() -> void:
	ProjectileModels.forget()
	KnifeModels.forget()
	GunModels.forget()
	HandModel.forget()
	GunLook.forget()
	CharRig.forget()
	WorldKit._files.clear()
	WorldKit._props.clear()

static func prepare_tags() -> void:
	AbilityRules.prepare_tags()
