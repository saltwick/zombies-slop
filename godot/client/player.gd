class_name Player
extends Node
## Me in first person: reads the controls, moves the body (Mover), places the camera (CameraRig), tells the server where I am.
## Port of client/player.js. Other modules use pos, vel, yaw, pitch, shake(), kick(), launch(), and the hooks on `mover`.

var ctx: Ctx
var mover: Mover
var rig: CameraRig

var yaw: float = 0.0
var pitch: float = 0.0
var mana: float = 100.0
var max_mana: float = 100.0
var down: bool = false
var dead: bool = false
var seated: bool = false
var emote_t: float = 0.0
var spectating: int = -1
var move_amt: float = 0.0             # 0..1 of walking speed, for the gun's sway
var auto: bool = false                # a scenario drives: no mouse capture needed
var _died_at: float = -9.0            # the camera stays on my own body for a moment
var free_cam: bool = false            # a scenario or photo mode owns the camera

var pos: Vector3:
	get: return mover.pos
	set(v): mover.pos = v
var vel: Vector3:
	get: return mover.vel
	set(v): mover.vel = v
var on_ground: bool:
	get: return mover.on_ground
var sprint: bool:
	get: return mover.sprint
var sliding: bool:
	get: return mover.sliding
var dancing: bool:
	get: return _dance_t > 0.0
var bob: float:
	get: return rig.bob

var _c: Dictionary
var _dance_t: float = 0.0
var _emote_at: float = -9.0
var _spec_ix: int = 0
var _stand_t: float = 0.0
var _stand_armed: bool = false
var _pull: Dictionary = {}
var _want_mouse: bool = true

func setup(c: Ctx) -> void:
	ctx = c
	ctx.player = self
	_c = Data.t("movement")
	mover = Mover.new()
	mover.grid = ctx.grid
	mover.ground = ctx.ground
	mover.stats = ctx.stats
	mover.extra = MapMotion.of(ctx.grid)
	mover.tube = SlideRide.new()
	rig = CameraRig.new(ctx.camera)
	max_mana = float(Data.t("player").get("mana", 100.0))
	mana = max_mana
	mover.jumped.connect(func(from_slide: bool) -> void: ctx.sound("jump", {"vol": 0.5, "rate": 1.1 if from_slide else 1.0}))
	mover.air_jumped.connect(func() -> void: ctx.emit("air_jump", {"pos": pos}); ctx.sound("jump", {"vol": 0.6, "rate": 1.3}))
	mover.slid.connect(func() -> void: ctx.sound("slide", {"vol": 0.55}))
	mover.stepped.connect(func(run: bool) -> void: ctx.sound("step", {"vol": 0.5 if run else 0.32}))
	mover.landed.connect(_on_landed)
	ctx.on("tp", _on_tp)
	ctx.on("respawn", _on_tp)
	ctx.on("dmg", _on_dmg)
	ctx.on("boom", func(e: Dictionary) -> void: _shake_from(e.get("pos"), 18.0, 0.55))
	ctx.on("slam", _on_slam)
	ctx.on("emote", _on_emote)
	ctx.on("push", _on_push)
	ctx.on("fling", _on_fling)
	ctx.on("boss", _on_boss)
	ctx.on("welcome", func(_e: Dictionary) -> void: _pull = {})
	ctx.on("drain", _on_drain)
	ctx.on("boon", _on_boon)

# ---- for other modules ----
func shake(amount: float = 0.3) -> void:
	rig.shake(amount)

func kick(amount: float = 0.5, sideways: float = INF) -> void:
	rig.kick(amount, sideways)

func eye_pos() -> Vector3:
	return pos + Vector3(0.0, rig.eye, 0.0) + rig.shift

func look_dir() -> Vector3:
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))

## The mouse is ours: shooting and casting are allowed.
func locked() -> bool:
	return auto or (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _picking())

func _picking() -> bool:
	return ctx.hud != null and ctx.hud.has_method("wants_cursor") and ctx.hud.wants_cursor()

## Puts the body at the nearest free place. False when there was none.
func teleport(to: Vector3, new_yaw: float = INF, keep_speed: float = 0.25) -> bool:
	if not to.is_finite():
		return false
	if mover.tube.take(mover, to): # a Blip inside a water slide
		return true
	var spot: Vector3 = to
	if ctx.grid.blocked(to, mover._radius, mover._height, mover._su):
		spot = ctx.grid.free_spot(to, mover._radius)
	if ctx.grid.blocked(spot, mover._radius, mover._height, mover._su):
		mover.place(mover.safe)
		return false
	var g: float = ctx.grid.ground_at(spot, mover._radius, mover._su)
	if is_finite(g) and g > spot.y:
		spot.y = g
	mover.place(spot, keep_speed)
	if new_yaw != INF:
		yaw = new_yaw
	return true

## Position packet for the server.
func packet() -> Dictionary:
	var w: Node = ctx.weapons
	var f: int = 0
	f |= int(E.F["SPRINT"]) if mover.sprint else 0
	f |= int(E.F["SLIDE"]) if mover.sliding else 0
	f |= 0 if mover.on_ground else int(E.F["AIR"])
	f |= int(E.F["EMOTE"]) if emote_t > 0.0 else 0
	if w:
		f |= int(E.F["ADS"]) if float(w.get("ads") if w.get("ads") != null else 0.0) > 0.5 else 0
		f |= int(E.F["RELOAD"]) if w.get("reloading") else 0
		f |= int(E.F["BLOCK"]) if w.get("blocking") else 0
	return {"t": "i", "run": ctx.G.get("run", 0), "pos": pos.snapped(Vector3.ONE * 0.001), "yaw": snappedf(wrapf(yaw, -PI, PI), 0.001), "pitch": snappedf(pitch, 0.001), "f": f, "mana": snappedf(mana, 0.1)}

# ---- events ----
func _mine(e: Dictionary) -> bool:
	return int(e.get("pid", -1)) == ctx.my_id

func _on_tp(e: Dictionary) -> void:
	if _mine(e) and e.get("pos") is Vector3:
		teleport(e["pos"], float(e["yaw"]) if e.has("yaw") else INF, 0.0)

func _on_dmg(e: Dictionary) -> void:
	if _mine(e):
		rig.shake(clampf(float(e.get("amt", 20)) / 90.0, 0.15, 0.6))
		rig.jolt()
		Controls.buzz(0.85, 0.12)
		stop_dance()

func _shake_from(at: Variant, reach: float, strength: float) -> void:
	if at is Vector3:
		var d: float = Vector2(at.x - pos.x, at.z - pos.z).length()
		if d < reach:
			rig.shake(strength * (1.0 - d / reach))
			Controls.buzz(0.8 * (1.0 - d / reach), 0.14)

func _on_slam(e: Dictionary) -> void:
	var boss_fight: bool = int((ctx.G.get("quest", {}) as Dictionary).get("step", 0)) == 5
	var tween := create_tween()
	tween.tween_interval(maxf(0.01, float(e.get("dur", 0.0))))
	tween.tween_callback(_shake_from.bind(e.get("pos"), 30.0, 0.22 if boss_fight else 0.7))

func _on_emote(e: Dictionary) -> void:
	if _mine(e):
		emote_t = 4.0 if e.get("e") == "dance" else 1.5
		if e.get("e") == "dance":
			_dance_t = 4.0

func stop_dance() -> void:
	if _dance_t > 0.0:
		_dance_t = 0.0
		emote_t = 0.0

func _free_to_fly() -> bool:
	return not down and not dead and not seated and ctx.playing()

## Your own explosions throw you.
func _on_push(e: Dictionary) -> void:
	if not _free_to_fly() or not e.get("pos") is Vector3:
		return
	var t: Dictionary = _c["push"]
	var from: Vector3 = e["pos"]
	var d: Vector3 = pos + Vector3(0.0, 0.95, 0.0) - from
	var dist: float = maxf(0.01, d.length())
	var r: float = float(e.get("r", 3.0))
	var reach: float = maxf(3.0, r)
	if dist > reach:
		return
	var v: float = clampf(4.5 + r * 1.75, t["min"], t["max"]) * minf(1.0, 1.25 * (1.0 - 0.75 * dist / reach) + 0.1)
	var out := Vector3(vel.x + d.x / dist * v * 0.9, minf(t["up"], maxf(vel.y, 0.0) + v * maxf(0.35, d.y / dist)), vel.z + d.z / dist * v * 0.9)
	var h: float = Vector2(out.x, out.z).length()
	if h > float(t["flat"]):
		out.x *= t["flat"] / h
		out.z *= t["flat"] / h
	mover.launch(out)
	rig.shake(0.25)
	ctx.sound("jump", {"vol": 0.7})

func _on_fling(e: Dictionary) -> void:
	if _free_to_fly() and e.get("v") is Vector3:
		mover.launch(e["v"], e.get("to"))
		rig.shake(0.2)

func _on_boss(e: Dictionary) -> void:
	if e.get("a") == "pull":
		var at: float = ctx.time + float(e.get("wait", e.get("t", 0.0)) if not e.get("t") is String else e.get("wait", 0.0))
		_pull = {"id": int(e.get("id", -1)), "at": at, "end": at + float(e.get("dur", 0.0)), "r": float(e.get("r", 22.0))}
	elif e.get("a") in ["stage", "die", "shieldoff"]:
		_pull = {}

func _on_drain(e: Dictionary) -> void:
	if _mine(e):
		mana = maxf(0.0, mana - float(e.get("n", 0.0)))
		rig.shake(0.6)

## Gifts of an effect that only this machine can hand out. ammo belongs to the weapons, cooldown to the abilities.
func _on_boon(e: Dictionary) -> void:
	match e.get("what"):
		"mana":
			mana = clampf(mana + float(e.get("n", 0.0)) + float(e.get("frac", 0.0)) * max_mana, 0.0, max_mana)
		"launch":
			if _free_to_fly():
				var v: Vector3 = vel - look_dir() * float(e.get("back", 0.0))
				var flat: Vector2 = Vector2(v.x, v.z).limit_length(maxf(_c["push"]["flat"], mover.flat_speed()))
				mover.launch(Vector3(flat.x, clampf(maxf(v.y, float(e.get("up", 0.0))), vel.y, maxf(vel.y, _c["push"]["up"])), flat.y))

func _on_landed(speed: float) -> void:
	var fell: float = mover.fall_top - pos.y
	if speed > 3.0:
		rig.land(speed)
		ctx.sound("step", {"vol": 0.7})
	# weapons.gd reports the fall to the server from this event
	ctx.emit("landed", {"pos": pos, "speed": speed, "height": fell})

# ---- input ----
func _unhandled_input(event: InputEvent) -> void:
	if ctx == null:
		return
	if event is InputEventMouseMotion:
		_look(event)
		return
	if not event.is_pressed() or event.is_echo():
		return
	if dead and not ctx.menu_open() and (event.is_action("fire") or event.is_action("ads")):
		_spec_ix += -1 if event.is_action("ads") else 1
	if event is InputEventMouseButton and not ctx.menu_open():
		_want_mouse = true
	if event.is_action("menu") and ctx.hud == null:
		_want_mouse = not _want_mouse # no pause menu yet: Esc frees the mouse
	if ctx.menu_open():
		return
	if event.is_action("jump"):
		mover.press_jump()
	if event.is_action("honk"):
		_emote("honk")
	elif event.is_action("dance"):
		_emote("dance")
	elif _dance_t > 0.0 and not (event.is_action("help") or event.is_action("score") or event.is_action("chat") or event.is_action("menu") or event.is_action("sprint")):
		stop_dance()

func _emote(what: String) -> void:
	if not ctx.playing() or dead or ctx.time - _emote_at < 0.25 or (what == "dance" and (down or seated)):
		return
	_emote_at = ctx.time
	ctx.send({"t": "emote", "e": what})

## Raw pixels, not scaled with the window. Applied the moment they arrive; the frame that follows already shows them.
func _look(event: InputEventMouseMotion) -> void:
	if not (auto or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) or ctx.menu_open() or (ctx.abilities and ctx.abilities.get("wheel_open")):
		return
	var d: Vector2 = event.screen_relative
	if absf(d.x) > 1200.0 or absf(d.y) > 1200.0: # the pointer jumped when the window took it
		return
	var s: float = 0.0022 * float(Settings.value("sens")) * tan(deg_to_rad(ctx.camera.fov) * 0.5) / tan(deg_to_rad(CameraRig.base_fov()) * 0.5)
	yaw = wrapf(yaw - d.x * s, -PI, PI)
	pitch = clampf(pitch - d.y * s, -1.54, 1.54)

func _keys_look(dt: float) -> void:
	yaw = wrapf(yaw + Input.get_axis("look_right", "look_left") * 2.3 * dt, -PI, PI)
	pitch = clampf(pitch + Input.get_axis("look_down", "look_up") * 1.6 * dt, -1.54, 1.54)

func _stick_look(dt: float) -> void:
	if (ctx.abilities and ctx.abilities.wheel_open) or Controls.stick(true).is_zero_approx():
		return
	var aim: bool = ctx.weapons != null and ctx.weapons.get("ads") > 0.0
	var slow := Controls.using_pad and bool(Settings.value("pad_help")) and not dead and _near_zombie()
	var turn := Controls.turn(aim, slow) * dt
	yaw = wrapf(yaw - turn.x, -PI, PI)
	pitch = clampf(pitch - turn.y, -1.54, 1.54)

func _near_zombie() -> bool:
	var eye := eye_pos()
	var forward := look_dir()
	for z: ZView in ctx.zombies.values():
		if z.state in [E.ZS.SPAWN, E.ZS.DEAD]:
			continue
		var delta := z.pos + Vector3.UP * z.height * 0.65 - eye
		var dist := delta.length()
		if dist > 0.1 and dist < 35.0 and forward.dot(delta) > dist * 0.996 and ctx.grid.ray(eye, delta / dist, dist) >= dist - 0.01:
			return true
	return false

func _hold_mouse(menu: bool) -> void:
	if auto or DisplayServer.get_name() == "headless":
		return
	var pick: bool = _picking() and not ctx.hud.glow.turning() # glow-up cards can be clicked
	var want: bool = _want_mouse and not menu and not pick and ctx.G.get("phase") == "play" and get_window().has_focus()
	var mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED if want else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode
		ctx.emit("lock", {"on": want})

func _exit_tree() -> void:
	if not auto and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ---- every frame ----
func _process(dt: float) -> void:
	if ctx == null:
		return
	var elapsed := dt
	dt = minf(dt, 0.05)
	var menu: bool = ctx.menu_open()
	_hold_mouse(menu)
	down = bool(ctx.me.get("down", false))
	if not dead:
		_died_at = ctx.time
	dead = bool(ctx.me.get("dead", false))
	emote_t = maxf(0.0, emote_t - dt)
	if not menu:
		_keys_look(dt)
		_stick_look(elapsed)
	if ctx.me.is_empty() or free_cam:
		return
	var sitting: bool = ctx.playing() and not down and not dead and ctx.G.get("chair") != null and int(ctx.G["chair"]) == ctx.my_id
	if seated and not sitting:
		_stand()
	if dead:
		mover.end_slide()
		vel = Vector3.ZERO
		_spectate()
		rig.ease_fov(dt, CameraRig.base_fov())
	elif sitting:
		_sit(dt, menu)
	else:
		_walk(dt, menu)
	if ctx.net and ctx.net.input_due(dt):
		ctx.send(packet())

func _walk(dt: float, menu: bool) -> void:
	var w: Node = ctx.weapons
	var ads: float = float(w.get("ads")) if w and w.get("ads") != null else 0.0
	var m: Mover = mover
	m.can = not menu and ctx.playing()
	var walk := Controls.walk()
	m.fwd = -walk.y
	m.side = walk.x
	m.yaw = yaw
	m.want_sprint = Controls.down("sprint")
	m.hold_jump = Controls.down("jump") and not menu
	m.hold_slide = Controls.down("slide")
	m.down = down
	m.aiming = ads > 0.0
	m.guard = w != null and w.get("blocking") == true
	m.gear = float(w.get("move_gear")) if w and w.get("move_gear") != null else 1.0
	_drag(dt)
	if m.grid.carousel:
		m.extra.sync_carousel(ctx.carousel_angle(), dt)
	m.step(dt)
	yaw = wrapf(m.yaw + m.tube.take_turn(), -PI, PI)
	_feel(dt, ads)

func _feel(dt: float, ads: float) -> void:
	var speed: float = mover.flat_speed()
	var cam: Dictionary = _c["camera"]
	mover.tube.feel(rig, dt, float(Settings.value("shake")))
	move_amt = minf(1.0, speed / float(_c["body"]["walk"])) if on_ground and not sliding else 0.0
	rig.relax(dt, speed, move_amt, ads)
	mover.step_off = clampf(mover.step_off * exp(-dt * 14.0), -0.8, 0.8)
	rig.ease_eye(dt, cam["down_eye"] if down else (_c["slide"]["eye"] if sliding else _c["body"]["eye"]), 14.0 if sliding else 8.0)
	rig.ease_roll(dt, 0.28 if down else -mover.side * 0.012 + (0.055 if sliding else 0.0))
	var moving: bool = mover.can and (mover.fwd != 0.0 or mover.side != 0.0)
	_dance_t = 0.0 if down or not ctx.playing() or moving else maxf(0.0, _dance_t - dt)
	if _dance_t > 0.0:
		rig.place_orbit(ctx.grid, pos + Vector3(0.0, 1.35, 0.0), yaw, pitch, cam["dance_dist"])
		rig.ease_fov(dt, CameraRig.base_fov())
		return
	rig.place_first(pos, yaw, pitch, mover.step_off)
	var zoom: Variant = ctx.weapons.get("zoom") if ctx.weapons else null
	var f: float = CameraRig.base_fov() * (float(zoom) if zoom is float and zoom > 0.0 else 1.0 - float(cam["ads_fov"]) * minf(1.0, ads))
	f += rig.fov_add
	if sliding:
		f += float(cam["slide_fov"])
	elif sprint and speed > 5.0:
		f += float(cam["sprint_fov"])
	rig.ease_fov(dt, f)

## The boss breathes in: sprint or Blip away.
func _drag(dt: float) -> void:
	if _pull.is_empty():
		return
	var z: ZView = ctx.zombies.get(_pull["id"])
	if ctx.time > _pull["end"] or z == null:
		_pull = {}
	elif ctx.time > _pull["at"]:
		var d := Vector2(z.pos.x - pos.x, z.pos.z - pos.z)
		var l: float = d.length()
		if l < _pull["r"] and l > 3.0:
			var v: float = minf(1.0, (ctx.time - _pull["at"]) * 2.0) * (6.4 - l * 0.06)
			mover.move_flat(d.x / l * v * dt, d.y / l * v * dt)

# ---- watching the others when dead ----
func _spectate() -> void:
	var alive: Array[PView] = []
	for q: PView in ctx.players.values():
		if not q.has("DEAD") and q.id != ctx.my_id:
			alive.append(q)
	spectating = -1
	if alive.is_empty() or ctx.time - _died_at < 2.2: # first watch myself fall
		var chest: Vector3 = pos + Vector3(0.0, 1.2, 0.0)
		var room: float = ctx.grid.ray(chest, Vector3(sin(yaw), 0.0, cos(yaw)), 4.0)
		rig.place_orbit(ctx.grid, chest, yaw, pitch if room > 2.2 else -1.15, 4.0) # back to a wall: from above, not from inside my own head
		return
	var q: PView = alive[posmod(_spec_ix, alive.size())]
	spectating = q.id
	rig.place_orbit(ctx.grid, q.pos + Vector3(0.0, 1.6, 0.0), yaw, pitch, _c["camera"]["spectate_dist"])

# ---- the chair ----
func _chair() -> Dictionary:
	for id: String in ctx.grid.items:
		if ctx.grid.items[id].get("kind") == "chair":
			return ctx.grid.items[id]
	return {}

func _sit(dt: float, menu: bool) -> void:
	var it: Dictionary = _chair()
	if it.is_empty():
		return
	mover.end_slide()
	var f: Vector3 = facing_of(it)
	var at: Vector3 = it["pos"]
	if not seated:
		seated = true
		_stand_armed = false
		_stand_t = 0.0
		yaw = atan2(-f.x, -f.z)
		pitch = -0.04
		rig.eye = _c["body"]["eye"]
	mover.place(at + f * 0.1)
	mover.on_ground = true
	mover.safe = at + f
	move_amt = 0.0
	_stand_t -= dt
	var want: bool = not menu and (not Controls.walk().is_zero_approx() or Controls.down("jump"))
	if not want:
		_stand_armed = true
	elif _stand_armed and _stand_t <= 0.0:
		_stand_t = 0.7
		ctx.send({"t": "use", "id": it["id"]})
	rig.relax(dt, 0.0, 0.0, 0.0)
	rig.ease_eye(dt, _c["camera"]["chair_eye"], 7.0)
	rig.ease_roll(dt, 0.0)
	rig.place_seated(pos + Vector3(0.0, 0.0, 0.0) + f * 0.02, yaw, pitch)
	rig.ease_fov(dt, CameraRig.base_fov())

func _stand() -> void:
	seated = false
	var it: Dictionary = _chair()
	if not it.is_empty() and Vector2(pos.x - it["pos"].x, pos.z - it["pos"].z).length() < 0.5:
		teleport(it["pos"] + facing_of(it) * 1.05, yaw, 0.0)

## Direction an interactable faces, from whatever form the map file uses.
static func facing_of(it: Dictionary) -> Vector3:
	var f: Variant = it.get("facing")
	if f is Vector3:
		return f
	if f is float or f is int: # yaw of a +Z model
		return Vector3(sin(float(f)), 0.0, cos(float(f)))
	return Vector3(float(it.get("fx", 0.0)), 0.0, float(it.get("fz", 1.0)))
