extends WeaponKind
## The hidden blade. On the ground a stab; in the air (or right after a Blip) it dives at whoever is under the crosshair, and that is that.

const STAB_TIME := 0.37
var _stab: float = 0.0

func uses_ads() -> bool:
	return false

func reloads() -> bool:
	return false

func stab_left() -> float:
	return _stab / STAB_TIME

func tick(dt: float) -> void:
	_stab = maxf(0.0, _stab - dt)

func frame(_dt: float, s: WeaponSlot) -> void:
	var air: bool = not ctx.player.on_ground or w.blip_t > 0.0
	var target: ZView = w.hits.pick(w.eye(), w.aim(), float(s.def.get("lunge", 7.0)) if air else float(s.def["range"]), 0.51 if air else 0.31)
	if air and target:
		w.overlay.mark(HitTest.center(target, w.eye()), "blade")
	if w.clicked > 0.0 and w.cd <= 0.0:
		_attack(s, target, air)

func _attack(s: WeaponSlot, target: ZView, air: bool) -> void:
	w.clicked = 0.0
	w.cd = s.gap
	_stab = STAB_TIME
	w.view.blade_dir = 1.0 if air else (-1.0 if w.view.blade_dir > 0.0 else 1.0)
	var ids: Array[int] = []
	if target:
		ids.append(target.id)
		if not air: # a stab sweeps through whoever stands next to them, sim/combat.gd takes three
			for hit: Dictionary in w.hits.reach(w.eye(), w.aim(), float(s.def["range"])):
				if ids.size() < 3 and not ids.has(hit["id"]):
					ids.append(hit["id"])
					w.fx("blood", [hit["at"], w.aim(), 5])
	ctx.send({"t": "blade", "ids": ids, "air": air})
	w.sound("blade", {"rate": 0.76 if air else 1.0})
	if target == null:
		return
	w.fx("blood", [HitTest.center(target, w.eye()), w.aim(), 23 if air else 8])
	w.hitmarker(air)
	if air:
		_dive(s, target)

func _dive(s: WeaponSlot, target: ZView) -> void:
	var p = ctx.player
	var start: Vector3 = p.pos
	var way: Vector3 = target.pos - start
	var length: float = way.length()
	if length > 0.001:
		way /= length
	var at: Vector3 = start
	var t: float = 0.1
	while t < minf(float(s.def.get("lunge", 7.0)), length - 0.62): # sweep the body, a thin corner must not let it through
		var next: Vector3 = start + way * t
		if ctx.grid and ctx.grid.blocked(next, 0.4, 1.8, 0.1):
			break
		at = next
		t += 0.1
	w.move_player(at, Vector3(0.0, 5.5, 0.0))
	w.shake(0.39)
	w.overlay.assassinate()
