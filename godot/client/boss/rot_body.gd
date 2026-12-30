class_name RotBody
extends Node3D
## THE ROTFATHER himself: three bodies on one skeleton, what he does right now, and what hangs on him: stars, bubble, water jets, the hole in the floor.
## Events come from boss_view.gd. The clips and the seconds their blows land are in assets/models/chars/chars.json.

const IDS: PackedStringArray = ["boss1", "boss2", "boss3"]
const HIGH := 7.5
const IDLE := ["idle", "crawl_idle", "idle3"]
const WALK := ["walk", "crawl", "walk3"]
const SWIPE := [["swipe", 0.7], ["crawl_swipe", 0.45], ["rain", 0.5]]       # clip, contact
const STOMP := [["stomp", 1.2], ["crawl_swipe", 0.45], ["rain", 0.5]]
const THROW := [["throw", 0.8], ["crawl_swipe", 0.45], ["rain", 0.5]]
const SCREAM := [["scream", 0.9], ["crawl_scream", 0.9], ["rage", 0.9]]
const SWAP := {2: 2.7, 3: 3.4}
const TIPS: Array[String] = ["hand_l", "hand_r", "foot_l", "foot_r"]
const TIP_LOW := [0.62, 0.62, 0.3, 0.3]     # how far below its bone a hand or a foot reaches
const LIFT := 0.7

var ctx: Ctx
var z: ZView
var rig: CharRig
var stage: int = 1
var angry: bool = false
var dying: bool = false
var hearts: Array[HeartView] = []
var _until: float = 0.0               # busy with a clip till then
var _then: Array = []                 # [clip, seconds]: what follows right after
var _swap_at: float = INF
var _run: float = 0.0                 # charging until
var _speed: float = 0.0
var _last: Vector3
var _lift: float = 0.0
var _step: int = 0
var _hit_t: float = -9.0
var _stars := Node3D.new()
var _stun: float = 0.0
var _shell := MeshInstance3D.new()
var _shell_mat := ShaderMaterial.new()
var _shell_k: float = 0.0
var _shell_hit: float = 9.0
var _shell_at: Vector3
var _hole := MeshInstance3D.new()
var _hole_mat := ShaderMaterial.new()
var _hole_until: float = 0.0
var _hole_k: float = 0.0
var _souls_at: float = 0.0
var _soul_wave: int = 0
var _jets: Array[MeshInstance3D] = []
var _sweep: Dictionary = {}

func setup(c: Ctx, view: ZView) -> void:
	ctx = c
	z = view
	rig = CharRig.make(IDS, ctx.world, HIGH)
	add_child(rig)
	_last = z.pos
	var g: Variant = ctx.G.get("boss")
	stage = clampi(int(g.get("stage", 1)), 1, 3) if g is Dictionary else 1
	angry = g is Dictionary and g.get("rage", false)
	rig.show_body(stage - 1)
	rig.play(IDLE[stage - 1], 0.0)
	_make_stars()
	_make_shell()
	_make_hole()
	_make_jets()

func _make_stars() -> void:
	for i: int in 5:
		var s := MeshInstance3D.new()
		s.mesh = BossShapes.star()
		s.material_override = BossShapes.toon(Color("ffcf2e"), 0.9)
		s.scale = Vector3.ONE * 0.36
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stars.add_child(s)
	_stars.visible = false
	add_child(_stars)

func _make_shell() -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 48
	ball.rings = 24
	_shell.mesh = ball
	_shell_mat.shader = preload("res://client/boss/shell.gdshader")
	_shell_mat.render_priority = 3
	_shell.material_override = _shell_mat
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shell.visible = false
	add_child(_shell)

func _make_hole() -> void:
	var disc := PlaneMesh.new()
	disc.size = Vector2(2, 2)
	_hole.mesh = disc
	_hole_mat.shader = preload("res://client/boss/drain.gdshader")
	_hole.material_override = _hole_mat
	_hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hole.visible = false
	_hole.top_level = true
	add_child(_hole)

func _make_jets() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://client/boss/jet.gdshader")
	mat.render_priority = 6
	for i: int in 6:                      # up to four beams, and two spouts from the shower heads into the middle
		var j := MeshInstance3D.new()
		j.mesh = BossShapes.tube()
		j.material_override = mat
		j.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		j.custom_aabb = AABB(Vector3(-2, -2, -1), Vector3(4, 12, 30))
		j.visible = false
		j.top_level = true
		add_child(j)
		_jets.append(j)

# ---- what he does ----
## Plays a clip so that its blow lands after `wait`, then at its own speed to the end.
func _act(row: Array, wait: float, at_least: float = 0.0) -> void:
	var clip: String = row[0]
	var contact: float = row[1]
	rig.play(clip, 0.12, true)
	var rate: float = contact / maxf(0.1, wait)
	rig.speed(rate)
	_until = ctx.time + maxf(wait, at_least)
	_then = [clip, maxf(0.05, (rig.secs(clip) - contact) * 0.85), 1.0]

func hold(clip: String, secs: float, rate: float = 1.0, blend: float = 0.15) -> void:
	rig.play(clip, blend, true)
	rig.speed(rate)
	_until = ctx.time + secs
	_then = []

func act(e: Dictionary) -> void:
	var wait: float = float(e.get("wait", 0.8))
	var age: float = float(e.get("age", 0.0))
	var i: int = stage - 1
	match str(e.get("a", "")):
		"rise":
			_open_hole(float(e.get("dur", 4.5)) + 0.4)
			hold("rise", float(e.get("dur", 4.5)), rig.secs("rise") / (float(e.get("dur", 4.5)) + age), 0.0)
			rig.advance(age)
		"stage":
			var left := float(e.get("dur", 6.0))
			var secs := left + age
			_change(int(e.get("n", 2)), secs)
			_swap_at -= secs - left
			_until = ctx.time + left
			if secs > left:
				rig.advance(secs - left)
				if _swap_at <= ctx.time:
					_swap_at = INF
					rig.show_body(stage - 1)
		"stomp": _act(STOMP[i], wait)
		"swipe": _act(SWIPE[i], wait)
		"throw": _act(THROW[i], wait)
		"scream": _act(SCREAM[i], wait)
		"rain": _act(["rain", 0.5], wait)
		"charge":
			var v: float = 21.0 if angry else 18.0
			var secs: float = float(e.get("len", 10.0)) / v
			hold("charge_wind" if stage == 2 else IDLE[i], wait, 1.0)
			_then = ["crawl_charge" if stage == 2 else WALK[i], secs, 1.0 if stage == 2 else 2.6]
			_run = ctx.time + wait + secs
		"slamwall":
			hold("slamwall" if stage == 2 else "stun", float(e.get("dur", 2.2)))
			_dizzy(float(e.get("dur", 2.2)))
		"shieldoff":
			hold("stun" if stage == 1 else IDLE[i], float(e.get("dur", 4.0)), 1.0 if stage == 1 else 0.6)
			_dizzy(float(e.get("dur", 4.0)))
			_pop_shell()
		"sweep":
			hold("sweep", wait + float(e.get("dur", 6.0)))
			_sweep = {"ang": float(e.get("ang", 0.0)), "w": float(e.get("w", 0.6)), "n": int(e.get("n", 3)), "len": float(e.get("len", 24.0)), "at": ctx.time + wait, "end": ctx.time + wait + float(e.get("dur", 6.0))}
		"pull":
			hold("pull", wait + float(e.get("dur", 3.4)))
		"rage":
			angry = true
			hold("rage", rig.secs("rage"))
		"die":
			dying = true
			_sweep = {}
			_stun = 0.0
			_open_hole(float(e.get("dur", 5.0)) + 1.5)
			hold("die", 99.0, rig.secs("die") / (float(e.get("dur", 5.0)) + age))
			rig.advance(age)

func _change(n: int, secs: float) -> void:
	var clip: String = "stage%d" % n
	rig.show_body(n - 2)
	hold(clip, secs, rig.secs(clip) / secs)
	_swap_at = ctx.time + float(SWAP.get(n, 3.0)) * secs / rig.secs(clip)
	stage = n
	angry = false
	_sweep = {}
	_stun = 0.0

## The body changes behind a wall of steam.
func _swap() -> void:
	_swap_at = INF
	rig.show_body(stage - 1)
	if ctx.fx == null:
		return
	var mid: Vector3 = z.pos + Vector3.UP * 3.2
	ctx.fx.smoke(mid, Color("e8e2d6"), 16, 2.6, 3.6)
	ctx.fx.dust(z.pos + Vector3.UP * 1.5, Color("e8e2d6"), 14, 2.4, 1.5, 1.7)
	ctx.fx.shine(mid, Color("ffe9c0"), 9.0, 20.0, 0.6)
	ctx.fx.gib(mid, 18, 2.4)
	ctx.fx.burst(mid, Color("c43a5e") if stage == 2 else Color("8fe03c"), 30, 9.0, 0.3)
	ctx.fx.shockwave(z.pos, 9.0, Color("e8e2d6"), 0.8)

func _dizzy(secs: float) -> void:
	_stun = ctx.time + secs

func _open_hole(secs: float) -> void:
	_hole_until = ctx.time + secs
	_hole.visible = true
	_hole.position = Vector3(z.pos.x, ctx.grid.floor_at(z.pos + Vector3.UP * 0.5) if ctx.grid else z.pos.y, z.pos.z) + Vector3.UP * 0.035

# ---- he is hit ----
## A blink, at most three a second. On the bubble: a ring where it bounced off.
func hurt(blocked: bool, soaked: bool, from: Vector3) -> void:
	if blocked:
		_shell_at = z.pos + Vector3.UP * 3.6 + (from - z.pos - Vector3.UP * 3.6).normalized() * 4.6
		_shell_hit = 0.0
		return
	if ctx.time - _hit_t > 0.34:
		_hit_t = ctx.time
		rig.paint("flash", Color(0.55, 0.6, 0.7, 0.35) if soaked else (Color(1.0, 0.85, 0.35, 0.6) if _stun > ctx.time else Color(1, 1, 1, 0.5)))

func _pop_shell() -> void:
	if ctx.fx and _shell_k > 0.1:
		var mid: Vector3 = z.pos + Vector3.UP * 3.6
		ctx.fx.burst(mid, Color("d27bff"), 34, 11.0, 0.24)
		ctx.fx.flare(mid, Color("d27bff"), 5.0)
		ctx.fx.shine(mid, Color("c86bff"), 9.0, 20.0, 0.5)
		for i: int in 6: # the charge runs into the floor
			var a: float = i * TAU / 6.0 + randf()
			ctx.fx.lightning(mid + Vector3(cos(a), 0.0, sin(a)) * 3.0, z.pos + Vector3(cos(a), 0.0, sin(a)) * 6.5, Color("c86bff"), {"width": 0.09, "branches": 3})
		ctx.fx.shockwave(z.pos, 8.0, Color("d27bff"), 0.6)

func dizzy() -> bool:
	return _stun > ctx.time

# ---- every frame ----
func update(dt: float) -> void:
	var now: float = ctx.time
	var p: Vector3 = z.pos
	position = p
	rotation.y = z.yaw
	var cam: Vector3 = ctx.camera.global_position if ctx.camera else p
	rig.far(cam.distance_to(p) * 0.8)
	var v: float = Vector2(p.x - _last.x, p.z - _last.z).length() / maxf(dt, 0.001)
	_speed = lerpf(_speed, minf(v, 30.0), minf(1.0, dt * 9.0))
	_last = p
	if now >= _swap_at:
		_swap()
	if now >= _until:
		if not _then.is_empty():
			if rig.clip != _then[0] or _then[0] in ["crawl_charge", "walk", "walk3"]:
				rig.play(_then[0], 0.1)
			rig.speed(_then[2])
			_until = now + _then[1]
			_then = []
		elif not dying:
			var clip: String = WALK[stage - 1] if _speed > 0.4 else IDLE[stage - 1]
			rig.play(clip, 0.25)
			rig.speed(rig.pace(clip, _speed) if _speed > 0.4 else 1.0)
	if _run > now and _then.is_empty() and _speed < 1.0 and now > _run - 0.15:
		_until = now
	rig.advance(dt)
	_stand(dt)
	_tread(cam)
	_paint(now)
	_ring_of_stars(now)
	_bubble(dt)
	_drain(dt, now)
	if dying and ctx.fx and now >= _souls_at:
		_souls_at = now + 0.16
		_soul_wave += 1
		var level: Vector3 = z.pos + Vector3.UP * (0.6 + 0.55 * (_soul_wave % 5))
		ctx.fx.rise(level, Color("9fffee"), 8, 1.6)
		if _soul_wave % 5 == 0:
			ctx.fx.ring(level, 5.2, Color("9fffee"), 0.76)
	_water(now)

## Some clips push hands and feet through the floor: he is lifted until the lowest one stands on it. Not while the floor is open.
func _stand(dt: float) -> void:
	var want: float = 0.0
	if not dying and rig.clip not in ["rise", "die"] and rig.skel:
		var low: float = 9.0
		for i: int in TIPS.size():
			var b: int = rig.bone(TIPS[i])
			if b >= 0:
				low = minf(low, rig.skel.get_bone_global_pose(b).origin.y - float(TIP_LOW[i]))
		want = clampf(-low, 0.0, LIFT)
	_lift = lerpf(_lift, want, minf(1.0, dt * (22.0 if want > _lift else 7.0)))
	rig.position.y = _lift

## Dust and a small tremble when a foot comes down: twice per cycle.
func _tread(cam: Vector3) -> void:
	if rig.clip not in ["walk", "crawl", "walk3", "crawl_charge"]:
		_step = 0
		return
	var half: int = int(rig.at() / maxf(0.05, rig.secs(rig.clip)) * 2.0) + 1
	if half == _step:
		return
	_step = half
	var foot: Vector3 = rig.point("foot_l" if half == 1 else "foot_r")
	foot.y = z.pos.y
	if ctx.fx:
		ctx.fx.smoke(foot, Color("9a8fa6"), 4, 0.7, 1.0)
	var d: float = cam.distance_to(z.pos)
	if d < 22.0 and ctx.player:
		ctx.player.shake((0.16 if rig.clip != "crawl_charge" else 0.26) * (1.0 - d / 22.0))

func _paint(now: float) -> void:
	var since: float = now - _hit_t
	if since < 0.4 and since > 0.09:
		_hit_t = -9.0 if since > 0.35 else _hit_t
		rig.paint("flash", Color(0, 0, 0, 0))
	var glow := Color(0, 0, 0, 0)
	if _stun > now:
		glow = Color(1.0, 0.72, 0.1, 0.45 + 0.2 * sin(now * 8.0))
	elif angry:
		glow = Color(1.0, 0.16, 0.02, 0.5 + 0.3 * sin(now * 6.0))
	if glow != _glow:
		_glow = glow
		rig.paint("rim", glow)

var _glow := Color(0, 0, 0, 0)

func _ring_of_stars(now: float) -> void:
	_stars.visible = _stun > now
	if not _stars.visible:
		return
	_stars.global_position = rig.point("head") + Vector3.UP * 1.9
	for i: int in _stars.get_child_count():
		var a: float = now * 3.2 + i * TAU / _stars.get_child_count()
		var s: Node3D = _stars.get_child(i)
		s.position = Vector3(cos(a) * 1.5, sin(a * 2.0) * 0.16, sin(a) * 1.5)
		s.rotation.y = -a * 2.0

func _bubble(dt: float) -> void:
	var on: bool = not hearts.is_empty() and not dying
	_shell_k = move_toward(_shell_k, 1.0 if on else 0.0, dt * (2.0 if on else 5.0))
	_shell.visible = _shell_k > 0.01
	if not _shell.visible:
		return
	_shell_hit += dt
	_shell.position.y = 3.6
	_shell.scale = Vector3(4.6, 4.7, 4.6)
	_shell_mat.set_shader_parameter("power", _shell_k)
	_shell_mat.set_shader_parameter("hit", Vector4(_shell_at.x, _shell_at.y, _shell_at.z, _shell_hit))

func _drain(dt: float, now: float) -> void:
	if not _hole.visible:
		return
	_hole_k = move_toward(_hole_k, 1.0 if now < _hole_until else 0.0, dt * 1.6)
	if _hole_k <= 0.0:
		_hole.visible = false
		return
	_hole.scale = Vector3(4.6, 1.0, 4.6)
	_hole_mat.set_shader_parameter("open", smoothstep(0.0, 1.0, _hole_k))
	var hips: float = rig.point("hips").y - _hole.position.y
	_hole_mat.set_shader_parameter("waist", 0.42 if hips > -4.0 and hips < 3.4 else 0.0)
	if ctx.fx and Engine.get_process_frames() % 7 == 0:
		var a: float = randf() * TAU
		ctx.fx.burst(_hole.position + Vector3(sin(a), 0.1, cos(a)) * 3.4 * _hole_k, Color("bfeee2"), 3, 4.0, 0.14)

## The beams of stage three, at the height of a knee, and the water that feeds them out of the shower heads.
func _water(now: float) -> void:
	var on: bool = not _sweep.is_empty() and now >= _sweep["at"]
	if on and now > _sweep["end"]:
		_sweep = {}
		on = false
	if not on:
		if _jets[0].visible:
			for j: MeshInstance3D in _jets:
				j.visible = false
		return
	var n: int = _sweep["n"]
	var ang: float = float(_sweep["ang"]) + float(_sweep["w"]) * (now - float(_sweep["at"]))
	var open: float = clampf((now - float(_sweep["at"])) * 5.0, 0.0, 1.0)
	for i: int in 4:
		_jets[i].visible = i < n
		if i < n:
			_jets[i].global_transform = Transform3D(Basis(Vector3.UP, ang + i * TAU / n), z.pos + Vector3.UP * 0.36)
			_jet(_jets[i], float(_sweep["len"]), 0.27, open, 0.05)
	var mid: Vector3 = z.pos + Vector3.UP * 0.3
	for i: int in 2:
		var from: Vector3 = rig.point("tent_l" if i == 0 else "tent_r")
		var j: MeshInstance3D = _jets[4 + i]
		j.visible = true
		if from.distance_to(mid) > 0.2:
			j.look_at_from_position(from, from + (from - mid), Vector3.FORWARD if absf((mid - from).normalized().y) > 0.98 else Vector3.UP)
			_jet(j, from.distance_to(mid), 0.2, 1.0, 0.0)

func _jet(j: MeshInstance3D, length: float, wide: float, open: float, arc: float) -> void:
	j.set_instance_shader_parameter("len", length)
	j.set_instance_shader_parameter("wide", wide)
	j.set_instance_shader_parameter("open", open)
	j.set_instance_shader_parameter("arc", arc)
