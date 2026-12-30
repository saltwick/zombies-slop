class_name KnifeHand
extends RefCounted
## The rules of the knife: V slashes with any gun in hand, slot 4 takes it out (left light, right heavy, inspect shows off).
## Messages: knife{on} knife{look} melee{ids, heavy?}. A light slash hits at once, a heavy one 0.23 s after the click.

const STRIKE := 0.23
const RARE_LOOK := 0.12
const LEAP := 0.11                 # seconds a leap takes: a push, not a teleport
const NOSE := 1.25                 # it stops this far in front of them

var w: Weapons
var ctx
var view: KnifeView
var out: bool = false
var slash: float = 0.0             # V slash: nothing else goes until it is over
var heavy_click: float = 0.0
var _id: String = "bowie"
var _cd: float = 0.0
var _quick: float = 0.0            # V slash on screen
var _strike: float = -1.0
var _leap_t: float = -1.0
var _leap: Vector3                 # metres a second

func setup(weapons: Weapons) -> void:
	w = weapons
	ctx = w.ctx
	view = KnifeView.new()
	ctx.camera.add_child(view)
	view.setup(ctx)

func set_model(id: String) -> void:
	if Data.row("knives", id).is_empty():
		id = "bowie"
	if _id == id:
		return
	_id = id
	if out:
		view.play(_id, "draw")
		w.sound("knifeDraw")

func reset() -> void:
	out = false
	slash = 0.0
	heavy_click = 0.0
	_cd = 0.0
	_quick = 0.0
	_strike = -1.0
	_leap_t = -1.0

func adopt() -> void:
	out = true
	view.play(_id, "draw")

func covers_gun() -> bool:
	return _quick > 0.0 and not _bash()

func _bash() -> bool: # the gun itself does the hitting (bin lid)
	return not out and w.kind() != null and w.kind().bashes()

func take_out() -> void:
	if out:
		return
	out = true
	_quick = 0.0
	w._stop_reload()
	w._release()
	_cd = maxf(_cd, 0.28)
	ctx.send({"t": "knife", "on": true})
	view.play(_id, "draw")
	w.sound("knifeDraw")

func put_away() -> void:
	if not out:
		return
	out = false
	_strike = -1.0
	view.cancel_inspect()
	w._release()
	w.cd = maxf(w.cd, 0.17)
	w.view.redraw()
	ctx.send({"t": "knife", "on": false})

func show_off() -> void:
	if view.busy:
		return
	view.play(_id, "inspect", false, KnifeView.table("rare_" + _id) != null and randf() < RARE_LOOK)
	ctx.send({"t": "knife", "look": true})

func stop_inspect() -> void:
	view.cancel_inspect()

func quick_slash() -> void:
	if _cd <= 0.0:
		_swing(false)

func _swing(heavy: bool) -> void:
	var k: Dictionary = Data.row("knives", _id)
	var pace: float = float(k["cooldown"]) / maxf(0.1, _stat("melee_rate", 1.0))
	_cd = pace * (float(Data.row("combat", "stab")["cooldown"]) if heavy else 1.0)
	w._stop_reload()
	w.view.end_reload()
	w.clicked = 0.0
	heavy_click = 0.0
	if not out:
		slash = pace
		_quick = minf(slash, 0.4)
	view.play(_id, "stab" if heavy else "slash", not out)
	w.sound("knifeStab" if heavy else "melee", {"rate": 1.0 if heavy else 1.57 - pace + randf() * 0.06})
	var jumps: bool = _leap_at(k)
	if heavy:
		_strike = STRIKE
	elif not jumps: # else it cuts where it lands
		_cut(false)

## The fork: somebody just out of reach under the crosshair is worth a leap.
func _leap_at(k: Dictionary) -> bool:
	var most: float = float(k.get("lunge", 0.0))
	if most <= 0.0 or ctx.player == null:
		return false
	var reach_: float = _stat("melee_range", float(k["range"]))
	var foe: ZView = w.hits.pick(w.eye(), w.aim(), reach_ + most, 0.25)
	if foe == null:
		return false
	var way: Vector3 = foe.pos - ctx.player.pos
	var climb: float = absf(way.y)
	way.y = 0.0
	var far: float = way.length()
	if climb > 1.2 or far < reach_ - 0.3:
		return false
	_leap = way / far * minf(most, far - NOSE) / LEAP
	_leap_t = LEAP
	return true

## Swept in small steps: a thin corner must not let me through, and nobody leaps off a balcony.
func _fly(dt: float) -> void:
	var left: float = minf(dt, _leap_t)
	_leap_t -= dt
	while left > 0.0:
		var step: float = minf(left, 0.01)
		left -= step
		var next: Vector3 = ctx.player.pos + _leap * step
		if ctx.grid and (ctx.grid.blocked(next, 0.4, 1.8, 0.1) or absf(ctx.grid.floor_at(next) - ctx.grid.floor_at(ctx.player.pos)) > 0.6):
			_leap_t = 0.0
			break
		ctx.player.pos = next
	if _leap_t <= 0.0:
		_leap_t = -1.0
		if _strike < 0.0:
			_cut(false)

func _stat(stat: String, base: float) -> float:
	return ctx.stats.value(stat, base) if ctx.stats else base

func _cut(heavy: bool) -> void:
	var o: Vector3 = w.eye()
	var d: Vector3 = w.aim()
	var k: Dictionary = Data.row("knives", _id)
	var far: float = _stat("melee_range", float(k["range"]))
	var hits: Array[Dictionary] = w.hits.reach(o, d, far, int(k.get("most", Data.row("combat", "melee")["most"])), float(k.get("arc", Data.row("combat", "melee")["arc"])))
	var ids: Array = hits.map(func(h: Dictionary) -> int: return h["id"])
	ctx.send({"t": "melee", "ids": ids, "heavy": true} if heavy else {"t": "melee", "ids": ids})
	if not hits.is_empty():
		w.hitmarker(heavy)
		view.impact("body", func() -> void:
			for h: Dictionary in hits:
				w.fx("blood", [h["at"], d, 17 if heavy else 9])
			w.sound("headshot" if heavy else "hit", {"rate": 0.84 if heavy else 1.05}))
		return
	var dist: float = w.hits.wall(o, d, far)
	if dist >= far:
		view.impact("miss")
		return
	var at: Vector3 = o + d * maxf(0.0, dist - 0.055)
	view.impact("wall", func() -> void:
		w.fx("burst", [at, Color("ffb85e"), 14 if heavy else 8])
		w.sound("knifeFlick", {"rate": 0.64 if heavy else 0.82, "vol": 0.92})
		w.sound("knifeDraw", {"rate": 1.6, "vol": 0.43}))

func update(dt: float, visible: bool, ok: bool) -> void:
	_cd = maxf(0.0, _cd - dt)
	heavy_click = maxf(0.0, heavy_click - dt)
	slash = maxf(0.0, slash - dt)
	if _quick > 0.0:
		_quick = maxf(0.0, _quick - dt)
		if _quick == 0.0 and not _bash():
			w.view.redraw()
	if _leap_t >= 0.0:
		if ok:
			_fly(dt)
		else:
			_leap_t = -1.0
	if _strike >= 0.0:
		_strike -= dt
		if _strike <= 0.0:
			_strike = -1.0
			if ok:
				_cut(true)
	view.update(dt, _id, visible and (out or covers_gun()) and w.throw_t <= 0.1)
	if ok and out and _cd <= 0.0 and w.throw_t <= 0.0:
		if heavy_click > 0.0 or w.right:
			_swing(true)
		elif w.clicked > 0.0 or w.held:
			_swing(false)
