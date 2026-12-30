class_name CharRig
extends Node3D
## One skinned character from assets/models/chars: skeleton, clips, up to three levels of detail and several bodies on the same bones
## (the boss changes his). The owner turns the crank: play() says what, advance() moves the bones, afterwards bones may be posed by hand.

const DIR := "res://assets/models/chars/"
const SHADER := preload("res://client/entities/char.gdshader")
const LOD := [["", 0.0], ["_lod1", 16.0], ["_lod2", 34.0]]

static var _mats: Dictionary = {}          # source material -> dressed one, shared by everybody
static var _info: Dictionary = {}          # chars.json

var skel: Skeleton3D
var anim: AnimationPlayer
var clips: Dictionary = {}                 # chars.json of this one: {name: {secs, loop, metres}}
var bones: Dictionary[String, int] = {}
var clip: String = ""
var shown: int = 0                         # which body
var level: int = 0
var skins: Array[MeshInstance3D] = []      # everything that may be visible, for instance parameters
var _bodies: Array[Array] = []             # body -> [near, mid, far]
var _dist_k: float = 1.0

static func info(id: String) -> Dictionary:
	if _info.is_empty():
		_info = Data.read_json(DIR + "chars.json")
	return _info.get(id, {})

static func forget() -> void:
	_mats.clear()

## ids: bodies with the same skeleton, the first one brings the clips. size: how big it is, bigger ones keep their detail longer.
static func make(ids: PackedStringArray, world: Node, size: float = 1.8, spare: String = "") -> CharRig:
	var r := CharRig.new()
	r._dist_k = maxf(1.0, size / 2.4)
	for id: String in ids:
		r._body(id, world, size)
	if r.skel == null and spare != "" and ResourceLoader.exists(spare):
		r._body(spare, world, size)
	if r.skel == null:
		push_warning("no rig for %s, using a capsule" % ids[0])
		var m := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.height = size
		cap.radius = size * 0.2
		m.mesh = cap
		m.position.y = size * 0.5
		r.add_child(m)
		return r
	r.clips = info(ids[0]).get("clips", {})
	for i: int in r.skel.get_bone_count():
		r.bones[r.skel.get_bone_name(i)] = i
	r.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	r.anim.deterministic = true            # a bone without a track goes back to rest instead of keeping the last clip's pose
	r.show_body(0)
	return r

func _body(id: String, world: Node, size: float) -> void:
	var set_of: Array = []
	for row: Array in LOD:
		var path: String = id if id.begins_with("res://") else DIR + id + row[0] + ".glb"
		if not ResourceLoader.exists(path):
			continue
		if id.begins_with("res://") and not set_of.is_empty():
			break
		var scene: Node3D = (load(path) as PackedScene).instantiate()
		var rig: Skeleton3D = find(scene, "Skeleton3D") as Skeleton3D
		var mesh: MeshInstance3D = find(scene, "MeshInstance3D") as MeshInstance3D
		if rig == null or mesh == null:
			scene.free()
			continue
		if skel == null:
			skel = rig
			anim = find(scene, "AnimationPlayer") as AnimationPlayer
			add_child(scene)
		else:
			mesh.get_parent().remove_child(mesh)
			mesh.owner = null
			skel.add_child(mesh)
			mesh.skeleton = NodePath("..")
			scene.free()
		_dress(mesh, world, size)
		mesh.visible = false
		set_of.append(mesh)
		skins.append(mesh)
	if not set_of.is_empty():
		_bodies.append(set_of)

static func find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c: Node in n.get_children():
		var hit: Node = find(c, cls)
		if hit:
			return hit
	return null

static func _dress(mi: MeshInstance3D, world: Node, size: float) -> void:
	for i: int in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if src == null:
			continue
		var key: String = "%d:%d" % [src.get_instance_id(), world.get_instance_id() if world else 0]
		if not _mats.has(key):
			var m := ShaderMaterial.new()
			m.shader = SHADER
			m.set_shader_parameter("atlas", src.albedo_texture)
			if src.emission_enabled and src.emission_texture:
				m.set_shader_parameter("glow_map", src.emission_texture)
			m.set_shader_parameter("dyed", 1.0 if src.resource_name.containsn("tint") else 0.0)
			m.set_shader_parameter("height", size)
			if size > 4.0: # the big ones stand in dark halls and must be seen from the far end
				m.set_shader_parameter("self_light", 0.34)
				m.set_shader_parameter("back_light", Vector3(0.9, 0.5, 0.2))
			if world and world.has_method("bind_light"):
				world.bind_light(m)
			_mats[key] = m
		mi.set_surface_override_material(i, _mats[key])

# ---- what is on screen ----
func show_body(i: int) -> void:
	if _bodies.is_empty():
		return
	shown = clampi(i, 0, _bodies.size() - 1)
	_refresh()

func _refresh() -> void:
	for b: int in _bodies.size():
		for l: int in _bodies[b].size():
			_bodies[b][l].visible = b == shown and l == mini(level, _bodies[b].size() - 1)

## Picks the level of detail. A little sticky, so nobody flickers on the border.
func far(dist: float) -> void:
	dist /= _dist_k
	var want: int = 0
	for l: int in range(1, LOD.size()):
		if dist > float(LOD[l][1]) * (1.0 if level < l else 0.88):
			want = l
	if want != level:
		level = want
		_refresh()

func paint(key: StringName, value: Variant) -> void:
	for m: MeshInstance3D in skins:
		m.set_instance_shader_parameter(key, value)

func shadows(on: bool) -> void:
	for m: MeshInstance3D in skins:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ---- movement ----
func has(id: String) -> bool:
	return anim != null and anim.has_animation(id)

func secs(id: String) -> float:
	return anim.get_animation(id).length if has(id) else 1.0

## Metres one cycle covers, 0 = does not travel.
func metres(id: String) -> float:
	return float((clips.get(id, {}) as Dictionary).get("metres", 0.0))

## Starts a clip. The same looping clip again changes nothing; again = from the start.
func play(id: String, blend: float = 0.15, again: bool = false, from: float = 0.0) -> void:
	if (clip == id and not again) or not has(id):
		return
	if clip == id:
		anim.stop(true)
	clip = id
	anim.play(id, blend)
	if from > 0.0:
		anim.seek(from)

func speed(rate: float) -> void:
	if anim:
		anim.speed_scale = rate

func advance(dt: float) -> void:
	if anim and clip != "":
		anim.advance(dt)

## Speed of the clip so that the feet stay where they step.
func pace(id: String, speed: float, slow: float = 0.45, fast: float = 2.2) -> float:
	var m: float = metres(id)
	return clampf(speed * secs(id) / m, slow, fast) if m > 0.0 else 1.0

func playing() -> bool:
	return anim != null and anim.is_playing()

func at() -> float:
	return anim.current_animation_position if anim and anim.is_playing() else INF

func has_bone(id: String) -> bool:
	return bones.has(id)

func bone(id: String) -> int:
	return bones.get(id, -1)

## A point on a bone, in world space.
func point(id: String, off: Vector3 = Vector3.ZERO) -> Vector3:
	var b: int = bones.get(id, -1)
	if b < 0:
		return global_position
	return skel.global_transform * (skel.get_bone_global_pose(b) * off)

func pose(id: String, x: float, y: float = 0.0, z: float = 0.0) -> void:
	var b: int = bones.get(id, -1)
	if b >= 0:
		skel.set_bone_pose_rotation(b, Basis.from_euler(Vector3(x, y, z), EULER_ORDER_XYZ).get_rotation_quaternion())

## Turns a bone further, on top of the clip, about the character's own axes.
func turn(id: String, q: Quaternion) -> void:
	var b: int = bones.get(id, -1)
	if b >= 0:
		skel.set_bone_pose_rotation(b, q * skel.get_bone_pose_rotation(b))
