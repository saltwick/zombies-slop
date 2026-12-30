extends WeaponKind
## Bin Lid of Justice. Click throws it, a second click (or reload) calls it home, right button holds it up: melee hits from the front are cut.
## V with the lid on your arm bashes with the lid instead of the knife, same rules as any slash. The flight itself: client/toys/lid.gd.
## The face is painted, but it has opinions: it winces at every hit it takes and grins when it comes home.

const CALL_COOL := 0.22
const SIZE := 0.68                 # in my own hands: the real one would hide half the street
const FACES := {"ouch": "lidface_ouch", "yell": "lidface_yell", "smug": "lidface_smug"}

var out: bool = false
var _n: int = 0
var _cool: float = 0.0
var _up: float = 0.0               # 1 = held up
var _want: bool = false
var _ouch: float = 0.0
var _grin: float = 0.0
var _bash: float = 0.0
var _was_slash: float = 0.0
var _out_t: float = 0.0
var _faces: Dictionary = {}
var _gun: Node3D = null

func setup(weapons: Weapons) -> void:
	super(weapons)
	ctx.on("lid_state", _on_state)
	ctx.on("lid_block", func(e: Dictionary) -> void:
		if int(e["pid"]) == ctx.my_id:
			_ouch = 0.55)

func uses_ads() -> bool:
	return false

func reloads() -> bool:
	return false

func reset() -> void:
	out = false
	_want = false
	_cool = 0.0
	_ouch = 0.0
	_grin = 0.0
	_bash = 0.0

func blocking() -> bool:
	return _want and not out

func bashes() -> bool:
	return not out

func _on_state(e: Dictionary) -> void:
	out = bool(e["out"])
	_out_t = 0.0
	if not out:
		_grin = 0.6 if bool(e["caught"]) else 0.0
		w.view.redraw()

func frame(_dt: float, s: WeaponSlot) -> void:
	_want = w.right and not out
	if w.clicked <= 0.0 or _cool > 0.0:
		return
	w.clicked = 0.0
	if out:
		_call_back()
	else:
		_throw(s)

func reload(_s: WeaponSlot) -> bool:
	if out and _cool <= 0.0:
		_call_back()
	return true

func _call_back() -> void:
	_cool = CALL_COOL
	ctx.send({"t": "shield", "a": "back"})
	w.sound("shieldThrow", {"rate": 1.5, "vol": 0.4})

func _throw(s: WeaponSlot) -> void:
	_cool = CALL_COOL
	_n = (_n + 1) & 1023
	var o: Vector3 = w.hand_point(Vector3(0.16, -0.14, -0.35))
	var far: float = w.hits.wall(w.eye(), w.aim(), 40.0)
	var z: ZView = w.hits.pick(w.eye(), w.aim(), 40.0, cos(0.05))
	var goal: Vector3 = HitTest.center(z, w.eye()) if z else w.eye() + w.aim() * far # leaves the hand, goes where I look
	var d: Vector3 = (goal - o).normalized()
	_want = false
	_out_t = 0.0
	out = true
	w.kick(0.7)
	w.shake(0.12)
	w.sound("shieldThrow")
	ctx.send({"t": "shield", "a": "throw", "n": _n, "o": o, "d": d})
	ctx.emit("lid_throw", {"n": _n, "o": o, "d": d, "pap": s.pap})
	w.fired.emit(s)

func idle() -> void:
	_want = false

func tick(dt: float) -> void:
	_cool = maxf(0.0, _cool - dt)
	_ouch = maxf(0.0, _ouch - dt)
	_grin = maxf(0.0, _grin - dt)
	_up = lerpf(_up, 1.0 if _want and not out else 0.0, 1.0 - exp(-dt * 16.0))
	if w.knife.slash > _was_slash and w.kind() == self:
		_bash = 1.0
		if not w.hits.reach(w.eye(), w.aim(), 2.6).is_empty():
			w.sound("shieldPing", {"rate": 0.62, "vol": 0.9})
			w.shake(0.2)
	_was_slash = w.knife.slash
	_bash = maxf(0.0, _bash - dt / 0.36)
	if out:
		_out_t += dt
		if _out_t > 14.0: # nobody ever brought it back
			out = false

## Hip: leaning on the forearm. Up: square in front of the chest with the crosshair free above the rim. Bash: a push from the shoulder.
func pose(v: Viewmodel, dt: float) -> void:
	if v.gun == null:
		return
	if v.gun != _gun:
		_gun = v.gun
		_dress(v)
	v.gun.visible = not out
	v.hand_r.set_pose("open" if out else "grip")
	# the face is on my side too: a lid this proud wants both of us to see it
	var hip := Transform3D(Basis.from_euler(Vector3(0.08, -1.12, 0.14)).scaled(Vector3.ONE * SIZE), Vector3(0.37, -0.3, -0.6))
	var hurt: float = _ouch / 0.55
	var guard := Transform3D(Basis.from_euler(Vector3(-0.1, -1.5, 0.05 * sin(_ouch * 40.0))).scaled(Vector3.ONE * SIZE), Vector3(-0.02, -0.275 - 0.03 * hurt, -0.62 + 0.09 * hurt))
	var push: float = sin((1.0 - _bash) * PI) if _bash > 0.0 else 0.0
	var hit := Transform3D(Basis.from_euler(Vector3(-0.1, -1.45, 0.1)).scaled(Vector3.ONE * SIZE), Vector3(0.0, -0.16, -0.98))
	var p: Transform3D = hip.interpolate_with(guard, _up).interpolate_with(hit, push)
	var base: Transform3D = v.rig.transform
	var rest := Transform3D(Basis.from_euler(GunFeel.rad3(v.feel["hip_rot"])), GunFeel.v3(v.feel["hip"]))
	v.rig.transform = (base * rest.affine_inverse()) * p # keeps bob, sway and draw of the shared code
	if _ouch > 0.0:
		v.rig.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * 0.01 * _ouch
	var face: String = "ouch" if _ouch > 0.0 else ("yell" if _up > 0.5 or _bash > 0.0 else ("smug" if _grin > 0.0 else ""))
	for id: String in _faces:
		(_faces[id] as Node3D).visible = id == face and not out
	if out: # an empty hand that waits for it
		v.hand_r.transform = v.rig.transform.affine_inverse() * Transform3D(Basis.from_euler(Vector3(0.5, 0.15, -0.5)), Vector3(0.24, -0.27 + 0.01 * sin(ctx.time * 3.0), -0.44))
		v.hand_r.aim(v.rig.transform.affine_inverse() * Viewmodel.ELBOW_R, 1.0)

func _dress(v: Viewmodel) -> void:
	_faces.clear()
	for id: String in FACES:
		var n: Node3D = ToyModels.make(FACES[id])
		GunLook.dress(n, {}, true)
		n.rotation.y = PI * 0.5 # built towards +Z, the lid looks along +X
		n.position.y = -0.19
		n.visible = false
		v.gun.add_child(n)
		_faces[id] = n
	GunLook.set_view(float(v.feel["view_fov"]))
