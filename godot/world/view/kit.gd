class_name WorldKit
extends RefCounted
## The architecture modules from assets/models/kit/*.glb as plain meshes: mesh("tavern", "base"). Missing file or part = null and one warning.

const DIR := "res://assets/models/kit/%s.glb"
static var _files: Dictionary = {}       # file -> {part: ArrayMesh}, kept between games

static func file(name: String) -> Dictionary:
	if _files.has(name):
		return _files[name]
	var parts: Dictionary = {}
	var path: String = DIR % name
	if ResourceLoader.exists(path):
		var root: Node = (load(path) as PackedScene).instantiate()
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			parts[str(n.name)] = (n as MeshInstance3D).mesh
			(n as MeshInstance3D).mesh.resource_name = name + "/" + str(n.name)
		root.free()
	else:
		push_warning("no kit file: " + path)
	_files[name] = parts
	return parts

static func mesh(kit: String, part: String) -> ArrayMesh:
	return file(kit).get(part)

static func has(kit: String, part: String) -> bool:
	return file(kit).has(part)

const PLACES: Array[String] = ["landmarks", "sets", "common", "outside"]

## A thing by its name alone, wherever it was made: landmark, set piece, furniture or a prop of another task. Null when nobody made it.
static func find(part: String) -> ArrayMesh:
	for f: String in PLACES:
		if has(f, part):
			return mesh(f, part)
	return prop(part) if has_prop(part) else null

static func height(kit: String, part: String) -> float:
	var m: ArrayMesh = mesh(kit, part)
	return m.get_aabb().size.y if m else 0.0

# ---- models of other tasks (assets/models/props) as static kit parts

const PROPS := "res://assets/models/props/%s.glb"
static var _props: Dictionary = {}

static func has_prop(name: String) -> bool:
	return name != "" and ResourceLoader.exists(PROPS % name)

## A whole prop as one mesh in the vertex format of the static world, so any prop can be stamped into a chunk for free.
static func prop(name: String) -> ArrayMesh:
	if _props.has(name):
		return _props[name]
	var out: ArrayMesh = null
	if has_prop(name):
		var root: Node = (load(PROPS % name) as PackedScene).instantiate()
		out = _bake(root)
		root.free()
	elif has("common", name):
		out = mesh("common", name)
	else:
		push_warning("no model for prop: " + name)
	_props[name] = out
	return out

static func _bake(root: Node) -> ArrayMesh:
	var v: PackedVector3Array = []
	var n: PackedVector3Array = []
	var c: PackedColorArray = []
	var uv: PackedVector2Array = []
	var uv2: PackedVector2Array = []
	var ix: PackedInt32Array = []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var up: Node = mi
		while up is Node3D:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		for s: int in mi.mesh.get_surface_count():
			var m: BaseMaterial3D = mi.mesh.surface_get_material(s) as BaseMaterial3D
			var kind: String = m.resource_name if m else "paint"
			if kind == "glass":
				continue
			var a: Array = mi.mesh.surface_get_arrays(s)
			var from: int = v.size()
			var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var pc: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] else PackedColorArray()
			var glow: bool = kind == "glow"
			for i: int in pv.size():
				var p: Vector3 = at * pv[i]
				var q: Vector3 = (at.basis * pn[i]).normalized()
				v.append(p)
				n.append(q)
				var k: Color = m.emission if glow and m else (pc[i].linear_to_srgb() if i < pc.size() else Color.WHITE * 0.5)
				# painted shadow towards the floor, as the kit has it
				c.append(Color(k.r, k.g, k.b, clampf(0.62 + p.y * 0.45, 0.62, 1.0) if q.y < 0.7 else 1.0))
				uv.append(Vector2(p.z, -p.y) if absf(q.x) > 0.6 else (Vector2(p.x, p.z) if absf(q.y) > 0.6 else Vector2(p.x, -p.y)))
				uv2.append(Vector2(0, 2.35 if glow else 0.0))
			for i: int in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
				ix.append(from + i)
	if v.is_empty():
		return null
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out
