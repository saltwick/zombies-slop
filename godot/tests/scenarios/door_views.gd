extends Scenario
## tools/maps/door_views.sh. Shoot rays into the actual opaque chunks, including those the room switch hid.
## The nearest face with everything on must still be drawn. A passage must also have a floor and sides
## even if the same hole would be there with culling off.

const STEP := 0.25
var world: WorldView
var surface: TriangleMesh
var chunks: Array[MeshInstance3D] = []
var faces := PackedVector3Array()
var ends: PackedInt32Array = []
var steps := 0
var rays := 0
var failed: Dictionary[String, bool] = {}
var seed_id: int

func needs_game() -> bool:
	return false

func run(_c: Ctx) -> void:
	var map := Args.text("map", "classic")
	var visited: Dictionary[String, bool] = {}
	for s: String in Args.text("seeds", "1,2,3").split(",", false):
		App.quick_play({"map": map, "seed": int(s), "dev": true})
		if not await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 60.0):
			check(false, "loading %s seed %s" % [map, s])
			return
		ctx = App.ctx
		ctx.player.auto = true
		world = ctx.world
		dev("god")
		dev("freeze", {"on": true})
		dev("doors")
		await wait(0.8)
		seed_id = ctx.layout.seed if ctx.layout else int(ctx.G.get("seed", 0))
		check(seed_id == int(s), "%s seed %d" % [map, seed_id])
		_index()
		steps = 0
		rays = 0
		failed.clear()
		for door: Dictionary in ctx.grid.doors.values():
			visited[door.id] = true
			if not ctx.grid.open.get(door.id, false):
				check(false, "%s did not open" % door.id)
			await _cross(door)
		print("[doors] %s seed %s: %d doors, %d steps, %d rays, %d bad doors" % [map, s, ctx.grid.doors.size(), steps, rays, failed.size()])
		camera(Vector3.INF)
		chunks.clear()
		faces.clear()
		surface = null
		App.leave()
		await frames(2)
	if not Args.has("seeds"):
		for door: Dictionary in Data.map(map).get("doors", []):
			if not visited.has(door.id):
				check(false, "%s never opened in the default layouts" % door.id)
	print("[doors] %s: %d distinct doors" % [map, visited.size()])

func _index() -> void:
	world._show_rooms(-1)
	ends.clear()
	for chunk: MeshInstance3D in world._chunks:
		# Teleport destinations are a different world sharing this grid, even behind the sky.
		var room: int = chunk.get_meta("room", -1)
		if room >= 0 and ctx.grid.rooms[ctx.grid.room_ids[room]].get("apart", false):
			continue
		if chunk.visible and chunk.name.begins_with("chunk_"):
			faces.append_array(chunk.mesh.get_faces())
			ends.append(faces.size() / 3)
			chunks.append(chunk)
	surface = TriangleMesh.new()
	check(surface.create_from_faces(faces), "indexed %d triangles" % (faces.size() / 3))
	world._show_rooms(world.shell.room_ix(world._room))

func _cross(door: Dictionary) -> void:
	var along: Vector3 = door.dir
	var across := Vector3(along.z, 0, -along.x)
	var depth := absf(along.dot(door.size)) * 0.5
	var width := absf(across.dot(door.size)) * 0.5
	var n := ceili((depth + 1.0) / STEP)
	for sign: int in [1, -1]:
		for lane: int in [0, -1, 1]:
			for i: int in range(-n, n + 1):
				var eye: Vector3 = door.pos + along * (i * sign * STEP) + across * lane * (width - 0.48)
				eye.y = ctx.grid.floor_at(eye) + 1.65
				camera(eye, eye + along * sign, 77.55)
				world._process(STEP / 5.0)
				steps += 1
				for angle: float in [-90.0, -57.0, -23.0, 0.0, 23.0, 57.0, 90.0]:
					var dir := (along * sign).rotated(Vector3.UP, deg_to_rad(angle))
					var limit := INF
					if absf(angle) == 90.0 and absf(i * STEP) < depth:
						limit = width - dir.dot(eye - door.pos) + 0.04
					await _probe(door, eye, dir, limit)
					await _probe(door, eye, (dir + Vector3.DOWN * 0.48).normalized())
					await _probe(door, eye, (dir + Vector3.UP * 0.24).normalized())
				await _probe(door, eye, Vector3.DOWN, 1.8 if absf(i * STEP) < depth else INF)

func _probe(door: Dictionary, eye: Vector3, dir: Vector3, limit: float = INF) -> void:
	rays += 1
	# A ray exactly along the join between two quads can slip through both. Aim half a pixel off.
	dir = (dir + Vector3(0.00041, 0.00027, 0.00033)).normalized()
	var hit := surface.intersect_ray(eye, dir)
	# TriangleMesh sees both sides. The world shader draws clockwise faces only.
	while not hit.is_empty():
		var k := int(hit.face_index) * 3
		if (faces[k + 1] - faces[k]).cross(faces[k + 2] - faces[k]).dot(dir) > 0.0:
			break
		hit = surface.intersect_ray(hit.position + dir * 0.002, dir)
	var why := ""
	if limit < INF and (hit.is_empty() or eye.distance_to(hit.position) > limit):
		why = "missing passage face"
	elif not hit.is_empty() and eye.distance_to(hit.position) <= _cam.far:
		var chunk := chunks[ends.bsearch(hit.face_index, false)]
		if not chunk.visible:
			why = "hidden " + str(chunk.name)
	if why == "" or failed.has(door.id):
		return
	failed[door.id] = true
	var label := "%s_%d_%s" % [ctx.G.map, seed_id, door.id]
	check(false, "%s %s from %s toward %s, hit %s" % [label, why, eye, dir, hit])
	camera(eye, eye + dir, 77.55)
	world.set_process(false)
	await shot(label)
	world._show_rooms(-1)
	await shot(label + "_all")
	world._show_rooms(world.shell.room_ix(world._room))
	world.set_process(true)
