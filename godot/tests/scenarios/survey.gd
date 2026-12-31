extends Scenario
## tools/maps/survey.sh. Freeze one real layout, including the unclipped decorative meshes.
## The planner gets the same mesh transforms, room masks, aspect and FOV as the photographs.

const FOV := 80.0
const EXPOSURE := 1.35
var world: WorldView
var folder: String
var shut: Dictionary = {}

func needs_game() -> bool:
	return false

func run(_c: Ctx) -> void:
	App.ui.hide()
	folder = Args.text("survey-dir")
	var map := Args.text("map")
	var sim := Sim.new().setup({"map": map, "seed": Args.num("seed")})
	sim.start()
	ctx = Ctx.new()
	ctx.G = WorldState.build(sim)
	ctx.grid = sim.grid
	ctx.layout = sim.layout
	sim.dispose()
	ctx.G.power = true
	for window: String in ctx.grid.windows:
		ctx.G.boards[window] = 0
	ctx.scene = Node3D.new()
	add_child(ctx.scene)
	ctx.camera = Camera3D.new()
	ctx.scene.add_child(ctx.camera)
	ctx.camera.fov = FOV
	ctx.camera.far = 260.0
	ctx.camera.current = true
	world = WorldView.new()
	ctx.scene.add_child(world)
	world.setup(ctx)
	world.set_process(false)
	world.env.fog_enabled = false
	world.env.tonemap_exposure *= EXPOSURE
	print("[survey] ", map, " ", ctx.G.layout, " dark, exposure x", EXPOSURE, ", no fog")
	# The same attractions as env_tour, at rest. No player logic, HUD or surge events.
	# The collar around a slide opening belongs to the tube, not the wall.
	var slides := preload("res://client/slide_view.gd").new()
	ctx.scene.add_child(slides)
	slides.setup(ctx)
	slides.process_mode = Node.PROCESS_MODE_DISABLED
	ctx.player = Player.new()
	ctx.player.mover = Mover.new()
	ctx.player.mover.extra = MapMotion.of(ctx.grid)
	ctx.player.process_mode = Node.PROCESS_MODE_DISABLED
	ctx.scene.add_child(ctx.player)
	var rides := preload("res://client/fun/attractions.gd").new()
	ctx.scene.add_child(rides)
	rides.setup(ctx)
	rides.river._process(0.0)
	rides.process_mode = Node.PROCESS_MODE_DISABLED
	for row: Dictionary in world.openings._doors.values():
		for leaf: Array in row.leaves:
			shut[leaf[0]] = leaf[0].transform
	for id: String in ctx.grid.doors:
		ctx.grid.set_open(id)
		ctx.G.doors[id] = true
	world.openings.sync()
	world.openings.tick(3.0)
	world._show_rooms(-1)
	world.props.tick(0.0, 1.0)
	var plan := folder.path_join("index.json")
	if not Args.has("single"):
		_export(map)
		var output: Array = []
		var status := OS.execute(OS.get_environment("SURVEY_PYTHON"), ["tools/maps/survey.py", "plan", folder], output, true)
		print("".join(output))
		if status != 0:
			check(false, "survey planner failed")
			return
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(plan))
	for closed: bool in [false, true]:
		if closed:
			for leaf: MeshInstance3D in shut:
				leaf.transform = shut[leaf]
			for row: Dictionary in world.openings._doors.values():
				row.open = false
		for picture: Dictionary in index.pictures:
			if picture.closed == closed:
				await _capture(picture)
	check(shots == index.pictures.size() and shots > 0, "%d survey pictures" % shots)
	ctx.dispose()

func _capture(picture: Dictionary) -> void:
	var eye := WorldState.vec(picture.position)
	ctx.camera.position = eye
	ctx.camera.rotation_degrees = Vector3(picture.pitch, picture.yaw, 0)
	var room := world._room_here()
	if picture.has("room") and picture.room != room:
		check(false, "%s expected %s, camera saw %s" % [picture.id, picture.room, room])
	world._enter(room, true)
	if Args.has("uncull") and Args.has("single"):
		world._show_rooms(-1)
	world.sky.tick(1.0, eye)
	world.lights.tick(1.0, eye)
	world.lights.tick(1.0, eye)
	world.props.tick(0.0, 1.0)
	await frames(2)
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image.save_jpg(folder.path_join(picture.file), 0.97) == OK:
		shots += 1

func _export(map: String) -> void:
	var g := ctx.grid
	var places: Array = []
	var apart: Array = []
	for room: String in g.room_ids:
		if g.rooms[room].get("apart", false):
			apart.append(g.room_ids.find(room))
	for s: int in g.node_count():
		var foot := g.node_center(s)
		if g.span_room[s] < 0 or g.span_flags[s] & MapGrid.SPAN_PROP or g.span_block[s] >= 0 or g.blocked(foot, 0.4):
			continue
		var eye := foot + Vector3.UP * 1.65
		var high := foot + Vector3.UP * 4.6
		var tall := g.span_ceil[s] - foot.y >= 6.0 and g.room_at(high - Vector3.UP * 0.8) == g.node_room(s)
		places.append([g.span_room[s], eye.x, eye.y, eye.z, tall, g.span_rise[s]])
	for prop: Dictionary in world.props.rows + world.props.boxes.values():
		for child: MeshInstance3D in prop.node.find_children("*", "MeshInstance3D", true, false):
			child.set_meta("room", prop.room)
	var meshes := ctx.scene.find_children("*", "MeshInstance3D", true, false)
	var masks := PackedInt64Array()
	masks.resize(meshes.size())
	for r: int in g.room_ids.size():
		world._show_rooms(r)
		for i: int in meshes.size():
			if meshes[i].is_visible_in_tree():
				masks[i] |= 1 << r
	var file := FileAccess.open(folder.path_join("faces.bin"), FileAccess.WRITE)
	var groups: Array = []
	for i: int in meshes.size():
		var m: MeshInstance3D = meshes[i]
		if masks[i] == 0 or m == world.sky.dome or m.mesh == null or m.name.begins_with("glow_"):
			continue
		var glass := m.get_active_material(0) as BaseMaterial3D
		if glass and glass.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var mat := m.material_override as ShaderMaterial
		if mat and mat.shader and mat.shader.resource_path.get_file() in ["steam_glass.gdshader", "stream.gdshader"]:
			continue
		var faces := m.mesh.get_faces()
		if faces.is_empty():
			continue
		var room: int = m.get_meta("room", -1)
		if room < 0:
			room = g.room_ids.find(g.room_at(m.global_transform * m.mesh.get_aabb().get_center()))
		groups.append([faces.size() / 3, masks[i], room, "open" if shut.has(m) else "fixed"])
		file.store_buffer((m.global_transform * faces).to_byte_array())
		if shut.has(m):
			groups.append([faces.size() / 3, masks[i], room, "closed"])
			file.store_buffer((m.get_parent_node_3d().global_transform * shut[m] * faces).to_byte_array())
	file.close()
	var data := {"map": map, "layout": ctx.G.layout, "rooms": g.room_ids, "names": [], "places": places,
		"apart": apart, "fov": FOV, "exposure": EXPOSURE, "groups": groups}
	for room: String in g.room_ids:
		data.names.append(g.rooms[room].get("name", room))
	FileAccess.open(folder.path_join("world.json"), FileAccess.WRITE).store_string(JSON.stringify(data))
