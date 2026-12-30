extends WeaponShooter
## Things that take their time to arrive. `seek` in the table adds the lock and holding fire to load up to `charge` rockets.

var _candidate: int = -1
var _locked: int = -1
var _tracking: float = 0.0
var _loaded: int = 0
var _charge_t: float = 0.0
var _count: int = 1

func pellet(s: WeaponSlot, o: Vector3, d: Vector3, angle: float) -> void:
	w.shots.launch(s.id, o, d, true, _locked, angle, s.speed_mul)

func frame(dt: float, s: WeaponSlot) -> void:
	if not s.def.get("seek", false) or s.mag <= 0:
		_forget()
		super(dt, s)
		return
	_lock(dt, s)
	if w.cd > 0.0 or (_loaded == 0 and w.clicked <= 0.0 and not w.held):
		return
	_charge_t -= dt
	if _loaded == 0 or (w.held and _charge_t <= 0.0):
		_loaded += 1
		_charge_t = 0.15
		w.clicked = 0.0
		w.view.turn_barrels()
		w.sound("empty", {"rate": 1.0 + 0.2 * _loaded, "vol": 0.62})
	if not w.held or _loaded >= mini(s.mag, int(s.def.get("charge", 3))):
		fire(s, _loaded)
		_loaded = 0

func _lock(dt: float, s: WeaponSlot) -> void:
	var z: ZView = w.hits.pick(w.eye(), w.aim(), float(s.def["range"]), cos(float(s.def.get("lockAngle", s.def.get("lock_angle", 0.16)))))
	var id: int = z.id if z else -1
	if id != _candidate:
		_candidate = id
		_tracking = 0.0
		_locked = -1
	if z == null:
		return
	_tracking += dt
	if _tracking >= float(s.def.get("lockTime", s.def.get("lock_time", 0.15))) and _locked < 0:
		_locked = id
		w.sound("lock")
	w.overlay.mark(HitTest.center(z, w.eye()), "lock" if _locked >= 0 else "seek")

func charge() -> int:
	return _loaded

func idle() -> void:
	_forget()

func _forget() -> void:
	_loaded = 0
	_tracking = 0.0
	_locked = -1
	_candidate = -1
