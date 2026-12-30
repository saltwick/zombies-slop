class_name GunModels
extends RefCounted
## GunModels.make(id, instance) -> Node3D for every place that shows a gun: hands, box, wall, teammates, dev panel.
## Muzzle along -Z, grip at the origin, real size. Children: muzzle, sight, eject, hand_l, hand_r (Node3D markers).
## Sources, best first: assets/models/arms/<id>.glb · the browser game's glb · plain shapes.
## view = false bakes all parts into one mesh (a few draw calls); view = true keeps slide, mag, bolt ... as nodes to move.

const ARMS := "res://assets/models/arms/"
const ORIG := "res://assets/orig/models/"
const MARKERS: Array[String] = ["muzzle", "muzzle2", "sight", "eject", "hand_l", "hand_r"]
## Browser glbs are centred lumps with the barrel towards +Z: length and [up, back] so the grip ends at the origin, height of the sight line.
const OLD_FIT := {
	"blade": [0.68, -0.026, 0.159, 0.2], "golden": [0.44, -0.054, 0.025, 0.105], "seeker": [1.06, -0.049, 0.0, 0.29], "pistol": [0.34, -0.039, 0.025, 0.105],
	"smg": [0.69, -0.104, 0.096, 0.105], "shotgun": [0.94, -0.049, 0.084, 0.105], "rifle": [1.04, -0.029, 0.085, 0.19], "ak": [0.88, -0.101, 0.105, 0.105],
	"minigun": [1.0, 0.0, 0.0, 0.18], "crossbow": [0.78, -0.053, 0.076, 0.105], "raygun": [0.52, -0.033, 0.008, 0.19], "goose": [0.93, 0.0, 0.0, 0.323], "voidstaff": [1.15, -0.027, 0.015, 0.22],
}

static var _raw: Dictionary = {}       # id -> Node3D, undressed, parts apart
static var _baked: Dictionary = {}     # id -> ArrayMesh
static var _backs: Dictionary = {}
static var _warned: Dictionary = {}

static func make(id: String, instance: Dictionary = {}, view: bool = false) -> Node3D:
	var raw: Node3D = _source(id)
	var out: Node3D
	if view or id == "cards":
		out = raw.duplicate()
	else:
		out = Node3D.new()
		var mi := MeshInstance3D.new()
		mi.name = "body"
		mi.mesh = _bake(id, raw)
		out.add_child(mi)
		for n: String in MARKERS:
			var at: Node3D = raw.find_child(n, true, false)
			if at:
				var m := Node3D.new()
				m.name = n
				m.transform = _to_root(at, raw)
				out.add_child(m)
	out.name = "gun_" + id
	out.set_meta("gun", id)
	repaint(out, instance, view)
	return out

## One shared mesh per hand size, no private faces in the world model.
static func set_backs(gun: Node3D, count: int) -> void:
	if gun.get_meta("backs", -1) == count:
		return
	gun.set_meta("backs", count)
	var backs := gun.find_child("backs", true, false) as MeshInstance3D
	if not backs:
		return
	backs.visible = count > 0
	if count <= 0:
		return
	if not _backs.has(count):
		var kit := PrimKit.new()
		var step := minf(0.112, 0.332 / count)
		var width := step * 0.89
		for i: int in count:
			var x := 0.038 + (i - (count - 1) * 0.5) * step
			var y := 0.021
			kit.box(Color("fff1c3"), x, y, 0.031, width, 0.126, 0.005)
			kit.box(Color("593494"), x, y, 0.035, width - 0.008, 0.117, 0.004)
			kit.ring(Color("ffcc48"), x, y, 0.039, width * 0.26, 0.003)
			kit.box(Color.WHITE, x, y, 0.039, width * 0.19, 0.005, 0.003)
		_backs[count] = kit.mesh(PrimKit.paint())
	backs.mesh = _backs[count]

## New paint on a gun that is already in the scene (tier up, packed).
static func repaint(gun: Node3D, instance: Dictionary, view: bool = false) -> void:
	if gun.get_meta("gun", "") == "cards":
		var washed: bool = instance.get("pap", false)
		for part: String in ["gold", "bands"]:
			var piece := gun.find_child(part, true, false) as Node3D
			if piece:
				piece.visible = (part == "gold") == washed
		var cfg := Data.row("card_rules", "deck")
		var n: int = instance.get("backs", cfg.hand2 if washed else cfg.hand)
		set_backs(gun, 0 if view else n)
	GunLook.dress(gun, instance, view)

static func has_model(id: String) -> bool:
	return ResourceLoader.exists(ARMS + id + ".glb")

static func forget() -> void:
	for id: String in _raw:
		(_raw[id] as Node3D).free()
	_raw.clear()
	_baked.clear()
	_backs.clear()

static func _source(id: String) -> Node3D:
	if _raw.has(id):
		return _raw[id]
	var root: Node3D
	if ResourceLoader.exists(ARMS + id + ".glb"):
		root = _load(ARMS + id + ".glb")
	elif ResourceLoader.exists(ORIG + "gun_%s.glb" % id):
		root = _old(id)
	else:
		root = _shapes(id)
	_mark(root, id)
	_raw[id] = root
	return root

static func _load(path: String) -> Node3D:
	var n: Node3D = (load(path) as PackedScene).instantiate()
	for p: Node in n.find_children("*", "AnimationPlayer", true, false):
		p.free()
	return n

static func _old(id: String) -> Node3D:
	var holder := Node3D.new()
	var obj: Node3D = _load(ORIG + "gun_%s.glb" % id)
	holder.add_child(obj)
	obj.rotation.y = PI
	var box: AABB = _bounds(holder)
	var fit: Array = OLD_FIT.get(id, [0.8, 0.0, 0.0, 0.12])
	var k: float = float(fit[0]) / maxf(0.001, box.size.z)
	obj.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * k), -box.get_center() * k + Vector3(0.0, fit[1], -float(fit[0]) * 0.28 + float(fit[2])))
	return holder

## Something that still looks like a gun when every file is missing.
static func _shapes(id: String) -> Node3D:
	if not _warned.has(id):
		_warned[id] = true
		push_warning("no model for gun: " + id)
	var root := Node3D.new()
	root.add_child(PrimKit.new().box(Color("5e3b2c"), 0, -0.05, 0.02, 0.05, 0.13, 0.06, Vector3(0.25, 0, 0)).box(Color("3d4657"), 0, 0.05, -0.12, 0.06, 0.08, 0.36)
		.tube(Color("9aa5b2"), 0, 0.055, -0.4, 0.018, 0.26).box(Color("e5a249"), 0, 0.095, -0.12, 0.02, 0.01, 0.3).node(PrimKit.paint(), "body"))
	return root

static func _mark(root: Node3D, id: String) -> void: # every model gets every marker, so nobody has to ask
	var box: AABB = _bounds(root)
	var fit: Array = OLD_FIT.get(id, [])
	var front: float = box.position.z
	var top: float = box.end.y
	_need(root, "muzzle", Vector3(0.0, 0.03, front))
	_need(root, "sight", Vector3(0.0, float(fit[3]) if fit.size() > 3 else top + 0.01, 0.05))
	_need(root, "eject", Vector3(0.035, 0.05, -0.05))
	_need(root, "hand_r", Vector3.ZERO)
	_need(root, "hand_l", Vector3(0.0, 0.02, maxf(front * 0.5, -0.36)) if box.size.z > 0.5 else Vector3(0.0, -0.03, -0.05))

static func _need(root: Node3D, name: String, at: Vector3) -> void:
	if root.find_child(name, true, false) == null:
		var m := Node3D.new()
		m.name = name
		m.position = at
		root.add_child(m)

static func _to_root(n: Node3D, root: Node3D) -> Transform3D:
	var t: Transform3D = n.transform
	var p: Node = n.get_parent()
	while p != root and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t

static func _bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first: bool = true
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = _to_root(n as Node3D, root) * (n as MeshInstance3D).mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

## All parts in one mesh, one surface per material.
static func _bake(id: String, raw: Node3D) -> ArrayMesh:
	if _baked.has(id):
		return _baked[id]
	var tools: Dictionary = {}
	var mats: Dictionary = {}
	for n: Node in raw.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not mi.visible:
			continue
		var t: Transform3D = _to_root(mi, raw)
		for i: int in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(i)
			var key: String = GunLook.role_of(m) + GunLook._src_key(m)
			if not tools.has(key):
				tools[key] = SurfaceTool.new()
				mats[key] = m
			(tools[key] as SurfaceTool).append_from(mi.mesh, i, t)
	var out := ArrayMesh.new()
	for key: String in tools:
		var st: SurfaceTool = tools[key]
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, mats[key])
	_baked[id] = out
	return out
