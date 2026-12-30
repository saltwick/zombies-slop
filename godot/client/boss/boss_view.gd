class_name BossView
extends Node3D
## The big ones: THE ROTFATHER with his hearts, SUGAR CRASH, and everything they (and the spitters) throw or announce. Client module.
## Who does what comes from the events `boss`, `llama`, `slam`, `spit`; bodies are in rot_body.gd, heart_view.gd, llama_view.gd.

const VIOLET := Color("c86bff")

class Wave:
	extends RefCounted
	var node: MeshInstance3D
	var pos: Vector3
	var at: float
	var v: float
	var r: float

var ctx: Ctx
var danger := DangerMarks.new()
var globs := BossGlobs.new()
var rot: RotBody
var hearts: Array[HeartView] = []
var llamas: Array[LlamaView] = []
var cost: float = 0.0                 # ms of the last frame
var _waves: Array[Wave] = []
var _wave_pool: Array[MeshInstance3D] = []
var _conf: Dictionary = {}
var _mine: float = 0.0                # what I did to him within this second, to know when he shrugs it off
var _mine_t: float = 0.0
var _said_t: float = -9.0
var _dark: float = 1.0
var _dim_set: float = 1.0
var _lamp := OmniLight3D.new()
var _haze := MeshInstance3D.new()     # lit mist behind him as I see him: a dark body in front of a bright cloud

func setup(c: Ctx) -> void:
	ctx = c
	_conf = Data.t("boss")
	add_child(danger)
	danger.setup(ctx)
	add_child(globs)
	globs.setup(ctx, danger)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://client/boss/wave.gdshader")
	mat.render_priority = 5
	for i: int in 6:
		var m := MeshInstance3D.new()
		m.mesh = BossShapes.wave()
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3(-26, -1, -26), Vector3(52, 3, 52))
		m.visible = false
		add_child(m)
		_wave_pool.append(m)
	_lamp.light_color = Color("ffc98a")
	_lamp.omni_range = 13.0
	_lamp.shadow_enabled = false
	_lamp.visible = false
	add_child(_lamp)
	_haze_card()
	ctx.on("zspawn", func(e: Dictionary) -> void: _meet(e["z"]))
	ctx.on("zgone", func(e: Dictionary) -> void: _part(e["z"], false))
	ctx.on("zkilled", func(e: Dictionary) -> void: _part(e["z"], true))
	ctx.on("zhit", _on_hit)
	ctx.on("boss", _on_boss)
	ctx.on("llama", _on_llama)
	ctx.on("slam", _on_slam)
	ctx.on("spit", _on_spit)
	ctx.on("phase", func(_e: Dictionary) -> void: _wipe())
	ctx.on("welcome", func(_e: Dictionary) -> void: _wipe())
	for z: ZView in ctx.zombies.values():
		_meet(z)

func _meet(z: ZView) -> void:
	match z.type:
		"boss":
			if rot:
				rot.queue_free()
			rot = RotBody.new()
			add_child(rot)
			rot.setup(ctx, z)
			rot.hearts = hearts
			if z.state == E.ZS.SPAWN:
				rot.act({"a": "rise", "dur": float(_conf.get("intro", 4.5))})
		"heart":
			var h := HeartView.new()
			add_child(h)
			h.setup(ctx, z)
			hearts.append(h)
		"llama":
			var l := LlamaView.new()
			add_child(l)
			l.setup(ctx, z, danger, globs)
			if z.state == E.ZS.SPAWN:
				l.act({"a": "spawn"})
			llamas.append(l)

func _part(z: ZView, killed: bool) -> void:
	if rot and rot.z == z:
		if ctx.fx and killed:
			ctx.fx.gib(z.pos + Vector3.UP * 2.6, 34, 2.1)
			ctx.fx.rise(z.pos, Color("8feeff"), 48, 2.4)
			ctx.fx.explosion(z.pos + Vector3.UP * 2.6, 9.0, Color("8ff0c8"), 1.6, {"smoke": Color("7d9a72")})
			ctx.fx.burst(z.pos + Vector3.UP, Color("bfeee2"), 40, 9.0, 0.26)
			ctx.fx.shockwave(z.pos, 14.0, Color("bfeee2"), 1.0)
			ctx.fx.glare(Color("d8fff0"), 0.4, 0.5)
		rot.queue_free()
		rot = null
		danger.clear()
	for h: HeartView in hearts.duplicate():
		if h.z == z and not h.gone:
			if killed:
				h.burst()
				_fading.append(h)
			else:
				h.queue_free()
			hearts.erase(h)
	for l: LlamaView in llamas.duplicate():
		if l.z == z and not l.gone:
			if killed:
				l.burst()
			else:
				l.queue_free()
				llamas.erase(l)

var _fading: Array[HeartView] = []

func _wipe() -> void:
	danger.clear()
	globs.clear()
	for w: Wave in _waves:
		w.node.visible = false
		_wave_pool.append(w.node)
	_waves.clear()

# ---- events ----
func _on_boss(e: Dictionary) -> void:
	var a: String = str(e.get("a", ""))
	var wait: float = float(e.get("wait", 0.0))
	match a:
		"wave":
			_wave(e["pos"], wait, float(e.get("v", 11.0)), float(e.get("r", 24.0)))
		"stage", "shieldoff", "die":
			danger.clear()
			_wipe()
	if rot == null:
		return
	if a == "blocked":
		_blocked(int(e.get("by", -1)))
		return
	rot.act(e)
	match a:
		"swipe":
			danger.fan(rot.z, float(_conf["swipe"]["reach"]), wait)
		"charge":
			var length: float = float(e["len"])
			danger.lane(e["pos"], e["dir"], length + float(_conf["charge"]["reach"]), float(_conf["charge"]["reach"]) * 0.9, wait, length / 18.0)
		"sweep":
			danger.beams(rot.z, float(e["len"]), float(_conf["sweep"]["wide"]), int(e["n"]), float(e["ang"]), float(e["w"]), wait, float(e["dur"]))
		"pull":
			danger.whirl(rot.z, float(e["r"]), float(_conf["pull"]["bite"]), wait, float(e["dur"]))
		"rise", "die":
			_shake(0.7, 40.0, rot.z.pos)
		"scream", "stage":
			_scream(wait if a == "scream" else float(e.get("dur", 6.0)) - 0.45)

func _scream(wait: float) -> void:
	var who: RotBody = rot
	var tween := create_tween() # cancelled with this fight, even if the scene tree lives on
	tween.tween_interval(maxf(0.0, wait))
	tween.tween_callback(func() -> void:
		if is_instance_valid(who) and who == rot and ctx.fx:
			ctx.fx.shockwave(who.z.pos, 12.0, Color("ffd8a8"), 0.7)
			ctx.fx.ring(who.z.pos + Vector3.UP * 0.3, 17.0, Color("fff0c0"), 0.9)
			var mouth: Vector3 = who.rig.point("jaw")
			ctx.fx.smoke(mouth, Color("d9e6b0"), 7, 0.75, 1.3)
			ctx.fx.hoop(mouth, who.global_basis.z * 4.0, 2.4, Color("ffcb80"), 0.52)
			_shake(0.55, 45.0, who.z.pos))

func _on_llama(e: Dictionary) -> void:
	for l: LlamaView in llamas:
		if l.z.id == int(e.get("id", -1)) and not (e.get("a") == "spawn" and l.rig.clip == "spawn"):
			l.act(e)

## slam{pos, r, dur}: a circle that hurts when it is full. What does it depends on who is about.
func _on_slam(e: Dictionary) -> void:
	var pos: Vector3 = e["pos"]
	var r: float = float(e["r"])
	var secs: float = float(e.get("dur", 1.0))
	var rain: bool = e.get("rain", false)
	danger.circle(pos, r, secs, _slam_lands.bind(pos, r, rain))
	if rain:
		globs.fall(pos, secs, 1.0)

func _slam_lands(pos: Vector3, r: float, rain: bool) -> void:
	_shake(0.45, 16.0, pos)
	if ctx.fx == null:
		return
	ctx.fx.explosion(pos + Vector3.UP * 0.4, r * 0.9, Color("ff7a2e"), 0.9)
	ctx.fx.shockwave(pos, r * 1.15, Color("ff6a2a"), 0.5)
	ctx.fx.rubble(pos + Vector3.UP * 0.2, r, Color("6d6078"), 8)
	ctx.fx.dust(pos, Color("c2b4ac"), 7, r * 0.32, r * 0.14, 1.1)
	if rot and not rain: # the pipes under the floor give way: a column of what is in them
		for i: int in 4:
			ctx.fx.burst(pos + Vector3.UP * (0.3 + i * 0.9), Color("8fae3a") if i % 2 else Color("bfeee2"), 9, 5.0, 0.24)

func _on_spit(e: Dictionary) -> void:
	var z: ZView = ctx.zombies.get(int(e.get("id", -1)))
	var kind: String = {"llama": "sweet", "boss": "body"}.get(z.type if z else "", "goo")
	globs.spit(e, kind, {"sweet": 2.0, "body": float(_conf["throw"]["r"])}.get(kind, float(Data.row("ai", "spit").get("radius", 1.8))))

## A ring that starts under him after `wait` and has to be jumped.
func _wave(pos: Vector3, wait: float, v: float, r: float) -> void:
	if _wave_pool.is_empty():
		return
	var w := Wave.new()
	w.node = _wave_pool.pop_back()
	w.pos = pos
	w.at = ctx.time + wait
	w.v = v
	w.r = r
	_waves.append(w)

func _on_hit(e: Dictionary) -> void:
	var id: int = int(e.get("id", -1))
	for h: HeartView in hearts:
		if h.z.id == id:
			h.hurt()
			return
	for l: LlamaView in llamas:
		if l.z.id == id:
			l.hurt()
			return
	if rot == null or rot.z.id != id:
		return
	var by: int = int(e.get("by", -1))
	var soaked: bool = by == ctx.my_id and _soaks(float(e.get("n", 0)))
	rot.hurt(false, soaked, _shooter(by))
	if soaked:
		_tell("boss_soaked", Color("aab2c6"))

## A bullet into the shield. The sim reports these on their own, a hit without damage makes no zhit.
func _blocked(by: int) -> void:
	rot.hurt(true, false, _shooter(by))
	if by == ctx.my_id:
		_tell("boss_blocked", Color("f6dcff")) # pale, the shield behind it is violet

func _shooter(by: int) -> Vector3:
	return ctx.player.eye_pos() if by == ctx.my_id else (ctx.players[by].pos if ctx.players.has(by) else rot.z.pos + Vector3.UP * 9.0)

func _tell(key: String, tone: Color) -> void:
	if ctx.fx and ctx.time - _said_t > 1.6: # between him and me, below the big titles
		_said_t = ctx.time
		var to_me: Vector3 = (ctx.player.pos - rot.z.pos).limit_length(4.4)
		ctx.fx.text3d(rot.z.pos + Vector3(to_me.x, 1.7, to_me.z), Data.text(key), tone, 0.9)

## More than my fair share within a second hardly counts (data/boss.json soak). The server decides, this only shows it.
func _soaks(n: float) -> bool:
	if ctx.time - _mine_t > 1.0:
		_mine_t = ctx.time
		_mine = 0.0
	_mine += n
	var g: Dictionary = ctx.G["boss"]
	return _mine > float(g.get("max", 1)) / maxf(1.0, (ctx.G.get("players", []) as Array).size()) / float(_conf["soak"]["fair"])

func _shake(amount: float, reach: float, at: Vector3) -> void:
	if ctx.player and ctx.camera:
		var d: float = ctx.camera.global_position.distance_to(at)
		if d < reach:
			ctx.player.shake(amount * (1.0 - d / reach))

# ---- every frame ----
func _process(dt: float) -> void:
	if ctx == null:
		return
	var t0: int = Time.get_ticks_usec()
	if rot:
		rot.update(dt)
	var chest: Vector3 = rot.rig.point("chest") if rot and not hearts.is_empty() else Vector3.ZERO
	for h: HeartView in hearts:
		h.update(dt, chest if rot else h.z.pos)
	for i: int in range(_fading.size() - 1, -1, -1):
		if _fading[i].update(dt, chest):
			_fading[i].queue_free()
			_fading.remove_at(i)
	for i: int in range(llamas.size() - 1, -1, -1):
		if llamas[i].update(dt):
			llamas[i].queue_free()
			llamas.remove_at(i)
	_run_waves()
	_light(dt)
	_behind_him()
	cost = (Time.get_ticks_usec() - t0) * 0.001

func _haze_card() -> void:
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	fade.width = 128
	fade.height = 128
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	fade.gradient.colors = PackedColorArray([Color(0.62, 0.36, 0.15), Color(0.3, 0.15, 0.06), Color.BLACK])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = fade
	m.disable_fog = true
	m.render_priority = -20
	var q := QuadMesh.new()
	q.size = Vector2(17.0, 13.0)
	q.material = m
	_haze.mesh = q
	_haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_haze.visible = false
	add_child(_haze)

func _behind_him() -> void:
	_haze.visible = rot != null and ctx.camera != null and rot.visible
	if not _haze.visible:
		return
	var mid: Vector3 = rot.z.pos + Vector3.UP * 3.2
	var way: Vector3 = ((mid - ctx.camera.global_position) * Vector3(1, 0, 1)).normalized()
	_haze.global_position = mid + way * 2.6
	_haze.rotation = Vector3(0, atan2(-way.x, -way.z), 0)

func _run_waves() -> void:
	for i: int in range(_waves.size() - 1, -1, -1):
		var w: Wave = _waves[i]
		var r: float = w.v * (ctx.time - w.at)
		if r > w.r:
			w.node.visible = false
			_wave_pool.append(w.node)
			_waves.remove_at(i)
			continue
		if r > 0.0 and not w.node.visible:
			w.node.visible = true
			w.node.set_instance_shader_parameter("gain", ctx.fx.exposure() if ctx.fx else 1.0)
			w.node.position = w.pos + Vector3.UP * 0.02
			_shake(0.5, 30.0, w.pos)
		if r > 0.0:
			w.node.set_instance_shader_parameter("reach", r)
			w.node.set_instance_shader_parameter("left", clampf((w.r - r) / 3.0, 0.0, 1.0))

## He turns the lights down (`dark` of each stage). The room dims, a lamp comes along with me so that the floor in front of me stays readable.
func _light(dt: float) -> void:
	var g: Variant = ctx.G.get("boss")
	var dark: float = float(g.get("dark", 0.0)) if g is Dictionary and rot else 0.0
	_dark = move_toward(_dark, 1.0 - dark * 0.8, dt * 0.45)
	if absf(_dark - _dim_set) > 0.004 or (_dark == 1.0 and _dim_set != 1.0):
		_dim_set = _dark
		if ctx.world and ctx.world.get("lights"):
			ctx.world.lights.set_dim(_dark)
	_lamp.visible = _dark < 0.75
	if _lamp.visible and ctx.camera:
		_lamp.position = ctx.camera.global_position + Vector3.UP * 0.5 - ctx.camera.global_basis.z * 1.5
		_lamp.light_energy = (0.75 - _dark) * 3.4
