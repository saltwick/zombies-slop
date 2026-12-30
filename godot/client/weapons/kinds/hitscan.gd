extends WeaponShooter
## Bullets: they are where they are going. Tells the server who was hit, shows blood and tracers at once.

var _hits: Array = []              # [[zombie id, head 0/1], ...] of this shot
var _ducks: Dictionary = {}
var _head: bool = false
var _muzzle: Vector3
var _rays: int = 0

func begin(s: WeaponSlot, o: Vector3, d: Vector3, spread: float) -> void:
	_hits = []
	_ducks.clear()
	_head = false
	_rays = 0
	_muzzle = w.view.muzzle_world()
	w.hits.gather(o, d, float(s.def["range"]), spread * 1.05 + s.homing, s.bullet_size)

func pellet(s: WeaponSlot, o: Vector3, d: Vector3, _angle: float) -> void:
	var reach: float = float(s.def["range"])
	var dist: float = w.hits.wall(o, d, reach)
	w.ducks_on(o, d, dist, _ducks)
	var found: Array[Dictionary] = w.hits.along(o, d, dist, s.bullet_size)
	var n: int = mini(found.size(), s.pierce)
	for i: int in n:
		var hit: Dictionary = found[i]
		_hits.append([hit["id"], int(hit["head"]), _rays])
		_head = _head or hit["head"]
		w.fx("blood", [o + d * float(hit["dist"]), d, 7 if hit["head"] else 4])
	_rays += 1
	if n == s.pierce:
		dist = found[n - 1]["dist"]
	var end: Vector3 = o + d * dist
	w.fx("tracer", [o + d * minf(4.0, dist) if w.scoped else _muzzle, end, tracer_color(s.id, s.pap, str(s.inst.get("el", "")))])
	if s.id == "golden":
		w.fx("beam", [_muzzle, end, Color("ffb717"), 0.13])
	if n == 0 and dist < reach:
		if _rays <= 4: # a shotgun does not need twelve of them
			w.fx("impact", [end, w.wall_normal(o, d, reach)])
		w.fx("decal", [end, w.wall_normal(o, d, reach), "bullet"])

func finish(s: WeaponSlot, _o: Vector3) -> void:
	if not _hits.is_empty():
		var m := {"t": "hit", "w": s.id, "h": _hits}
		if s.mag <= 1: # some mods love the last round
			m["last"] = true
		ctx.send(m)
		w.hitmarker(_head)
		w.sound("headshot" if _head else "hit")
	for id: Variant in _ducks:
		ctx.send({"t": "duck", "id": id})

## Disposable guns: reloading throws what is left of it. The fuller, the bigger the bang.
func reload(s: WeaponSlot) -> bool:
	if not s.def.has("toss"):
		return false
	var n: int = s.mag
	s.mag = 0
	w.begin_reload(s.reload_time)
	var o: Vector3 = w.hand_point(Vector3(0.16, -0.1, -0.3))
	var d: Vector3 = (w.aim() + Vector3(0.0, 0.1, 0.0)).normalized()
	ctx.send({"t": "nade", "w": s.id, "o": o, "d": d})
	w.shots.launch(s.id, o, d, true).n = n
	w.kick(0.5)
	w.sound("yeetThrow", {"rate": clampf(float(s.def.get("reload", 1.0)) / s.reload_time, 0.7, 1.6)})
	return true
