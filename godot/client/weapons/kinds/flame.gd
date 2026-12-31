extends WeaponKind
## Violet Behaviour and Ice Cold Take. Hold to pour. Ten fuel a second, the server hears my aim as often; client/toys/flame.gd draws the fire for everybody.

var on: bool = false               # pouring in this very moment
var _warm: float = 0.0
var _stream: String = ""

func uses_ads() -> bool:
	return false

func reset() -> void:
	on = false
	_warm = 0.0

func frame(dt: float, s: WeaponSlot) -> void:
	if on and _stream != s.id:
		_stop()
	if w.wants_shot(s) and s.mag > 0:
		fire(s)
	elif not w.held or s.mag <= 0:
		if on:
			_stop()
		super(dt, s)

func fire(s: WeaponSlot, _count: int = 1) -> void:
	_stream = s.id
	on = true
	s.mag -= 1
	s.shots += 1
	w.clicked = 0.0
	w.cd += s.gap
	var d: Vector3 = w.aim()
	ctx.send({"t": "flame", "w": s.id, "d": d})
	if s.def.has("ray"):
		ctx.emit("cold_local", {"pid": ctx.my_id, "pap": s.pap, "d": d, "reach": s.stats.value("blast_radius", float(s.def["range"]), s.tags)})
	else:
		ctx.emit("flame_local", {"pid": ctx.my_id, "pap": s.pap, "d": d})
	w.fired.emit(s)
	if s.mag <= 0:
		_stop()

func _stop() -> void:
	on = false
	ctx.emit("cold_stop" if _stream == "freezer" else "flame_stop", {"pid": ctx.my_id})

func idle() -> void:
	if on:
		_stop()

func tick(dt: float) -> void:
	_warm = lerpf(_warm, 1.0 if on else 0.0, 1.0 - exp(-dt * 9.0))

## Leans back against the pressure and shivers.
func pose(v: Viewmodel, _dt: float) -> void:
	if w.current == "violet":
		v.rig.position += Vector3(0.07, -0.14, 0.02) # the lantern is a tall fellow, keep him out of the picture
	else:
		v.rig.position += Vector3(0.045, -0.055, 0.0) * _warm
	v.rig.position += Vector3(randf_range(-0.0016, 0.0016), randf_range(-0.0016, 0.0016), 0.028) * _warm
	v.rig.rotation.x += 0.025 * _warm
