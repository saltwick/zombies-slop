class_name ToyModels
extends RefCounted
## Creatures and props of the special weapons: assets/models/toys/<name>.glb (built by tools/blender/toys.py), dressed in the toy shader.
## Moving parts are child nodes with their joint as origin. No file: a coloured lump and one warning.

const DIR := "res://assets/models/toys/"
const TOY := preload("res://client/toys/shaders/toy.gdshader")
const NOODLE := preload("res://client/toys/shaders/noodle.gdshader")
const LUMPS := {"fist_l": [0.17, "5fd8d0"], "gary": [2.6, "7d93bd"], "landlord": [3.4, "9b4f45"], "mothilda": [0.6, "c9743c"], "kettle": [0.6, "cf7440"], "pal": [0.5, "8fbf9c"], "bunny": [0.22, "b3a6c6"], "fist": [0.17, "ff7fb6"], "mat": [0.4, "b0834c"]}

static var paint: ShaderMaterial = null
static var lamp: ShaderMaterial = null
static var foam: ShaderMaterial = null
static var _raw: Dictionary = {}
static var _world: Node = null

## Once per game, with the world's light if there is one.
static func setup(world: Node) -> void:
	_world = world
	paint = material(TOY)
	lamp = material(TOY, 1.0)
	foam = material(NOODLE)

static func material(shader: Shader, gain: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("gain", gain)
	if _world and _world.has_method("bind_light"):
		_world.bind_light(m)
	return m

static func make(id: String) -> Node3D:
	if paint == null:
		setup(null)
	var out: Node3D
	if not _raw.has(id):
		_raw[id] = _load(id)
	if _raw[id]:
		out = (_raw[id] as PackedScene).instantiate()
	else:
		var row: Array = LUMPS.get(id, [0.3, "b9a7d0"])
		out = Node3D.new()
		var r: float = row[0]
		out.add_child(PrimKit.new().ball(Color(row[1]), 0.0, r, 0.0, r).ball(Color.WHITE, r * 0.4, r * 1.35, r * 0.75, r * 0.2).ball(Color.WHITE, -r * 0.4, r * 1.35, r * 0.75, r * 0.2).node(paint, "body"))
	for n: Node in out.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, lamp if src and src.resource_name.begins_with("glow") else paint)
	out.name = id
	return out

static func _load(id: String) -> PackedScene:
	if ResourceLoader.exists(DIR + id + ".glb"):
		return load(DIR + id + ".glb") as PackedScene
	push_warning("no toy model for %s, using a lump" % id)
	return null

## The one mesh of a model without moving parts, for crowds of them.
static func mesh_of(id: String) -> Mesh:
	var n: Node3D = make(id)
	var list: Array[Node] = n.find_children("*", "MeshInstance3D", true, false)
	var m: Mesh = (list[0] as MeshInstance3D).mesh.duplicate() if not list.is_empty() else BoxMesh.new()
	if not list.is_empty():
		for i: int in m.get_surface_count():
			m.surface_set_material(i, (list[0] as MeshInstance3D).get_surface_override_material(i))
	n.free()
	return m

static func meshes(n: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for m: Node in n.find_children("*", "MeshInstance3D", true, false):
		out.append(m as MeshInstance3D)
	return out

static func forget() -> void:
	_raw.clear()
	_world = null
	ToyActor.forget()
	paint = null
	lamp = null
	foam = null
