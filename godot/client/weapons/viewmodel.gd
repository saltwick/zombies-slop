class_name Viewmodel
extends Node3D
## My gun and hands, child of the camera. Every frame: base pose (hip, sprint, aim) + layers (bob, sway, weight, landing, recoil) + one
## running animation (reload, bolt work, inspect). Numbers: data/gun_feel.json and data/gun_anims.json, both live.
## Real size, own field of view and squeezed depth (gun_view.gdshader), so it never cuts into a wall and needs no second viewport.

const PLACES_FIXED := {"pocket": Vector3(-0.10, -0.40, 0.08)}
const ELBOW_L := Vector3(-0.34, -0.62, -0.02) # from the eye
const ELBOW_R := Vector3(0.36, -0.60, 0.02)
const HOLSTER := 0.07              # the old gun drops out of sight first

var w: Weapons
var ctx
var feel: Dictionary = {}
var slot: WeaponSlot = null
var id: String = ""
var blade_dir: float = 1.0

var rig := Node3D.new()            # the pose
var gun: Node3D = null
var hand_l := HandModel.new("l")
var left_away: bool = false         # it holds something else for a moment (client/sip.gd)
var hand_r := HandModel.new("r")
var parts := GunParts.new()
var flash := MuzzleFlash.new()

var _places: Dictionary = {}
var _anims: Dictionary = {}
var _run: GunAnim = null           # what is playing
var _run_t: float = 0.0
var _run_dur: float = 1.0
var _run_cue: int = 0
var _reload_anim: bool = false
var _pending: float = -1.0         # seconds until the bolt is worked
var _look_key: String = ""

# layers
var _aim: float = 0.0
var _sprint: float = 0.0
var _slide: float = 0.0
var _down: float = 0.0
var _draw: float = 1.0             # 1 = below the screen, 0 = up
var _holster_t: float = 0.0
var _since: float = 9.0
var _heat: float = 0.0             # held trigger, 0..1
var _throw: float = 0.0
var _cooking: float = 0.0
var _dry_t: float = 9.0
var _was_air: bool = false
var _fall: float = 0.0
var _py: float = 0.0
var _pp: float = 0.0
var _pv: Vector3 = Vector3.ZERO
var _t: float = 0.0
var _kick := GunSpring.new(5.0, 0.62)     # x sideways, y up, z back
var _turn := GunSpring.new(5.0, 0.62)     # pitch, yaw, roll
var _sway := GunSpring.new(2.6, 0.62)     # turning lag: pitch, yaw, roll
var _mass := GunSpring.new(2.4, 0.5)      # body movement: x, y, z

func setup(weapons: Weapons) -> void:
	w = weapons
	ctx = w.ctx
	name = "Viewmodel"
	add_child(rig)
	rig.add_child(hand_l)
	rig.add_child(hand_r)
	flash.setup(self)
	visible = false
	Data.reloaded.connect(_on_tables)

func _on_tables() -> void:
	GunFeel.forget()
	id = "" # fits everything again next frame

# ---- things that happen ----
func shoot(s: WeaponSlot, strength: float) -> void:
	_since = 0.0
	if _run and not _reload_anim:
		_run = null
	var aimed: float = lerpf(1.0, 0.45, _aim)
	var climb: float = 1.0 + _heat * float(feel["climb"])
	_heat = minf(1.0, _heat + 0.14)
	_kick.push(_kick.impulse_for(Vector3(randf_range(-0.1, 0.1) * float(feel["kick"]), float(feel["kick"]) * 0.18 * aimed, float(feel["kick"]) * climb)))
	_turn.push(_turn.impulse_for(Vector3(deg_to_rad(float(feel["rise"])) * aimed * climb, deg_to_rad(float(feel["side"])) * randf_range(-1.0, 1.0) * aimed, deg_to_rad(float(feel["roll"])) * randf_range(-1.0, 1.0))))
	parts.shot(s.mag <= 0 and bool(feel["lock"]))
	flash.fire(feel, strength, s)
	if str(feel["eject"]) == "shot" and str(feel["shell"]) != "none":
		eject(str(feel["shell"]))
	if (feel["anims"] as Dictionary).has("cycle") and s.mag > 0:
		_pending = _anim("cycle").delay
	elif (feel["anims"] as Dictionary).has("cycle"):
		_pending = -1.0

func dry() -> void:
	_dry_t = 0.0
	_turn.push(_turn.impulse_for(Vector3(deg_to_rad(-0.8), 0.0, 0.0)))

func start_reload() -> void:
	_pending = -1.0
	_play("reload", w.reload_total, true)

func end_reload() -> void:
	if _reload_anim:
		_run = null
		_reload_anim = false
	parts.mag_state(GunAnim.MAG_IN)
	parts.locked = false

func inspect() -> void:
	if _run == null and _pending < 0.0:
		_play("inspect", _anim("inspect").secs if _anim("inspect") else 0.0, false)

func stop_inspect() -> void:
	if _run and not _reload_anim and _run.name.begins_with("inspect"):
		_run = null

func hold_grenade() -> void:
	stop_inspect()
	_cooking = 0.001

func put_grenade_back() -> void:
	_cooking = 0.0

func throw_grenade() -> void:
	_cooking = 0.0
	_throw = 1.0

## The gun comes back up after the knife.
func redraw() -> void:
	_draw = 1.0
	_kick.reset()
	_turn.reset()

func turn_barrels() -> void:
	parts.step_barrels()

# ---- where the muzzle is in the world ----
## The gun has its own field of view. This is the world point that sits at the same place on the screen.
func to_world(p: Vector3) -> Vector3:
	var cam: Camera3D = ctx.camera
	var local: Vector3 = cam.global_transform.affine_inverse() * p
	var k: float = tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(float(feel.get("view_fov", 54.0))) * 0.5)
	return cam.global_transform * Vector3(local.x * k, local.y * k, local.z)

func muzzle_world() -> Vector3:
	var m: Node3D = parts.muzzle(slot.shots if slot else 0)
	return to_world(m.global_position) if m and visible else w.hand_point(Vector3(0.12, -0.1, -0.5))

func eject(kind: String, n: int = 1) -> void:
	if parts.eject_at == null:
		return
	var b: Basis = ctx.camera.global_basis
	var o: Vector3 = to_world(parts.eject_at.global_position)
	for i: int in n:
		var v: Vector3 = Vector3(randf_range(1.3, 2.3), randf_range(1.1, 1.9), randf_range(-0.2, 0.5)) if str(feel["eject"]) != "reload" else Vector3(randf_range(-0.5, 0.3), randf_range(0.0, 0.5), randf_range(0.4, 0.9))
		w.scraps.throw_shell(kind, o, b * v + ctx.player.vel)

# ---- fitting a gun ----
func _equip(s: WeaponSlot) -> void:
	slot = s
	id = s.id
	feel = GunFeel.of(id)
	if gun:
		gun.queue_free()
	gun = GunModels.make(id, s.inst, true)
	rig.add_child(gun)
	_look_key = GunLook.key_of(s.inst)
	parts.fit(gun, feel)
	flash.fit(parts, feel)
	_places = parts.places()
	_places.merge(PLACES_FIXED)
	_anims.clear()
	_run = null
	_reload_anim = false
	_pending = -1.0
	_kick.hz = float(feel["hz"])
	_kick.damp = float(feel["damp"])
	_turn.hz = float(feel["hz"]) * 0.92
	_turn.damp = float(feel["damp"])
	var heavy: float = float(feel["weight"])
	_sway.hz = 3.1 / sqrt(heavy)
	_mass.hz = 2.7 / sqrt(heavy)
	_kick.reset()
	_turn.reset()
	_draw = 1.0
	_since = 9.0
	parts.locked = bool(feel["lock"]) and s.mag <= 0
	GunLook.set_view(float(feel["view_fov"]))
	hand_l.set_pose(str(feel["left"]) if str(feel["left"]) != "none" else "support")
	hand_r.set_pose("grip")

func _anim(slot_name: String) -> GunAnim:
	var empty: bool = slot != null and slot.mag <= 0
	var key: String = slot_name + ("e" if empty else "")
	if not _anims.has(key):
		_anims[key] = GunAnim.fit(str((feel["anims"] as Dictionary).get(slot_name, "")), _places, str(feel["left"]), empty)
	return _anims[key]

func _play(slot_name: String, secs: float, reload: bool) -> void:
	var a: GunAnim = _anim(slot_name)
	if a == null:
		return
	_run = a
	_run_t = 0.0
	_run_dur = maxf(0.05, secs)
	_run_cue = 0
	_reload_anim = reload
	parts.locked = false

# ---- every frame ----
func update(dt: float, s: WeaponSlot, show: bool) -> void:
	_t += dt
	if s == null:
		visible = false
		return
	if s.id != id or slot != s:
		if show and visible and gun and _holster_t < HOLSTER and id != "": # put the old one away first
			_holster_t += dt
			_draw = _holster_t / HOLSTER
			_layers(dt)
			_place(dt)
			return
		_holster_t = 0.0
		_equip(s)
	elif _look_key != GunLook.key_of(s.inst):
		_look_key = GunLook.key_of(s.inst)
		GunModels.repaint(gun, s.inst, true)
		GunLook.set_view(float(feel["view_fov"]))
	if show and not visible:
		redraw()
	visible = show
	if not show:
		_run = null if not _reload_anim else _run
		return
	var glove: String = str(ctx.me.get("gloves", "plain"))
	if hand_l.glove != glove:
		hand_l.wear(glove)
		hand_r.wear(glove)
		GunLook.set_view(float(feel["view_fov"]))
	_layers(dt)
	_place(dt)

func _ease(from: float, to: float, rate: float, dt: float) -> float:
	return lerpf(from, to, 1.0 - exp(-dt * rate))

func _layers(dt: float) -> void:
	var p = ctx.player
	_since += dt
	_dry_t += dt
	_heat = maxf(0.0, _heat - dt * 1.6)
	_aim = _ease(_aim, 1.0 if w.ads > 0.5 else 0.0, 17.0, dt)
	var run_now: bool = p.sprint and p.on_ground and w.ads < 0.5 and _since > 0.3 and _run == null and w.throw_t <= 0.0 and _cooking <= 0.0
	_sprint = _ease(_sprint, 1.0 if run_now else 0.0, 9.0 if run_now else 20.0, dt)
	_slide = _ease(_slide, 1.0 if p.sliding else 0.0, 10.0, dt)
	_down = _ease(_down, 1.0 if p.down else 0.0, 6.0, dt)
	if _holster_t <= 0.0:
		_draw = maxf(0.0, _draw - dt / float(feel["equip"]))
	_throw = maxf(0.0, _throw - dt / Weapons.THROW_TIME)
	if _cooking > 0.0:
		_cooking = minf(1.0, _cooking + dt * 7.0)
	# turning: the gun is late
	var heavy: float = float(feel["weight"])
	var calm: float = lerpf(1.0, 0.16, _aim)
	var dy: float = clampf(wrapf(p.yaw - _py, -PI, PI), -0.25, 0.25)
	var dp: float = clampf(p.pitch - _pp, -0.25, 0.25)
	_py = p.yaw
	_pp = p.pitch
	_sway.push(Vector3(-dp * 5.0, -dy * 5.0, dy * 4.0) * heavy * calm)
	_sway.step(dt)
	_sway.x = _sway.x.clampf(-0.16, 0.16)
	# starting, stopping, jumping: the gun has weight
	var vel: Vector3 = (ctx.camera.global_basis as Basis).orthonormalized().inverse() * (p.vel as Vector3)
	var acc: Vector3 = vel - _pv
	_pv = vel
	if acc.length_squared() < 60.0:
		_mass.push(Vector3(-acc.x * 0.034, -acc.y * 0.030, -acc.z * 0.022) * heavy * lerpf(1.0, 0.25, _aim))
	if not p.on_ground:
		_was_air = true
		_fall = minf(_fall, (p.vel as Vector3).y)
	elif _was_air:
		_was_air = false
		var hard: float = clampf(-_fall / 9.0, 0.15, 1.3)
		_fall = 0.0
		_mass.push(Vector3(0.0, -0.62 * hard, 0.0))
		_sway.push(Vector3(-0.9 * hard, 0.0, randf_range(-0.6, 0.6) * hard))
	_mass.step(dt)
	_mass.x = _mass.x.clampf(-0.12, 0.12)
	_kick.step(dt)
	_turn.step(dt)
	if _pending >= 0.0:
		_pending -= dt
		if _pending < 0.0:
			_play("cycle", minf(_anim("cycle").secs, maxf(0.1, slot.gap - _anim("cycle").delay)), false)

func _place(dt: float) -> void:
	var p = ctx.player
	var hip := Transform3D(Basis.from_euler(GunFeel.rad3(feel["hip_rot"])), GunFeel.v3(feel["hip"]))
	var aimed := Transform3D(Basis.IDENTITY, Vector3(0.0, -float(feel["aim_drop"]), -float(feel["eye"])) - parts.sight_at)
	var a: float = GunMotion.ease3(_aim)
	var pose: Transform3D = hip.interpolate_with(aimed, a)
	pose.origin.y -= 0.02 * sin(a * PI) # swings under the line of sight on its way up
	pose = pose * Transform3D(Basis(Vector3.BACK, -0.10 * sin(a * PI)), Vector3.ZERO)
	# sprint, slide, floor
	var off: Vector3 = GunFeel.v3(feel["sprint"]) * _sprint + Vector3(-0.02, 0.015, 0.02) * _slide + Vector3(-0.03, 0.02, 0.03) * _down
	var rot: Vector3 = GunFeel.rad3(feel["sprint_rot"]) * _sprint + Vector3(0.03, 0.05, 0.24) * _slide + Vector3(0.0, 0.0, 0.18) * _down
	# steps: same rhythm as the camera, a little later
	var move: float = clampf(Vector2(p.vel.x, p.vel.z).length() / 5.2, 0.0, 1.5) * (1.0 if p.on_ground and not p.sliding else 0.0)
	var big: float = move * lerpf(1.0, 0.12, _aim) * lerpf(1.0, 1.9, _sprint)
	var ph: float = float(p.bob) - 0.55
	off += Vector3(cos(ph) * 0.0062, -absf(sin(ph)) * 0.0085 + 0.004, sin(ph * 2.0) * 0.003) * big
	rot += Vector3(sin(ph * 2.0) * 0.007, cos(ph) * 0.010, cos(ph) * 0.016) * big
	var still: float = lerpf(1.0, 0.18, _aim) * (1.0 - minf(1.0, move) * 0.7) # breath
	off.y += sin(_t * 1.7) * 0.0022 * still
	rot.x += sin(_t * 1.7 + 0.7) * 0.004 * still
	rot.z += sin(_t * 0.9) * 0.004 * still
	# draw and holster
	var d: float = _draw * _draw * (3.0 - 2.0 * _draw)
	var over: float = sin(clampf(1.0 - _draw, 0.0, 1.0) * PI) * 0.35 if _holster_t <= 0.0 else 0.0
	off += Vector3(0.02, -0.30, 0.06) * d
	rot += Vector3(-0.95 * d + 0.10 * over, 0.25 * d, -0.35 * d + 0.06 * over)
	# grenade: the gun leans away while the other hand works
	var cook: float = GunMotion.ease3(_cooking)
	var fling: float = sin((1.0 - _throw) * PI) if _throw > 0.0 else 0.0
	off += Vector3(0.035, -0.05, 0.03) * maxf(cook, fling)
	rot += Vector3(-0.10, -0.16, -0.22) * maxf(cook, fling)
	var t: float = 0.0
	if _run:
		_run_t += dt
		t = w.reload_k() if _reload_anim else _run_t / _run_dur
		if t >= 1.0 or (_reload_anim and not w.reloading):
			_run = null
			_reload_anim = false
		else:
			_run.sample(t)
			off += GunAnim.pos_of(_run.gun_val)
			rot += GunAnim.rot_of(_run.gun_val)
			_cues(t)
	pose.origin += off + _mass.x + Vector3(_kick.x.x, _kick.x.y, _kick.x.z)
	# sway turns everything round the eye, recoil turns the gun round the grip
	var lag := Basis.from_euler(_sway.x * 0.42)
	rig.transform = Transform3D(lag, _sway.x.y * Vector3(0.10, 0.0, 0.0) + Vector3(0.0, -_sway.x.x * 0.08, 0.0)) * pose * Transform3D(Basis.from_euler(rot + _turn.x + _sway.x * 0.35 + Vector3(0.0, 0.0, -_mass.x.x * 1.4)), Vector3.ZERO)
	parts.move(dt, _run, t, w, _since)
	_hands(t, cook, fling)
	if w.kind():
		w.kind().pose(self, dt)
	flash.update(dt)

func _hands(t: float, cook: float, fling: float) -> void:
	var right: Vector3 = _places["grip"]
	hand_r.visible = true
	if _run and _run.right:
		hand_r.transform = Transform3D(Basis.from_euler(GunAnim.rot_of(_run.right.val)), GunAnim.pos_of(_run.right.val))
		hand_r.set_pose(_run.right.pose_at(t))
	else:
		hand_r.transform = Transform3D(Basis.IDENTITY, right + parts.side_offset(1.0))
		hand_r.set_pose("grip")
	if str(feel["left"]) == "none" and cook <= 0.0 and fling <= 0.0:
		hand_l.visible = false
		return
	hand_l.visible = not left_away and not (ctx.abilities and ctx.abilities.get("hand_up") == true)
	parts.show_left(hand_l.visible)
	if _run and _run.left:
		hand_l.transform = Transform3D(Basis.from_euler(GunAnim.rot_of(_run.left.val)), GunAnim.pos_of(_run.left.val))
		hand_l.set_pose(_run.left.pose_at(t))
		parts.carry_mag(hand_l.transform, _run.mag_state(t))
	else:
		hand_l.transform = Transform3D(Basis.IDENTITY, (_places["fore"] as Vector3) + parts.fore_offset() + parts.side_offset(-1.0))
		hand_l.set_pose(str(feel["left"]) if str(feel["left"]) != "none" else "support")
		if _run and not _run.mag.is_empty():
			parts.carry_mag(hand_l.transform, _run.mag_state(t))
	var reach: float = maxf(GunMotion.windowed(t, 0.02, 0.98, 0.10) if _run else 0.0, _sprint * 0.8)
	if reach > 0.0:
		var to_rig: Transform3D = rig.transform.affine_inverse()
		if not (_run and _run.left == null) and str(feel["left"]) != "grip":
			hand_l.aim(to_rig * ELBOW_L, reach)
		if _run and _run.right:
			hand_r.aim(to_rig * ELBOW_R, reach)
	_grenade_hand(cook, fling)

var _nade: Node3D = null

## Left arm: up with the grenade while it cooks, then over the top.
func _grenade_hand(cook: float, fling: float) -> void:
	if cook <= 0.0 and fling <= 0.0:
		if _nade:
			_nade.visible = false
		return
	if _nade == null:
		_nade = ProjectileModels.make("grenade")
		GunLook.dress(_nade, {}, true)
		GunLook.set_view(float(feel["view_fov"]))
		hand_l.add_child(_nade)
		_nade.position = Vector3(0.0, 0.0, -0.05)
	var up := Transform3D(Basis.from_euler(Vector3(0.75, 0.1, 0.25)), Vector3(-0.15, -0.09, -0.34))
	var out := Transform3D(Basis.from_euler(Vector3(-0.7, -0.2, 0.1)), Vector3(-0.05, -0.02, -0.55))
	var in_rig: Transform3D = rig.transform.affine_inverse()
	hand_l.visible = true
	hand_l.set_pose("fist" if cook > 0.0 else "open")
	var rest: Transform3D = hand_l.transform
	hand_l.transform = rest.interpolate_with(in_rig * up, cook) if cook > 0.0 else rest.interpolate_with(in_rig * out, fling)
	hand_l.aim(in_rig * ELBOW_L, maxf(cook, fling))
	_nade.visible = cook > 0.0

func _cues(t: float) -> void:
	while _run_cue < _run.cues.size() and t >= float(_run.cues[_run_cue][0]):
		var c: String = str(_run.cues[_run_cue][1])
		_run_cue += 1
		match c:
			"eject":
				eject(str(feel["shell"]))
			"dump":
				if str(feel["shell"]) != "none":
					eject(str(feel["shell"]), clampi(slot.capacity - slot.mag, 1, 6))
			_:
				w.gun_sound(c)
		if c.ends_with("_home") or c.ends_with("_in") or c.ends_with("_shut"): # the hand slaps it: feel it
			_turn.push(_turn.impulse_for(Vector3(deg_to_rad(1.4), 0.0, deg_to_rad(randf_range(-1.2, 1.2)))))
			_kick.push(_kick.impulse_for(Vector3(0.0, 0.006, 0.0)))
