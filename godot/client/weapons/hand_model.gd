class_name HandModel
extends Node3D
## One gloved hand with its sleeve. The glove file holds the same hand in five poses: grip, support, open, fist, point (<pose>_l, <pose>_r).
## Origin = what the hand holds. Pose changes swap a mesh, which reads well at toy size and costs nothing.

static var _files: Dictionary = {}     # glove id -> Dictionary[node name, Mesh]

var side: String = "r"
var pose: String = ""
var glove: String = ""
var _mesh := MeshInstance3D.new()
var _look: Dictionary = {}

func _init(side_: String) -> void:
	side = side_
	name = "hand_" + side
	add_child(_mesh)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.extra_cull_margin = 4.0

func wear(id: String) -> void:
	if glove != id:
		glove = id
		_put()

func set_pose(p: String) -> void:
	if pose != p:
		pose = p
		_put()

func _put() -> void:
	var set_: Dictionary = meshes(glove)
	var m: Mesh = set_.get("%s_%s" % [pose, side], set_.get("grip_" + side))
	_mesh.mesh = m
	if m:
		for i: int in m.get_surface_count():
			_mesh.set_surface_override_material(i, GunLook.material(m.surface_get_material(i), {}, true))

## Where the elbow is from here, per pose, for the left hand. The right one is its mirror.
const FOREARM := {"support": Vector3(-0.27, -0.25, 0.37)}
const FOREARM_ELSE := Vector3(-0.23, -0.16, 0.38)

## Bends the whole hand a little so its sleeve runs to an elbow (parent space). Keeps a reaching arm out of the picture. weight 0..1.
func aim(elbow: Vector3, weight: float) -> void:
	if weight <= 0.001:
		return
	var f: Vector3 = FOREARM.get(pose, FOREARM_ELSE)
	if side == "r":
		f.x = -f.x
	var from: Vector3 = (basis * f).normalized()
	var to: Vector3 = (elbow - position).normalized()
	if from.dot(to) > -0.99:
		basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(from, to), weight)) * basis

static func meshes(id: String) -> Dictionary:
	if _files.has(id):
		return _files[id]
	var out: Dictionary = {}
	var path: String = GunModels.ARMS + id + ".glb"
	if not ResourceLoader.exists(path) and id != "plain":
		out = meshes("plain")
	elif ResourceLoader.exists(path):
		var root: Node = (load(path) as PackedScene).instantiate()
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			out[String(n.name)] = (n as MeshInstance3D).mesh
		root.free()
	else:
		push_warning("no glove model, using a mitten")
		for s: String in ["l", "r"]:
			var k: float = -1.0 if s == "l" else 1.0
			var mitt := PrimKit.new().ball(Color("6b4434"), 0.02 * k, -0.02, 0.0, 0.05, 0.055, 0.06).tube(Color("3a4356"), 0.09 * k, -0.1, 0.2, 0.055, 0.32)
			out["grip_" + s] = mitt.mesh(PrimKit.paint())
	_files[id] = out
	return out

static func forget() -> void:
	_files.clear()
