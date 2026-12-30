extends WeaponKind
## Violet Behaviour. Hold to pour. Ten fuel a second, the server hears my aim as often; client/toys/flame.gd draws the fire for everybody.

var on: bool = false               # pouring in this very moment
var _warm: float = 0.0
var _asked: bool = false

func uses_ads() -> bool:
	return false

func reset() -> void:
	on = false
	_warm = 0.0

func frame(dt: float, s: WeaponSlot) -> void:
	_asked = false
	if w.wants_shot(s) and s.mag > 0:
		fire(s)
	elif not w.held or s.mag <= 0:
		if on:
			_stop()
		super(dt, s)

func fire(s: WeaponSlot, _count: int = 1) -> void:
	on = true
	s.mag -= 1
	s.shots += 1
	w.clicked = 0.0
	w.cd += s.gap
	var d: Vector3 = w.aim()
	ctx.send({"t": "flame", "d": d})
	ctx.emit("flame_local", {"pid": ctx.my_id, "pap": s.pap, "d": d})
	w.fired.emit(s)
	if s.mag <= 0:
		_stop()

func _stop() -> void:
	on = false
	ctx.emit("flame_stop", {"pid": ctx.my_id})

func idle() -> void:
	if on:
		_stop()

func tick(dt: float) -> void:
	_warm = lerpf(_warm, 1.0 if on else 0.0, 1.0 - exp(-dt * 9.0))

## Leans back against the pressure and shivers.
func pose(v: Viewmodel, _dt: float) -> void:
	v.rig.position += Vector3(0.07, -0.14, 0.02) # the lantern is a tall fellow, keep him out of the picture
	v.rig.position += Vector3(randf_range(-0.0016, 0.0016), randf_range(-0.0016, 0.0016), 0.028) * _warm
	v.rig.rotation.x += 0.025 * _warm
