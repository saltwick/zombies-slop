class_name MeshBin
extends RefCounted
## Collects static geometry and turns it into one mesh per room and 16 m chunk, so rooms you cannot see are skipped whole. Kit modules go in with stamp(), flat faces with quad().
## Vertex layout: see assets/shaders/world.gdshader.

const CHUNK := 16.0
const STRAIGHT: PackedInt32Array = [0, 2, 1, 0, 3, 2]
const FLIPPED: PackedInt32Array = [1, 3, 2, 1, 0, 3]
var room: int = -1                       # index in grid.room_ids: whatever comes in now belongs to this room
var jobs: Dictionary = {}                # chunk Vector4i (w = room) -> [[CpuMesh, Transform3D]]
var flats: Dictionary = {}               # chunk -> SurfaceTool with the plain faces
var _cpu: Dictionary = {}
var glows: Dictionary = {}               # room -> SurfaceTool with halos and cones
var tris: int = 0
var level_height: float = 1000.0         # maps with storeys cut the chunks in height too

var glow: SurfaceTool:
	get:
		if not glows.has(room):
			glows[room] = SurfaceTool.new()
			glows[room].begin(Mesh.PRIMITIVE_TRIANGLES)
		return glows[room]

func key_of(p: Vector3) -> Vector4i:
	return Vector4i(floori(p.x / CHUNK), floori(p.y / level_height), floori(p.z / CHUNK), room)

func flat_at(p: Vector3) -> SurfaceTool:
	var key: Vector4i = key_of(p)
	var st: SurfaceTool = flats.get(key)
	if st == null:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		flats[key] = st
	return st

## Mesh data in plain memory: SurfaceTool.append_from asks the graphics card for the arrays of a normal mesh every single time.
class CpuMesh extends Mesh:
	var arrays: Array
	var count: int
	var label: String
	var uses: int = 0
	func _get_surface_count() -> int:
		return 1
	func _surface_get_arrays(_i: int) -> Array:
		return arrays
	func _surface_get_primitive_type(_i: int) -> int:
		return Mesh.PRIMITIVE_TRIANGLES

## Only notes the job. The work is done in flush(), all chunks at once on the worker threads.
func stamp(mesh: ArrayMesh, at: Transform3D) -> void:
	if mesh == null:
		return
	var src: CpuMesh = _cpu.get(mesh)
	if src == null:
		src = CpuMesh.new()
		src.arrays = mesh.surface_get_arrays(0)
		src.count = (src.arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		src.label = mesh.resource_name
		_cpu[mesh] = src
	(jobs.get_or_add(key_of(at.origin), []) as Array).append([src, at])
	src.uses += 1
	tris += src.count

## The same for arrays made at run time (letters). `key` is any value that names them.
func stamp_arrays(key: Variant, make: Callable, at: Transform3D) -> void:
	var src: CpuMesh = _cpu.get(key)
	if src == null:
		src = CpuMesh.new()
		src.arrays = make.call()
		src.count = (src.arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		src.label = "letter"
		_cpu[key] = src
	(jobs.get_or_add(key_of(at.origin), []) as Array).append([src, at])
	src.uses += 1
	tris += src.count

func put(kit: String, part: String, pos: Vector3, yaw: float = 0.0, scale: Vector3 = Vector3.ONE) -> void:
	stamp(WorldKit.mesh(kit, part), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scale), pos))

## Four corners counter clockwise as seen from the front. shade: painted shadow per corner. uv in metres.
func quad(p: Array[Vector3], n: Vector3, color: Color, layer: int, shade: Array[float], uv: Array[Vector2], glow_code: float = 0.0) -> void:
	var st: SurfaceTool = flat_at((p[0] + p[2]) * 0.5)
	var flip: bool = absf(shade[0] - shade[2]) > absf(shade[1] - shade[3])
	var order: PackedInt32Array = FLIPPED if flip else STRAIGHT
	st.set_normal(n)
	st.set_uv2(Vector2(layer, glow_code))
	for i: int in order:
		st.set_color(Color(color.r, color.g, color.b, shade[i]))
		st.set_uv(uv[i])
		st.add_vertex(p[i])
	tris += 2

## Rectangle oriented by two full side vectors. Used for the backs of skyline houses
## and the short vertical faces under stair treads.
func panel(mid: Vector3, along: Vector3, up: Vector3, color: Color, layer: int) -> void:
	var a := along * 0.5
	var b := up * 0.5
	var w := along.length()
	var h := up.length()
	quad([mid - a - b, mid + a - b, mid + a + b, mid - a + b], along.cross(up).normalized(), color, layer,
		[0.6, 0.6, 0.85, 0.85], [Vector2(0, h), Vector2(w, h), Vector2(w, 0), Vector2.ZERO])

## A soft light card that always faces you.
func halo(pos: Vector3, size: float, color: Color, strength: float, code: float, facing := Vector3.UP) -> void:
	var glow: SurfaceTool = self.glow
	glow.set_normal(facing)
	glow.set_uv2(Vector2(size, code))
	glow.set_color(Color(color.r, color.g, color.b, strength))
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		glow.set_uv(c)
		glow.add_vertex(pos)

## A light cone under a lamp, open at both ends.
func cone(top: Vector3, length: float, r0: float, r1: float, color: Color, strength: float, code: float) -> void:
	var glow: SurfaceTool = self.glow
	glow.set_uv2(Vector2(0, code))
	glow.set_color(Color(color.r, color.g, color.b, strength))
	var slope: float = (r1 - r0) / length
	for i: int in 12:
		var ring: Array[Vector3] = []
		var nor: Array[Vector3] = []
		for k: int in 2:
			var a: float = (i + k) * TAU / 12.0
			var d := Vector3(sin(a), 0, cos(a))
			ring.append(top + d * r0)
			ring.append(top + d * r1 - Vector3(0, length, 0))
			nor.append((d + Vector3(0, slope, 0)).normalized())
		for v: int in [0, 1, 3, 0, 3, 2]:
			glow.set_normal(nor[v / 2])
			glow.set_uv(Vector2(0, v % 2))
			glow.add_vertex(ring[v])

func _chunk(i: int, keys: Array, out: Array) -> void:
	var key: Vector4i = keys[i]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if flats.has(key):
		(flats[key] as SurfaceTool).index()
		var face := CpuMesh.new()
		face.arrays = (flats[key] as SurfaceTool).commit_to_arrays()
		st.append_from(face, 0, Transform3D.IDENTITY)
	for j: Array in jobs.get(key, []):
		st.append_from(j[0], 0, j[1])
	out[i] = st.commit_to_arrays()

func flush(parent: Node3D, mats: WorldMats) -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
	var keys: Array = jobs.keys()
	for key: Vector4i in flats:
		if not jobs.has(key):
			keys.append(key)
	var out: Array = []
	out.resize(keys.size())
	var task: int = WorkerThreadPool.add_group_task(_chunk.bind(keys, out), keys.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i: int in keys.size():
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out[i])
		mesh.surface_set_material(0, mats.world)
		var mi := MeshInstance3D.new()
		mi.name = "chunk_%d_%d_%d_%d" % [keys[i].x, keys[i].y, keys[i].z, keys[i].w]
		mi.set_meta("room", keys[i].w)
		mi.mesh = mesh
		parent.add_child(mi)
		made.append(mi)
	for r: int in glows:
		(glows[r] as SurfaceTool).set_material(mats.glow)
		var g := MeshInstance3D.new()
		g.name = "glow_%d" % r
		g.mesh = (glows[r] as SurfaceTool).commit()
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.custom_aabb = g.mesh.get_aabb().grow(3.0)
		g.set_meta("room", r)
		parent.add_child(g)
		made.append(g)
	if Args.has("bench"):
		var most: Array = _cpu.values()
		most.sort_custom(func(a: CpuMesh, b: CpuMesh) -> bool: return a.count * a.uses > b.count * b.uses)
		for m: CpuMesh in most.slice(0, 22):
			print("[bench]   part %s: %d x %d = %dk" % [m.label, m.uses, m.count, m.uses * m.count / 1000])
	jobs.clear()
	flats.clear()
	return made
