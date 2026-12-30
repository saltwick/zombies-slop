class_name PlayPilot
extends Node
## The autopilot's body: aims with the mouse, shoots, reloads, knifes, throws, casts, Blips, walks and kites. Goals come from the scenario (tests/scenarios/play_auto.gd).
## Reads ctx like a person reads the screen; everything it does goes through PlayKeys.

var ctx: Ctx
var keys: PlayKeys
var way: PlayWay
var log_: PlayWatch

var goal: int = -1                    # node to walk to, -1 = nowhere
var face: Vector3 = Vector3.INF       # look here instead of at zombies
var fight: bool = true
var passive: bool = false             # stand and take it
var toys: bool = true                 # grenades, Blip, spells
var hold_ground: bool = false         # do not run from zombies
var flee: float = 5.5

var foe: ZView
var near: float = INF
var crowd: int = 0

var _scan_t: float = 0.0
var _path: PackedVector3Array = []
var _path_t: float = 0.0
var _path_goal: int = -2
var _run_to: int = -1
var _run_t: float = 0.0
var _fire_t: float = 0.0
var _knife_t: float = 0.0
var _nade_t: float = 8.0
var _blip_t: float = 4.0
var _cast_t: float = 3.0
var _busy: bool = false               # a held key that must not be disturbed
var _still_t: float = 0.0
var _still_at: Vector3
var _dodge_t: float = 0.0
var _dodge: Vector2
var _keep: Vector3
var _roam_t: float = 0.0
var kills_by: Dictionary[String, int] = {}

func start(c: Ctx, k: PlayKeys, w: PlayWatch) -> void:
	ctx = c
	keys = k
	log_ = w
	way = PlayWay.new(ctx.grid)
	_still_at = ctx.player.pos
	ctx.on("landed", func(e: Dictionary) -> void:
		if float(e.get("height", 0.0)) > 6.0:
			log_.log_line("fell %.1f m" % float(e["height"])))

func at_goal() -> bool:
	return goal >= 0 and _flat(way.grid.node_center(goal) - ctx.player.pos) < 0.7 and absf(way.grid.node_center(goal).y - ctx.player.pos.y) < 1.2

static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()

func _process(dt: float) -> void:
	if ctx == null or ctx.me.is_empty():
		return
	if way.refresh():
		log_.mute = maxi(log_.mute, 3)
	if not ctx.playing() or ctx.player.dead or ctx.menu_open():
		_stop()
		return
	_scan(dt)
	if passive:
		_stop()
		return
	_aim(dt)
	_shoot(dt)
	if ctx.player.down or ctx.player.seated:
		_walk(Vector3.ZERO)
		return
	_move(dt)
	if toys:
		_play(dt)

func _stop() -> void:
	_walk(Vector3.ZERO)
	keys.put("fire", false)
	keys.put("ads", false)
	_still_t = 0.0

# ---- eyes ----
func _scan(dt: float) -> void:
	_scan_t -= dt
	if _scan_t > 0.0:
		return
	_scan_t = 0.12
	var eye: Vector3 = ctx.player.eye_pos()
	var list: Array[ZView] = []
	near = INF
	crowd = 0
	for z: ZView in ctx.zombies.values():
		if z.state == E.ZS.DEAD:
			continue
		var d: float = z.pos.distance_to(ctx.player.pos)
		if d < 45.0:
			list.append(z)
			crowd += int(d < 13.0)
	list.sort_custom(func(a: ZView, b: ZView) -> bool: return a.pos.distance_squared_to(eye) < b.pos.distance_squared_to(eye))
	foe = null
	for z: ZView in list.slice(0, 8):
		var to: Vector3 = HitTest.center(z, eye) - eye
		var d: float = to.length()
		if absf(z.pos.y - ctx.player.pos.y) < 2.5 and z.state != E.ZS.WINDOW:
			near = minf(near, d)
		if foe == null and ctx.grid.ray(eye, to / maxf(d, 0.01), d) >= d - 0.4:
			foe = z

# ---- hand on the mouse ----
func _aim(dt: float) -> void:
	if ctx.abilities and ctx.abilities.wheel_open: # the mouse belongs to the wheel now
		return
	var at: Vector3 = Vector3.INF
	if face.is_finite():
		at = face
	elif foe and fight and not (near < 3.2 and _run_to >= 0):
		at = foe.pos + Vector3.UP * foe.height * (0.9 if foe.pos.distance_to(ctx.player.pos) < 14.0 else 0.65)
	elif _path.size() > 1:
		at = _ahead() + Vector3.UP * 1.5
	if not at.is_finite():
		return
	var d: Vector3 = at - ctx.player.eye_pos()
	if _flat(d) < 0.1:
		return
	var dy: float = wrapf(atan2(-d.x, -d.z) - ctx.player.yaw, -PI, PI)
	var dp: float = atan2(d.y, _flat(d)) - ctx.player.pitch
	var k: float = 1.0 - exp(-dt * 16.0)
	var most: float = 9.0 * dt
	var s: float = 0.0022 * float(Settings.value("sens")) * tan(deg_to_rad(ctx.camera.fov) * 0.5) / tan(deg_to_rad(CameraRig.base_fov()) * 0.5)
	var px := Vector2(-clampf(dy * k, -most, most), -clampf(dp * k, -most, most)) / s
	if px.length() > 0.2:
		keys.look(px)

func _on_target() -> bool:
	if foe == null:
		return false
	var hit: Dictionary = HitTest.test(foe, ctx.player.eye_pos(), ctx.player.look_dir(), 60.0, 0.12)
	return not hit.is_empty()

# ---- trigger ----
func _shoot(dt: float) -> void:
	_fire_t -= dt
	_knife_t -= dt
	var w: Weapons = ctx.weapons as Weapons
	if w == null or w.slots.active() == null:
		return
	var s: WeaponSlot = w.slots.active()
	var am: Dictionary = w.ammo
	var want: bool = fight and not face.is_finite() and _on_target() and not w.reloading
	if near < 2.1 and _knife_t <= 0.0 and foe and fight and _on_target() and not ctx.player.down:
		_knife_t = 1.0
		keys.tap("melee")
	if not am["endless"]:
		if am["mag"] <= 0:
			want = false
			if am["reserve"] > 0:
				if not w.reloading and _fire_t <= 0.0:
					_fire_t = 0.4
					keys.tap("reload")
			elif _fire_t <= 0.0 and not ctx.player.down:
				_fire_t = 0.7
				keys.tap("next_weapon")
		elif foe == null and am["mag"] < am["capacity"] * 0.5 and am["reserve"] > 0 and not w.reloading and _fire_t <= 0.0:
			_fire_t = 1.0
			keys.tap("reload")
	if w.knife_out and _fire_t <= 0.0 and am["mag"] > 0:
		_fire_t = 0.5
		keys.tap("next_weapon")
	keys.put("ads", want and foe != null and foe.pos.distance_to(ctx.player.pos) > 11.0 and near > flee and w.kind() != null and w.kind().uses_ads())
	if s.auto:
		keys.put("fire", want)
	elif want and _fire_t <= 0.0:
		_fire_t = 0.11
		keys.put("fire", not keys.down.get("fire", false))
	elif not want:
		keys.put("fire", false)

# ---- feet ----
func _move(dt: float) -> void:
	_path_t -= dt
	_run_t -= dt
	_roam_t -= dt
	var to: int = goal
	if near < flee and not hold_ground:
		if _run_t <= 0.0 or _run_to < 0:
			_run_t = 0.8
			_run_to = way.escape(ctx.player.pos, ctx.zombies, _keep)
		to = _run_to
	elif _run_to >= 0 and (near > flee + 3.0 or _run_t < -1.0):
		_run_to = -1
	elif _run_to >= 0:
		to = _run_to
	if to != _path_goal or _path_t <= 0.0:
		_path_goal = to
		_path_t = 0.6
		if to >= 0:
			way.fear(ctx.zombies)
			_path = way.path(ctx.player.pos, to)
		else:
			_path.clear()
	var dir: Vector3 = Vector3.ZERO
	if _path.size() > 0 and not (to == goal and at_goal()):
		dir = _ahead() - ctx.player.pos
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.25 else Vector3.ZERO
	if _dodge_t > 0.0:
		_dodge_t -= dt
		dir = Vector3(_dodge.x, 0, _dodge.y)
	if dir != Vector3.ZERO:
		_keep = _keep.lerp(dir, minf(1.0, dt * 3.0))
	_walk(dir)
	_stuck(dt, dir)

## The farthest point of the path I can walk to in a straight line.
func _ahead() -> Vector3:
	while _path.size() > 1 and _flat(_path[0] - ctx.player.pos) < 1.0 and absf(_path[0].y - ctx.player.pos.y) < 1.5:
		_path.remove_at(0)
	if _path.is_empty():
		return ctx.player.pos
	for i: int in range(mini(4, _path.size() - 1), 0, -1):
		if way.straight(ctx.player.pos, _path[i]):
			return _path[i]
	return _path[0]

## Eight directions with four keys, like everybody.
func _walk(dir: Vector3) -> void:
	var f: float = 0.0
	var s: float = 0.0
	if dir != Vector3.ZERO:
		var y: float = ctx.player.yaw
		f = dir.dot(Vector3(-sin(y), 0, -cos(y)))
		s = dir.dot(Vector3(cos(y), 0, -sin(y)))
	keys.put("move_forward", f > 0.38)
	keys.put("move_back", f < -0.38)
	keys.put("move_right", s > 0.38)
	keys.put("move_left", s < -0.38)
	keys.put("sprint", f > 0.7 and (foe == null or not _on_target()))

func _stuck(dt: float, dir: Vector3) -> void:
	if dir == Vector3.ZERO or _busy:
		_still_t = 0.0
		_still_at = ctx.player.pos
		return
	_still_t += dt
	if _still_t < 1.0:
		return
	if _flat(ctx.player.pos - _still_at) < 0.45:
		var by_z: bool = near < 1.6
		log_.bad("blocked_by_zombies" if by_z else "stuck", "%s in %s, wanted %s, next %s, on ground %s, %s" % [ctx.player.pos.snapped(Vector3.ONE * 0.01), ctx.grid.room_at(ctx.player.pos), dir.snapped(Vector3.ONE * 0.1), _path[0] if _path.size() else "-", ctx.player.on_ground, log_.doing], not by_z)
		_dodge = Vector2.from_angle(randf() * TAU)
		_dodge_t = 0.45
		keys.tap("jump", 0.1)
	_still_t = 0.0
	_still_at = ctx.player.pos

# ---- toys: grenade, Blip, spells ----
func _play(dt: float) -> void:
	_nade_t -= dt
	_blip_t -= dt
	_cast_t -= dt
	if _busy or face.is_finite():
		return
	if near < 4.0 and _blip_t <= 0.0 and _run_to >= 0:
		_blip_t = 7.0
		_hold("blip", 0.16)
	elif crowd >= 4 and near > 6.0 and _nade_t <= 0.0 and (ctx.weapons as Weapons).grenades > 0:
		_nade_t = 12.0
		_hold("grenade", 0.5)
	elif _cast_t <= 0.0 and crowd >= 3 and foe and (ctx.me.get("spells", []) as Array).any(func(s: String) -> bool: return s != ""):
		_cast_t = 4.0
		log_.log_line("cast %s, mana %d" % [ctx.abilities.selected, int(ctx.player.mana)])
		_hold("cast", 0.45)
		if randf() < 0.5:
			await get_tree().create_timer(1.2).timeout
			keys.tap("wheel", 0.07)

func _hold(action: String, secs: float) -> void:
	_busy = true
	log_.counts["key_" + action] = log_.counts.get("key_" + action, 0) + 1
	keys.put(action, true)
	await get_tree().create_timer(secs * 0.7).timeout
	log_.picture(action, 5.0)
	await get_tree().create_timer(secs * 0.3).timeout
	keys.put(action, false)
	await get_tree().create_timer(0.12).timeout
	log_.picture(action + "_after", 5.0)
	_busy = false
