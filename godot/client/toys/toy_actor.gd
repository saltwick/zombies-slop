class_name ToyActor
extends Node3D
## One of the big helpers from assets/models/chars (Gary, Mothilda, the Kettle, the Landlord): bones and clips, wearing the toy material.
## The clips run by hand from the toy's own tick, so their cost shows in Toys.cost and nothing moves while hidden. No file: the lump of ToyModels.

const DIR := "res://assets/models/chars/"
const SHADER := preload("res://client/toys/shaders/toy_char.gdshader")

static var _paint: Dictionary = {}     # id -> ShaderMaterial, each has its own atlas

var skin: Array[MeshInstance3D] = []
var clip: String = ""
var _anim: AnimationPlayer
var _bones: Skeleton3D
var _owed: float = randf() * 0.03   # so that not all of them move in the same frame
var _rate: float = 0.0333

static func make(id: String) -> ToyActor:
	var a := ToyActor.new()
	a.name = id
	var body: Node3D
	if ResourceLoader.exists(DIR + id + ".glb"):
		body = (load(DIR + id + ".glb") as PackedScene).instantiate()
		a.skin = ToyModels.meshes(body)
		for m: MeshInstance3D in a.skin:
			m.material_override = paint(id, m.mesh)
			m.extra_cull_margin = 2.0
		var players: Array[Node] = body.find_children("*", "AnimationPlayer", true, false)
		var bones: Array[Node] = body.find_children("*", "Skeleton3D", true, false)
		a._bones = bones[0] as Skeleton3D if not bones.is_empty() else null
		if not players.is_empty():
			a._anim = players[0]
			a._anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	else:
		body = ToyModels.make(id)
		a.skin = ToyModels.meshes(body)
	a.add_child(body)
	return a

## The model's own atlas in the toy shader.
static func paint(id: String, mesh: Mesh) -> ShaderMaterial:
	if not _paint.has(id):
		var m: ShaderMaterial = ToyModels.material(SHADER)
		var src := mesh.surface_get_material(0) as BaseMaterial3D
		if src:
			m.set_shader_parameter("atlas", src.albedo_texture)
			m.set_shader_parameter("glow", src.emission_texture)
		_paint[id] = m
	return _paint[id]

## Starts a clip unless it is already running. secs > 0 stretches it to that length.
func play(what: String, secs: float = 0.0, again: bool = false, blend: float = 0.18) -> void:
	if _anim == null or clip == what and not again or not _anim.has_animation(what):
		return
	if clip == what:
		_anim.stop(true)
	clip = what
	_anim.play(what, blend, _anim.get_animation(what).length / secs if secs > 0.0 else 1.0)

## The clip from its end to its start, for leaving the way it came.
func play_back(what: String, secs: float) -> void:
	if _anim == null or not _anim.has_animation(what):
		return
	clip = what + " back"
	_anim.play(what, 0.1, -_anim.get_animation(what).length / secs, true)

## Thirty poses a second are plenty, fewer for what belongs to others or is far away, none while nobody looks. `eye`: the camera, null = always.
func step(dt: float, eye: Camera3D = null, mine: bool = true) -> void:
	if _anim == null:
		return
	_owed += dt
	if _owed < _rate:
		return
	if eye:
		var far: float = eye.global_position.distance_squared_to(global_position)
		_rate = 0.0333 if mine and far < 400.0 else (0.05 if far < 200.0 else 0.0833)
		if far > 25.0 and not eye.is_position_in_frustum(global_position):
			_owed = minf(_owed, 0.5)
			return
	_anim.advance(_owed)
	_owed = 0.0

## A point near a bone, in the world. `at` is measured along the bone's own axes.
func at_bone(bone: String, at: Vector3 = Vector3.ZERO) -> Vector3:
	var i: int = _bones.find_bone(bone) if _bones else -1
	return _bones.global_transform * (_bones.get_bone_global_pose(i) * at) if i >= 0 else global_transform * at

static func forget() -> void:
	_paint.clear()

## Still pictures of a clip as plain meshes, for crowds that are too many for bones. Skinned here once, on the processor.
static func bake(id: String, file: String, what: String, poses: int) -> Array[Mesh]:
	var out: Array[Mesh] = []
	if not ResourceLoader.exists(DIR + file + ".glb"):
		out.append(ToyModels.mesh_of(id))
		return out
	var body: Node3D = (load(DIR + file + ".glb") as PackedScene).instantiate()
	var mi: MeshInstance3D = ToyModels.meshes(body)[0]
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var clip_of: Animation = (body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).get_animation(what)
	var src: Array = mi.mesh.surface_get_arrays(0)
	var mat: ShaderMaterial = paint(id, mi.mesh)
	for i: int in poses:
		_pose(sk, clip_of, clip_of.length * i / poses)
		var x: Array[Transform3D] = []
		for b: int in mi.skin.get_bind_count():
			var bone: int = mi.skin.get_bind_bone(b)
			if bone < 0:
				bone = sk.find_bone(mi.skin.get_bind_name(b))
			x.append(sk.get_bone_global_pose(bone) * mi.skin.get_bind_pose(b))
		out.append(_bend(src, x, mat))
	body.free()
	return out

## AnimationPlayer needs the tree, a skeleton alone does not.
static func _pose(sk: Skeleton3D, a: Animation, t: float) -> void:
	for i: int in a.get_track_count():
		var bone: int = sk.find_bone(a.track_get_path(i).get_concatenated_subnames())
		if bone < 0:
			continue
		match a.track_get_type(i):
			Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(bone, a.position_track_interpolate(i, t))
			Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(bone, a.rotation_track_interpolate(i, t))
			Animation.TYPE_SCALE_3D: sk.set_bone_pose_scale(bone, a.scale_track_interpolate(i, t))

static func _bend(src: Array, x: Array[Transform3D], mat: Material) -> Mesh:
	var v: PackedVector3Array = (src[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var n: PackedVector3Array = (src[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var bones: PackedInt32Array = src[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = src[Mesh.ARRAY_WEIGHTS]
	var each: int = bones.size() / v.size()
	for i: int in v.size():
		var p := Vector3.ZERO
		var d := Vector3.ZERO
		for k: int in each:
			var w: float = weights[i * each + k]
			if w > 0.0:
				var m: Transform3D = x[bones[i * each + k]]
				p += m * v[i] * w
				d += m.basis * n[i] * w
		v[i] = p
		n[i] = d.normalized()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	for k: int in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
		arrays[k] = src[k]
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(0, mat)
	return out
