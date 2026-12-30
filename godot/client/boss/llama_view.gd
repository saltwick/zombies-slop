class_name LlamaView
extends Node3D
## SUGAR CRASH: the pinata llama of the browser game, four and a half metres. Runs, stomps, spits sweets, gets furious, bursts.

const HIGH := 4.6
const STOMP_R := 6.0
const CANDY := BossGlobs.SWEETS # its paper, and the gold from its chest

var ctx: Ctx
var danger: DangerMarks
var globs: BossGlobs
var z: ZView
var rig: CharRig
var gone: bool = false
var mad: bool = false
var _until: float = 0.0
var _next: String = ""
var _next_secs: float = 0.0
var _speed: float = 0.0
var _last: Vector3
var _flash: float = -9.0
var _dead: float = 0.0
var _step: int = 0
var _drip: float = 0.0

func setup(c: Ctx, view: ZView, marks: DangerMarks, thrown: BossGlobs) -> void:
	globs = thrown
	ctx = c
	z = view
	danger = marks
	rig = CharRig.make(["llama"], ctx.world, HIGH)
	add_child(rig)
	for skin: MeshInstance3D in rig.skins: # bright paper and black hooves: the warm lamp the other big ones get from behind would bleach both
		var mat := skin.get_surface_override_material(0) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("back_light", Vector3(0.13, 0.07, 0.2))
			mat.set_shader_parameter("self_light", 0.24)
	_last = z.pos
	position = z.pos
	rotation.y = z.yaw
	rig.play("idle", 0.0)

func _hold(clip: String, secs: float, rate: float = 1.0) -> void:
	rig.play(clip, 0.12, true)
	rig.speed(rate)
	_until = ctx.time + secs
	_next = ""

func act(e: Dictionary) -> void:
	match str(e.get("a", "")):
		"spawn":
			_hold("spawn", rig.secs("spawn"))
			if ctx.fx:
				ctx.fx.confetti(z.pos + Vector3.UP * 2.0, 50, CANDY)
				ctx.fx.smoke(z.pos, Color("ffb3dc"), 14, 1.8, 2.2)
				ctx.fx.shockwave(z.pos, 5.0, Color("ff7ac0"), 0.7)
		"stomp": _hold("stomp", rig.secs("stomp"))
		"spit": _hold("spit", rig.secs("spit"))
		"charge":
			var to: Vector3 = e["pos"]
			var way: Vector3 = to - z.pos
			way.y = 0.0
			var wait: float = float(e.get("wait", 0.65 if mad else 0.9))
			var secs: float = way.length() / (18.0 if mad else 15.0)
			_hold("charge_wind", wait)
			_next = "charge"
			_next_secs = secs
			if way.length() > 0.5:
				danger.lane(z.pos, way.normalized(), way.length() + 1.0, 2.0, wait, secs)

func hurt() -> void:
	if ctx.time - _flash > 0.34:
		_flash = ctx.time
		rig.paint("flash", Color(1, 1, 1, 0.55))
		if ctx.fx:
			ctx.fx.confetti(rig.point("chest"), 5)

## Everything it ate comes out at once.
func burst() -> void:
	gone = true
	rig.paint("rim", Color(0, 0, 0, 0))
	rig.play("burst", 0.05, true)
	rig.speed(1.0)

func update(dt: float) -> bool:
	var now: float = ctx.time
	if gone:
		return _go(dt)
	var p: Vector3 = z.pos
	position = p
	rotation.y = z.yaw
	var v: float = Vector2(p.x - _last.x, p.z - _last.z).length() / maxf(dt, 0.001)
	_speed = lerpf(_speed, minf(v, 25.0), minf(1.0, dt * 10.0))
	_last = p
	if z.hp < 35 and not mad:
		mad = true
		_hold("sugar_rush", rig.secs("sugar_rush"))
		if ctx.fx:
			ctx.fx.confetti(p + Vector3.UP * 3.0, 40)
	if now >= _until:
		if _next != "":
			rig.play(_next, 0.08)
			rig.speed(rig.pace(_next, 18.0 if mad else 15.0))
			_until = now + _next_secs
			_next = ""
		else:
			var clip: String = "idle"
			if z.state == E.ZS.STUN:
				clip = "stun"
			elif z.state == E.ZS.ATTACK:
				clip = "attack"
			elif _speed > 3.4:
				clip = "run"
			elif _speed > 0.3:
				clip = "walk"
			rig.play(clip, 0.18)
			rig.speed(rig.pace(clip, _speed))
	if z.status & 4:
		rig.speed(0.0)
	if ctx.camera:
		rig.far(ctx.camera.global_position.distance_to(p) * 0.8)
	rig.advance(dt)
	_looks(dt, now)
	return false

func _looks(dt: float, now: float) -> void:
	if _flash > 0.0 and now - _flash > 0.09:
		rig.paint("flash", Color(0, 0, 0, 0))
		_flash = _flash if now - _flash < 0.34 else -9.0
	if mad:
		rig.paint("rim", Color(1.0, 0.2, 0.05, 0.6 + 0.3 * sin(now * 9.0)))
		_drip -= dt
		if _drip <= 0.0 and ctx.fx: # it cannot hold them in any more
			_drip = 0.12
			ctx.fx.burst(rig.point("chest") + Vector3(randf() - 0.5, 0.0, randf() - 0.5), CANDY.pick_random(), 1, 2.5, 0.13)
	var half: int = int(rig.at() / maxf(0.05, rig.secs(rig.clip)) * 2.0) if rig.clip in ["walk", "run", "charge"] else -1
	if half != _step and half >= 0 and ctx.camera:
		var d: float = ctx.camera.global_position.distance_to(z.pos)
		if ctx.fx and rig.clip != "walk":
			ctx.fx.smoke(z.pos, Color("d8b8d0"), 3, 0.8, 1.0)
		if d < 14.0 and ctx.player:
			ctx.player.shake(0.1 * (1.0 - d / 14.0))
	_step = half

func _go(dt: float) -> bool:
	var was: float = _dead
	_dead += dt
	rig.advance(dt)
	var pop: float = 0.62
	if was < pop and _dead >= pop:
		rig.visible = false
		globs.shower(z.pos + Vector3.UP * 2.4, 26)
		if ctx.fx:
			var mid: Vector3 = z.pos + Vector3.UP * 2.4
			for i: int in CANDY.size():
				ctx.fx.burst(mid, CANDY[i], 16, 8.0 + i, 0.2)
			ctx.fx.explosion(mid, 6.0, Color("ff5fc0"), 1.3, {"smoke": Color("ffc6ea"), "soot": false, "chunks": 0})
			for i: int in 5:
				var a: float = TAU * i / 5.0
				ctx.fx.confetti(mid + Vector3(cos(a), 0.2 * i, sin(a)) * 1.25, 18, CANDY)
			ctx.fx.shockwave(z.pos, 8.0, Color("ff7ac0"), 0.8)
			ctx.fx.smoke(mid, Color("ffc6e6"), 6, 1.3, 2.0)
		if ctx.player and ctx.camera and ctx.camera.global_position.distance_to(z.pos) < 25.0:
			ctx.player.shake(0.5)
	elif was < pop:
		rig.scale = Vector3.ONE * (1.0 + 0.25 * pow(_dead / pop, 3.0)) # swells before it goes
	return _dead > pop + 0.2
