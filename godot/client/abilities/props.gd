class_name SpellProps
extends Node3D
## Pools of spell props: take("anvil"), move it, give it back. Shapes from shapes.gd, the piano is the map's own model.
## Painted parts wear the toy paint with the world's light, glowing parts their own lamp paint.

const GLOW := preload("res://client/abilities/shaders/glow.gdshader")
const GLOW_VIEW := preload("res://client/abilities/shaders/glow_view.gdshader")
const INKED: Array[String] = ["anvil", "mallet", "die", "flag", "key_w", "key_b", "safe", "fridge", "cow", "glove", "coil", "piano"]
const FILES := {"piano": "res://assets/models/props/piano.glb"}

var ctx
var paint: ShaderMaterial
var glow := ShaderMaterial.new()
var toon: ShaderMaterial              # clear tones and an ink line, for what comes out of a cartoon
var glow_view := ShaderMaterial.new()
var _free: Dictionary = {}       # id -> Array[Node3D]
var _meshes: Dictionary = {}     # id -> [painted mesh, glowing mesh]
var _out: Array[Node3D] = []

func setup(c) -> void:
	ctx = c
	if ToyModels.paint == null:
		ToyModels.setup(ctx.world)
	paint = ToyModels.paint
	glow.shader = GLOW
	glow_view.shader = GLOW_VIEW

func meshes(id: String) -> Array:
	if not _meshes.has(id):
		var out: Array = []
		if FILES.has(id) and ResourceLoader.exists(FILES[id]):
			var n: Node = (load(FILES[id]) as PackedScene).instantiate()
			var m: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
			out = [m.mesh, null]
			n.free()
		else:
			for k: PrimKit in SpellShapes.make(id):
				out.append(k.mesh(null) if not k._v.is_empty() else null)
		if INKED.has(id) and out[0]:
			out[0] = _with_ink(out[0])
		_meshes[id] = out
	return _meshes[id]

func take(id: String) -> Node3D:
	var pool: Array = _free.get_or_add(id, [])
	var n: Node3D = pool.pop_back() if not pool.is_empty() else _build(id)
	n.visible = true
	n.transform = Transform3D.IDENTITY
	fade(n, 1.0)
	_out.append(n)
	return n

func give(n: Node3D) -> void:
	if n and _out.has(n):
		_out.erase(n)
		n.visible = false
		(_free[n.get_meta("id")] as Array).append(n)

func _build(id: String) -> Node3D:
	var n := Node3D.new()
	n.set_meta("id", id)
	var i: int = 0
	for m: Mesh in meshes(id):
		if m:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.material_override = (toon if INKED.has(id) else paint) if i == 0 else glow
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(mi)
		i += 1
	add_child(n)
	return n

## The same mesh, and every corner knows which way is out of it.
static func _with_ink(m: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s: int in m.get_surface_count():
		var a: Array = m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var sum: Dictionary = {}
		for i: int in v.size():
			var key := Vector3i((v[i] * 2000.0).round())
			sum[key] = (sum.get(key, Vector3.ZERO) as Vector3) + n[i]
		var way := PackedFloat32Array()
		for i: int in v.size():
			var d: Vector3 = (sum[Vector3i((v[i] * 2000.0).round())] as Vector3).normalized()
			way.append_array([d.x, d.y, d.z, 0.0])
		a[Mesh.ARRAY_CUSTOM0] = way
		for k: int in [Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			a[k] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out

static func fade(n: Node3D, k: float) -> void:
	for c: Node in n.get_children():
		(c as MeshInstance3D).set_instance_shader_parameter("fade", k)

## The same thing for my hand: never cut by walls, own field of view.
func gadget(id: String) -> Node3D:
	var n := Node3D.new()
	var kits: Array[PrimKit] = SpellShapes.make(id)
	if not kits[0]._v.is_empty():
		var solid: MeshInstance3D = kits[0].node(PrimKit.paint(), "solid")
		n.add_child(solid)
		GunLook.dress(n, {}, true)
	if not kits[1]._v.is_empty():
		var lamp: MeshInstance3D = kits[1].node(glow_view, "lamp")
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.extra_cull_margin = 4.0
		n.add_child(lamp)
	return n

func tick(_dt: float) -> void:
	pass

func reset() -> void:
	for n: Node3D in _out.duplicate():
		give(n)
