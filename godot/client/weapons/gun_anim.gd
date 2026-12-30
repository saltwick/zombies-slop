class_name GunAnim
extends RefCounted
## One animation of data/gun_anims.json, fitted to one gun: hand places are looked up on the model, so one reload suits every rifle.

enum { MAG_IN, MAG_HAND, MAG_GONE, MAG_FALL }
const MAG_STATES := {"in": MAG_IN, "hand": MAG_HAND, "gone": MAG_GONE, "fall": MAG_FALL}

class Hand:
	var keys: Array[PackedFloat32Array] = []
	var poses: Array = []              # [[t, pose], ...]
	var val := PackedFloat32Array()    # sampled: _, x, y, z, pitch, yaw, roll

	func pose_at(t: float) -> String:
		var p: String = poses[0][1]
		for row: Array in poses:
			if t >= float(row[0]) - 0.03: # the hand opens just before it arrives
				p = row[1]
		return p

var name: String = ""
var secs: float = 1.0
var delay: float = 0.0
var gun: Array[PackedFloat32Array] = []
var gun_val := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
var left: Hand = null
var right: Hand = null
var mag: Array = []                    # [[t, state], ...]
var parts: Dictionary = {}             # name -> keys
var cues: Array = []                   # [[t, name], ...]
var _one := PackedFloat32Array([0, 0])

## places: name -> Vector3 in gun space. poses: default pose of a place.
static func fit(id: String, places: Dictionary, left_pose: String, empty: bool) -> GunAnim:
	var row: Dictionary = Data.row("gun_anims", id)
	if row.is_empty():
		return null
	var a := GunAnim.new()
	a.name = id
	a.secs = float(row.get("secs", 1.0))
	a.delay = float(row.get("delay", 0.0))
	a.gun = _angles(row.get("gun", [[0, 0, 0, 0, 0, 0, 0]]))
	if row.has("left"):
		a.left = _hand(row["left"], places, left_pose)
	if row.has("right"):
		a.right = _hand(row["right"], places, "grip")
	for m: Array in row.get("mag", []):
		a.mag.append([float(m[0]), MAG_STATES.get(m[1], MAG_IN)])
	for p: String in row.get("parts", {}):
		var keys: Array[PackedFloat32Array] = []
		for k: Array in row["parts"][p]:
			keys.append(PackedFloat32Array([k[0], (1.0 if empty else 0.0) if k[1] is String else float(k[1])]))
		a.parts[p] = keys
	a.cues = row.get("cues", [])
	return a

static func _angles(rows: Array) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	for r: Array in rows:
		out.append(PackedFloat32Array([r[0], r[1], r[2], r[3], deg_to_rad(r[4]), deg_to_rad(r[5]), deg_to_rad(r[6])]))
	return out

static func _hand(rows: Array, places: Dictionary, rest_pose: String) -> Hand:
	var h := Hand.new()
	h.val = PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
	var last: Array = [0.0, 0.0, 0.0]
	for r: Array in rows: # [t, place, x, y, z, pitch, yaw, roll, pose]; what is left out is 0, turns stay as they were
		var at: Vector3 = places.get(str(r[1]), Vector3.ZERO)
		if r.size() >= 5:
			at += Vector3(r[2], r[3], r[4])
		if r.size() >= 8:
			last = [r[5], r[6], r[7]]
		elif str(r[1]) in ["fore", "grip", "pocket"]:
			last = [0.0, 0.0, 0.0]
		h.keys.append(PackedFloat32Array([r[0], at.x, at.y, at.z, deg_to_rad(last[0]), deg_to_rad(last[1]), deg_to_rad(last[2])]))
		var pose: String = str(r[8]) if r.size() >= 9 else ""
		if pose == "" and str(r[1]) in ["fore", "grip"]:
			pose = rest_pose
		if pose != "" and (h.poses.is_empty() or h.poses[-1][1] != pose):
			h.poses.append([float(r[0]), pose])
	if h.poses.is_empty():
		h.poses.append([0.0, rest_pose])
	return h

func sample(t: float) -> void:
	GunMotion.sample(gun, t, gun_val)
	if left:
		GunMotion.sample(left.keys, t, left.val)
	if right:
		GunMotion.sample(right.keys, t, right.val)

func part(p: String, t: float) -> float:
	if not parts.has(p):
		return 0.0
	return GunMotion.sample(parts[p], t, _one)[1]

func mag_state(t: float) -> int:
	var s: int = MAG_IN
	for m: Array in mag:
		if t >= m[0]:
			s = m[1]
	return s

static func pos_of(v: PackedFloat32Array) -> Vector3:
	return Vector3(v[1], v[2], v[3])

static func rot_of(v: PackedFloat32Array) -> Vector3:
	return Vector3(v[4], v[5], v[6])
