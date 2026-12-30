class_name GunParts
extends RefCounted
## The moving bits of the gun in my hands, found by node name: slide bolt pump cylinder barrel hammer trigger spin mag belt (and their _l twins on a pair).

const NAMES: Array[String] = ["slide", "slide_l", "bolt", "pump", "cylinder", "barrel", "hammer", "lever", "trigger", "trigger_l", "spin", "mag", "belt"]

var gun: Node3D
var feel: Dictionary
var nodes: Dictionary = {}
var rest: Dictionary = {}          # name -> Transform3D
var muzzles: Array[Node3D] = []
var eject_at: Node3D
var sight_at: Vector3
var locked: bool = false           # slide held back on empty

var _since: PackedFloat32Array = []   # per barrel of a pair
var _spin: float = 0.0
var _spin_v: float = 0.0
var _step: float = 0.0             # wanted turn of barrels or cylinder, in steps
var _step_now: float = 0.0
var _shots: int = 0
var _mag_hold: Vector3
var _left_nodes: Array[Node3D] = []
var _right_nodes: Array[Node3D] = []
var _pair_rest: Dictionary = {}
var _dual: bool = false
var _fall_t: float = 0.0
var _hammer_t: float = 9.0

func fit(gun_: Node3D, feel_: Dictionary) -> void:
	gun = gun_
	feel = feel_
	nodes.clear()
	rest.clear()
	_since = [9.0, 9.0]
	_step = 0.0
	_step_now = 0.0
	_shots = 0
	_spin_v = 0.0
	locked = false
	for n: Node in gun.find_children("*", "Node3D", true, false):
		var low: String = String(n.name).to_lower()
		if low == "barrels": # the browser game's name for it
			low = "spin"
		if NAMES.has(low):
			nodes[low] = n
			rest[low] = (n as Node3D).transform
	muzzles.clear()
	for m: String in ["muzzle", "muzzle2"]:
		var at: Node = gun.find_child(m, true, false)
		if at:
			muzzles.append(at)
	eject_at = gun.find_child("eject", true, false)
	sight_at = _at("sight", Vector3(0.0, 0.1, 0.05))
	_mag_hold = _mag_grab()
	_dual = str(feel.get("left", "")) == "grip"
	_left_nodes.clear()
	_right_nodes.clear()
	_pair_rest.clear()
	if _dual:
		for c: Node in gun.get_children():
			var n := c as Node3D
			_pair_rest[n] = n.transform
			if n.position.x < -0.02:
				_left_nodes.append(n)
			elif n.position.x > 0.02 and n != eject_at:
				_right_nodes.append(n)

func _at(name: String, fallback: Vector3) -> Vector3:
	var n: Node3D = gun.find_child(name, true, false)
	return GunModels._to_root(n, gun).origin if n else fallback

func _mag_grab() -> Vector3: # where a hand takes the magazine: its far end
	var n := nodes.get("mag") as MeshInstance3D
	if n == null:
		return Vector3(0.0, -0.05, 0.02)
	var b: AABB = GunModels._to_root(n, gun) * n.mesh.get_aabb()
	return Vector3(b.get_center().x, b.position.y + minf(0.05, b.size.y * 0.4) + 0.02, b.get_center().z)

func places() -> Dictionary:
	var grip: Vector3 = _at("hand_r", Vector3.ZERO)
	var barrel_y: float = muzzles[0].position.y if not muzzles.is_empty() else 0.09
	return {
		"fore": _at("hand_l", Vector3(0.0, 0.03, -0.25)), "grip": grip, "mag": _mag_hold,
		"bolt": (rest["bolt"] as Transform3D).origin + Vector3(0.045, 0.0, 0.0) if rest.has("bolt") else Vector3(0.0, barrel_y + 0.02, 0.0),
		"slide": Vector3(0.0, barrel_y, 0.03), "pump": _at("hand_l", (rest["pump"] as Transform3D).origin if rest.has("pump") else Vector3(0.0, 0.03, -0.3)),
		"breech": Vector3(0.0, barrel_y, -0.02), "port": Vector3(0.0, 0.03, -0.11), "belt": Vector3(-0.05, barrel_y, -0.1),
		"cylinder": (rest["cylinder"] as Transform3D).origin if rest.has("cylinder") else Vector3(0.0, 0.06, -0.09),
	}

func muzzle(shots: int) -> Node3D:
	return muzzles[shots % muzzles.size()] if not muzzles.is_empty() else null

func shot(lock: bool) -> void:
	_since[_shots % 2 if _dual else 0] = 0.0
	_shots += 1
	_hammer_t = 0.0
	if nodes.has("cylinder"):
		_step += 1.0
	_spin_v = maxf(_spin_v, 34.0)
	locked = lock

func step_barrels() -> void:
	_step += 1.0

## Right side (1) or left side (-1) of a pair kicks on its own.
func side_offset(side: float) -> Vector3:
	if not _dual:
		return Vector3.ZERO
	return Vector3(0.0, 0.012, 0.045) * GunMotion.snap(_since[0 if side > 0.0 else 1] / 0.16)

func fore_offset() -> Vector3: # a hand on the pump goes with it
	return Vector3.ZERO

func show_left(on: bool) -> void:
	if _dual:
		for n: Node3D in _left_nodes:
			n.visible = on

func mag_state(s: int) -> void:
	carry_mag(Transform3D.IDENTITY, s)

func carry_mag(hand: Transform3D, state: int) -> void:
	var n: Node3D = nodes.get("mag")
	if n == null:
		return
	n.visible = state != GunAnim.MAG_GONE
	var r: Transform3D = rest["mag"]
	match state:
		GunAnim.MAG_HAND:
			_fall_t = 0.0
			n.transform = hand * Transform3D(Basis.IDENTITY, -_mag_hold) * r
		GunAnim.MAG_FALL:
			n.visible = _fall_t < 0.35
			n.transform = Transform3D(Basis(Vector3.RIGHT, _fall_t * 2.5), Vector3(0.0, -4.5 * _fall_t * _fall_t - 0.25 * _fall_t, 0.12 * _fall_t)) * r
		_:
			_fall_t = 0.0
			n.transform = r

func move(dt: float, run: GunAnim, t: float, w: Weapons, _since_shot: float) -> void:
	for i: int in 2:
		_since[i] += dt
	_hammer_t += dt
	_fall_t += dt
	var table: Dictionary = feel["parts"]
	var fire: Dictionary = feel["fire"]
	if _dual:
		_move_pair()
	for name: String in nodes:
		if name == "mag":
			continue
		var n: Node3D = nodes[name]
		var row: Dictionary = table.get(name.trim_suffix("_l"), {})
		var k: float = run.part(name, t) if run else 0.0
		var turn: float = k
		if run and run.parts.has(name + "_turn"):
			turn = run.part(name + "_turn", t)
		elif name == "bolt" and row.has("turn"):
			turn = 0.0
		if fire.has(name):
			k = maxf(k, GunMotion.snap(_since[0] / float(fire[name])))
		if name == "slide" and locked:
			k = 1.0
		match name:
			"trigger", "trigger_l":
				k = 1.0 if w.held and w.ammo["mag"] > 0 else 0.0
				turn = k
			"hammer", "lever":
				k = 0.0
				turn = _hammer()
				if row.is_empty():
					row = {"turn": [-32, 0, 0]}
			"spin":
				_turn_barrels(dt, n, w)
				continue
			"cylinder":
				_turn_cylinder(dt, n, row, k, run, t)
				continue
		var r: Transform3D = rest[name]
		if _dual:
			r = n.transform
		var out := Transform3D(Basis.from_euler(GunFeel.rad3(row.get("turn")) * turn), GunFeel.v3(row.get("move")) * k)
		n.transform = r * out
	if run and run.parts.has("print"): # printed from the grip forward
		var gone: float = run.part("print", t)
		gun.visible = gone < 0.98 and (gone < 0.02 or sin(t * 160.0) > -0.6)
		gun.scale = Vector3(1.0, 1.0, maxf(0.02, 1.0 - gone))
	elif not gun.visible or gun.scale != Vector3.ONE:
		gun.visible = true
		gun.scale = Vector3.ONE

func _hammer() -> float: # falls with the shot, the thumb brings it back
	if _hammer_t < 0.03:
		return 1.0 - _hammer_t / 0.03
	return GunMotion.gate(_hammer_t, 0.13, 0.28)

func _turn_barrels(dt: float, n: Node3D, w: Weapons) -> void:
	if feel.get("class", "") == "minigun":
		_spin_v = move_toward(_spin_v, 34.0 if w.held and not w.reloading and w.ammo["mag"] > 0 else 0.0, dt * (90.0 if w.held else 26.0))
		_spin += _spin_v * dt
	else:
		_step_now = lerpf(_step_now, _step, 1.0 - exp(-dt * 19.0))
		_spin = _step_now * TAU / 6.0
	n.transform = (rest["spin"] as Transform3D) * Transform3D(Basis(Vector3.BACK, fmod(_spin, TAU)), Vector3.ZERO)

func _turn_cylinder(dt: float, n: Node3D, row: Dictionary, k: float, run: GunAnim, t: float) -> void:
	_step_now = lerpf(_step_now, _step, 1.0 - exp(-dt * 24.0)) if _hammer_t > 0.13 else _step_now
	var spin: float = run.part("cylinder_spin", t) * TAU if run else 0.0
	n.transform = (rest["cylinder"] as Transform3D) * Transform3D(Basis(Vector3.BACK, fmod(_step_now * TAU / 6.0 + spin, TAU)), GunFeel.v3(row.get("move")) * k)

func _move_pair() -> void:
	for side: float in [1.0, -1.0]:
		var off: Vector3 = side_offset(side)
		var k: float = GunMotion.snap(_since[0 if side > 0.0 else 1] / 0.16)
		var tilt := Transform3D(Basis(Vector3.RIGHT, 0.13 * k), off)
		for n: Node3D in (_right_nodes if side > 0.0 else _left_nodes):
			var pivot := Transform3D(Basis.IDENTITY, Vector3(0.18 * side, 0.0, 0.0))
			n.transform = pivot * tilt * pivot.affine_inverse() * (_pair_rest[n] as Transform3D)
			var low: String = String(n.name).to_lower()
			if low.begins_with("slide"):
				n.transform = n.transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.045 * maxf(k, 1.0 if locked else 0.0)))
