class_name KnifeModels
extends RefCounted
## KnifeModels.make(id) -> Node3D for hand, teammates, crates and icons. Blade towards -Z, edge towards -Y, middle of the handle at the origin.
## Loose parts by name: fold (flip), blade / bite / all (butterfly). move() poses them, shared by first and third person.

const RING := 0.078                # from the handle middle to the finger ring
const CATCH := 0.062               # how far off the open palm a caught knife lies until the fist closes
const REVERSE: Array[String] = ["karambit", "gold"]

static var _raw: Dictionary = {}
static var _angles := PackedFloat32Array([0, 0, 0, 0])

static func make(id: String, view: bool = false) -> Node3D:
	if not _raw.has(id):
		_raw[id] = _source(id)
	var out := Node3D.new()
	out.name = "knife_" + id
	var body: Node3D = (_raw[id] as Node3D).duplicate()
	body.name = "all"
	out.add_child(body)
	GunLook.dress(out, {}, view)
	return out

static func reverse(id: String) -> bool:
	return REVERSE.has(id)

static func _source(id: String) -> Node3D:
	for path: String in [GunModels.ARMS + "knife_%s.glb" % id, GunModels.ARMS + id + ".glb"]:
		if ResourceLoader.exists(path):
			return (load(path) as PackedScene).instantiate()
	push_warning("no model for knife: " + id)
	return PrimKit.new().box(Color("5e3b2c"), 0, 0, 0, 0.025, 0.03, 0.12).box(Color("c9d3dc"), 0, 0, -0.17, 0.006, 0.032, 0.22).node(PrimKit.paint(), "body")

## The very tip, for the trail. Same space as make()'s root.
static func tip(root: Node3D) -> Vector3:
	var best := Vector3.ZERO
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var at: Transform3D = GunModels._to_root(n as Node3D, root.get_node("all"))
		for v: Vector3 in (n as MeshInstance3D).mesh.get_faces():
			var p: Vector3 = at * v
			if p.z < best.z:
				best = p
	return Vector3(0.0, best.y, best.z)

static func forget() -> void:
	for id: String in _raw:
		(_raw[id] as Node3D).free()
	_raw.clear()

## Moves the loose parts and the knife in the palm. act: idle draw inspect slash stab, k = 0..1. Returns the grip: fist pinch open ring point.
static func move(root: Node3D, id: String, act: String, k: float, rare: bool = false) -> String:
	var g: Node3D = root.get_node("all")
	var draw: bool = act == "draw"
	var look: bool = act == "inspect"
	g.transform = Transform3D(Basis(Vector3.UP, PI) if reverse(id) else Basis.IDENTITY, Vector3.ZERO)
	if reverse(id):
		return _ring(g, k, draw, id == "gold") if draw or look else "ring"
	if id == "butterfly":
		return _fan(g, k, "joints_draw" if draw else ("joints_rare" if rare else "joints_inspect") if look else "")
	if id == "flip":
		return _flip(g, k, draw, look)
	if draw and id != "bowie":
		var grip: float = 1.0 - GunMotion.gate(k, 0.63, 0.755)
		_pivot(g, -0.032, (-1.0 if id in ["huntsman", "gut"] else 1.0) * TAU * GunMotion.gate(k, 0.055, 0.65), 0.043 * grip)
		return "pinch" if grip > 0.25 else "fist"
	if not look:
		return "fist"
	match id:
		"bowie":
			if k < 0.33:
				return _toss(g, (k - 0.105) / 0.183, -1.0, 0.104, -0.095)
			_roll(g, PI * GunMotion.windowed(k, 0.425, 0.886, 0.135))
		"m9":
			if k > 0.605:
				return _toss(g, (k - 0.64) / 0.17, 1.0, 0.119, -0.077)
			_roll(g, -PI * GunMotion.windowed(k, 0.239, 0.586, 0.105))
		"gut":
			_roll(g, TAU * (0.5 * GunMotion.gate(k, 0.195, 0.375) + 0.5 * GunMotion.gate(k, 0.56, 0.77)))
		"huntsman":
			if k < 0.365:
				return _toss(g, (k - 0.095) / 0.231, 2.0, 0.135, -0.059)
			_roll(g, PI * GunMotion.windowed(k, 0.516, 0.9, 0.115))
		"falchion":
			if rare: # stands on the thumb, wobbles, settles
				var w: float = GunMotion.windowed(k, 0.14, 0.83, 0.142)
				var a: float = (0.47 + 0.06 * sin(32.0 * k) * (1.0 - GunMotion.gate(k, 0.28, 0.53))) * w
				g.transform = Transform3D(Basis(Vector3.RIGHT, a), Vector3(-0.016 * w, (0.034 + 0.07 * sin(a)) * w, (-0.042 - 0.07 * cos(a)) * w))
				return "open" if w > 0.04 else "fist"
			var w2: float = GunMotion.windowed(k, 0.085, 0.535, 0.065)
			_pivot(g, -0.032, -TAU * 2.0 * GunMotion.gate(k, 0.14, 0.47), 0.045 * w2)
			return "pinch" if w2 > 0.18 else "fist"
	return "fist"

static func _roll(g: Node3D, a: float) -> void:
	g.basis = Basis(Vector3.BACK, a)

static func _pivot(g: Node3D, z: float, a: float, clearance: float) -> void:
	g.transform = Transform3D(Basis(Vector3.RIGHT, a) * g.basis, Vector3(-clearance, z * sin(a), z * (1.0 - cos(a))))

## Turns about the centre of mass in flight. The palm opens before the knife leaves it.
static func _toss(g: Node3D, u: float, turns: float, height: float, centre: float) -> String:
	var q: float = clampf(u, 0.0, 1.0)
	var arc: float = 4.0 * q * (1.0 - q)
	_pivot(g, centre, TAU * turns * lerpf(q, GunMotion.ease3(q), 0.28), 0.061 * GunMotion.windowed(q, 0.0, 1.0, 0.13))
	g.position.x -= CATCH * GunMotion.windowed(u, 0.02, 1.04, 0.07) # and it comes down on the palm, not through the heel of the hand
	g.position += Vector3(0.0, height * arc * 0.56, -height * arc * 0.83)
	return "open" if u > -0.045 and u < 0.99 else "fist"

static func _part(g: Node3D, part: String) -> Node3D:
	return g.find_child(part, true, false) as Node3D

static func _flip(g: Node3D, k: float, draw: bool, look: bool) -> String:
	var fold: float = 0.0
	var grip: float = 0.0
	if draw:
		fold = 1.0 - GunMotion.gate(k, 0.34, 0.55)
		grip = 1.0 - GunMotion.gate(k, 0.54, 0.68)
	elif look:
		fold = GunMotion.gate(k, 0.27, 0.405) - GunMotion.gate(k, 0.535, 0.61)
		grip = GunMotion.windowed(k, 0.22, 0.685, 0.06)
	var hinge: Node3D = _part(g, "fold")
	if hinge:
		hinge.rotation.x = (PI - 0.16) * fold
	g.position.x = -0.039 * grip
	return "pinch" if grip > 0.25 else "fist"

static func _fan(g: Node3D, k: float, track: String) -> String:
	var blade: Node3D = _part(g, "blade")
	var bite: Node3D = _part(g, "bite")
	if blade == null or bite == null:
		return "fist"
	var pin: Vector3 = _part(g, "safe").position
	var pin2: Vector3 = Vector3(pin.x, -pin.y, pin.z)
	if track == "":
		blade.transform = Transform3D.IDENTITY
		bite.transform = Transform3D(Basis.IDENTITY, pin2)
		return "fist"
	GunMotion.sample(KnifeView.track(track), k, _angles)
	var turn := Basis(Vector3.RIGHT, -deg_to_rad(_angles[1]))
	blade.transform = Transform3D(turn, pin - turn * pin) # about its pin
	bite.transform = blade.transform * Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(_angles[2])), pin2) # hangs on the blade's other pin
	var toy: Node3D = _part(g, "spin")
	if toy:
		toy.rotation.x = TAU * 9.0 * GunMotion.ease3(k)
	var grip: float = 1.0 - GunMotion.gate(k, 0.68, 0.79) if track == "joints_draw" else GunMotion.windowed(k, 0.015, 0.9, 0.064)
	_pivot(g, -0.032, deg_to_rad(_angles[3]), 0.04 * grip)
	return "pinch" if grip > 0.3 else "fist"

static func _ring(g: Node3D, k: float, draw: bool, gold: bool) -> String:
	var spin: float = GunMotion.gate(k, 0.09, 0.74) if draw else GunMotion.gate(k, 0.08, 0.38 if gold else 0.34)
	var back: float = 0.0 if draw else GunMotion.gate(k, 0.55 if gold else 0.68, 0.84 if gold else 0.865)
	var grip: float = 1.0 - GunMotion.gate(k, 0.71, 0.81) if draw else GunMotion.windowed(k, 0.035, 0.43 if gold else 0.39, 0.06) + GunMotion.windowed(k, 0.51 if gold else 0.64, 0.89 if gold else 0.915, 0.06)
	_pivot(g, -RING, TAU * (back * (2.0 if gold else 1.0) - spin * (3.0 if gold else (1.0 if draw else 2.0))), grip * 0.041)
	return "point" if grip > 0.18 else "ring"
