class_name WeaponShooter
extends WeaponKind
## Shared by everything with a barrel: directions, the message, cost, recoil and noise. What one pellet does is up to hitscan.gd and projectile.gd.

const TRACER := Color("ffd789")
const TRACER_PACKED := Color("dc78ff")
const TRACER_GOLD := Color("ffdc25")

var _dirs: Array[Vector3] = []

func fire(s: WeaponSlot, count: int = 1) -> void:
	var o: Vector3 = w.eye()
	var view: Basis = ctx.camera.global_basis.orthonormalized()
	var seek: bool = bool(s.def.get("seek", false))
	var spread: float = w.spread_now()
	var n: int = s.pellets if s.pellets > 1 else count
	_dirs.clear()
	begin(s, o, -view.z, spread)
	for i: int in n:
		var a: float = i * TAU / count if seek else randf() * TAU
		var r: float = (0.088 if count > 1 else 0.0) if seek else spread * sqrt(randf())
		var d: Vector3 = (view * Vector3(cos(a) * r, sin(a) * r, -1.0)).normalized()
		if s.homing > 0.0 and not seek:
			d = _bend(s, o, d)
		_dirs.append(d)
		pellet(s, o, d, a)
	ctx.send({"t": "fire", "w": s.id, "o": o, "d": _dirs.duplicate()})
	finish(s, o)
	s.mag -= count
	w.after_shot(s)

## Magnetic bullets: the shot bends to somebody close to its line.
func _bend(s: WeaponSlot, o: Vector3, d: Vector3) -> Vector3:
	var z: ZView = w.hits.pick(o, d, float(s.def["range"]), cos(s.homing))
	return (HitTest.center(z, o) - o).normalized() if z else d

func begin(_s: WeaponSlot, _o: Vector3, _d: Vector3, _spread: float) -> void:
	pass

func pellet(_s: WeaponSlot, _o: Vector3, _d: Vector3, _angle: float) -> void:
	pass

func finish(_s: WeaponSlot, _o: Vector3) -> void:
	pass

static func tracer_color(id: String, pap: bool, el: String = "") -> Color:
	if id == "golden":
		return TRACER_GOLD
	if pap and GunLook.ELEMENTS.has(el):
		return GunLook.ELEMENTS[el][0]
	return TRACER_PACKED if pap else TRACER
