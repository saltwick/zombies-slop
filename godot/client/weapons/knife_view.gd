class_name KnifeView
extends Node3D
## The knife in my right hand, child of the camera. Plays draw, slash, stab and inspect tracks of data/knife_anims.json, holds the frame
## where the blade lands, and leaves a light trail. Port of the view half of client/knives.js.

const HAND := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))   # the glove wraps a standing handle, a knife handle lies
const ELBOW := Vector3(0.36, -0.60, 0.0)
const FOREARM := Vector3(0.30, 0.0, 0.34)          # which way the glove's forearm leaves, seen along the handle
const TRAIL := 14
const POSES := {"fist": "grip", "pinch": "point", "open": "open", "ring": "grip", "point": "point"}

static var _tracks: Dictionary = {}

var ctx
var act: String = "idle"
var id: String = ""
var arm := Node3D.new()
var hand := HandModel.new("r")
var knife: Node3D = null

var _keys: Array[PackedFloat32Array] = []
var _t: float = 0.0
var _dur: float = 1.0
var _side: int = 1
var _rare: bool = false
var _quick: bool = false
var _impact: String = ""
var _on_contact: Callable
var _contact: float = 0.0
var _stop: float = 0.0             # hit stop still to hold
var _beat: int = 0
var _pose := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
var _sway := Vector2.ZERO
var _py: float = 0.0
var _pp: float = 0.0
var _hand_turn: float = 0.0
var _trail := MeshInstance3D.new()
var _strip := ImmediateMesh.new()
var _trail_mat := ShaderMaterial.new()
var _tint := Color.WHITE
var _tip: Vector3

var busy: bool:
	get: return act == "slash" or act == "stab"

func setup(ctx_) -> void:
	ctx = ctx_
	name = "KnifeView"
	add_child(arm)
	arm.add_child(hand)
	hand.set_pose("grip")
	_trail_mat.shader = preload("res://client/weapons/shaders/knife_trail.gdshader")
	_trail.mesh = _strip
	_trail.material_override = _trail_mat
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.extra_cull_margin = 4.0
	add_child(_trail)
	visible = false
	Data.reloaded.connect(func() -> void: _tracks.clear())

static func table(key: String) -> Variant:
	return Data.t("knife_anims").get(key)

static func track(key: String) -> Array[PackedFloat32Array]:
	if not _tracks.has(key):
		var rows: Variant = table(key)
		_tracks[key] = GunMotion.compile(rows if rows is Array else [])
	return _tracks[key]

func _hold(k: String) -> void:
	if k == id:
		return
	if knife:
		knife.queue_free()
	id = k
	knife = KnifeModels.make(k, true)
	arm.add_child(knife)
	_tip = KnifeModels.tip(knife) * (Vector3(1, 1, -1) if KnifeModels.reverse(k) else Vector3.ONE)
	var c: Dictionary = Data.row("knives", k)
	_tint = GunLook.tier_color({"grey": "common", "blue": "rare", "purple": "epic", "pink": "toon", "gold": "bananas"}.get(str(c.get("rarity", "grey")), "common")).lerp(Color.WHITE, 0.45)
	_fov()

func _fov() -> void:
	var f: float = float(table("view_fov")) if table("view_fov") != null else 62.0
	GunLook.set_view(f)
	_trail_mat.set_shader_parameter("view_fov", f)

func play(k: String, a: String, quick: bool = false, rare: bool = false) -> void:
	_hold(k)
	act = a
	_quick = quick
	_rare = rare
	_t = 0.0
	_beat = 0
	_stop = 0.0
	_impact = ""
	_on_contact = Callable()
	var cd: float = float(Data.row("knives", id).get("cooldown", 0.6))
	var rev: bool = KnifeModels.reverse(id)
	_dur = 1.0
	_keys = []
	match a:
		"slash":
			_side = 1 - _side
			_keys = track(("slash_reverse_%d" if rev else "slash_%d") % _side)
			_dur = minf(0.4, cd) if quick else cd * 0.86
		"stab":
			_keys = track("stab_reverse" if rev else "stab")
			_dur = 0.405 + cd * 0.55
		"inspect":
			_keys = track(("rare_" if rare else "inspect_") + id)
			_dur = float((table("inspect_secs") as Dictionary).get(id, 3.0))
		"draw":
			_keys = track("draw_claw" if rev else ("draw_" + id if table("draw_" + id) != null else "draw_spin"))
			_dur = float((table("draw_secs") as Dictionary).get(id, 0.7))
	_contact = 0.23 if a == "stab" else _dur * _at()

func _at() -> float:
	return float(table("contact"))

func cancel_inspect() -> void:
	if act == "inspect":
		play(id, "idle")

## What the running swing meets: body, wall or miss. fx runs when the blade gets there.
func impact(kind: String, fx: Callable = Callable()) -> void:
	if busy:
		_impact = kind
		_on_contact = fx

## For pictures: stand still at k of an action.
func freeze(k: String, a: String, at: float, side: int = 0, rare: bool = false) -> void:
	_side = 1 - side
	play(k, a, false, rare)
	_t = at * _dur

func phase() -> float:
	if not busy:
		return clampf(_t / _dur, 0.0, 1.0)
	var c: float = _at()
	return c * _t / _contact if _t <= _contact else c + (1.0 - c) * (_t - _contact) / (_dur - _contact)

func _advance(dt: float) -> void:
	if act == "idle" or dt <= 0.0:
		return
	if _t < _contact and _t + dt >= _contact and _impact != "":
		var hard: bool = act == "stab"
		var wall: bool = _impact == "wall"
		var hit: bool = _impact != "miss"
		if hit:
			_stop = 0.052 if wall else (0.047 if hard else 0.032)
		ctx.player.kick((0.85 if hard else 0.39) * (1.32 if wall else (1.0 if hit else 0.53)), 0.13 if hard else (-0.85 if _side == 1 else 0.85))
		ctx.player.shake((0.15 if hard else 0.08) * (1.25 if wall else (1.0 if hit else 0.4)))
		if _on_contact.is_valid():
			_on_contact.call()
		if _quick:
			_dur -= _stop # done before the gun comes back
		dt -= _contact - _t
		_t = _contact
	var held: float = minf(_stop, dt)
	_stop -= held
	_t += dt - held
	if _t >= _dur:
		play(id, "idle")

## Where the fist is and how it is turned at u of a track, in camera space.
func arm_at(keys: Array[PackedFloat32Array], u: float) -> Transform3D:
	var c: float = _at()
	var rest: Array = table("rest_reverse" if KnifeModels.reverse(id) else "rest_forward")
	if _impact == "wall" and u > c and not keys.is_empty(): # the wall throws the blade back
		GunMotion.sample(keys, lerpf(c, 0.27, GunMotion.gate(u, c, 0.56)), _pose)
		var home: float = GunMotion.gate(u, 0.56, 1.0)
		for j: int in range(1, 7):
			_pose[j] = lerpf(_pose[j], float(rest[j - 1]), home)
	elif not keys.is_empty():
		GunMotion.sample(keys, u, _pose)
	else:
		for j: int in range(1, 7):
			_pose[j] = float(rest[j - 1])
	var bounce: float = GunMotion.windowed(u, c, 0.89, 0.12) if _impact == "wall" else 0.0
	var lower: float = 1.0 - GunMotion.windowed(u, 0.0, 0.99, 0.205) if _quick else 0.0
	var at := Vector3(_pose[1], _pose[2] - 39.0 * lower + 3.0 * bounce, _pose[3] + 6.0 * bounce) * 0.01
	var turn := Basis(Vector3.BACK, deg_to_rad(_pose[4] - 90.0 - 13.0 * bounce)) * Basis(Vector3.RIGHT, deg_to_rad(_pose[5]))
	return Transform3D(turn * Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)) * Basis(Vector3.BACK, deg_to_rad(_pose[6])), at)

func update(dt: float, k: String, show: bool) -> void:
	if not show:
		if visible and act != "idle":
			play(id, "idle")
		visible = false
		return
	if not visible:
		visible = true
		_hand_turn = 0.0
		hand.wear(str(ctx.me.get("gloves", "plain")))
		_hold(k)
		_fov()
	if k != id:
		play(k, "idle")
	if hand.glove != str(ctx.me.get("gloves", "plain")):
		hand.wear(str(ctx.me.get("gloves", "plain")))
		_fov()
	_advance(dt)
	_carry(dt)
	var u: float = phase()
	arm.transform = arm_at(_keys, u)
	if act == "inspect": # closer to the eye
		arm.position.z *= 1.0 - (0.13 if id in ["flip", "gut", "butterfly", "karambit", "gold"] else 0.06) * GunMotion.windowed(u, 0.0, 1.0, 0.15)
	var grip: String = KnifeModels.move(knife, id, act, clampf(_t / _dur, 0.0, 1.0), _rare)
	hand.set_pose(POSES[grip])
	_turn_hand(dt)
	_draw_trail(u)
	_beats(u)

func _carry(dt: float) -> void: # steps and turning
	var p = ctx.player
	var move: float = minf(1.0, Vector2(p.vel.x, p.vel.z).length() / 5.0) * (1.0 if p.on_ground else 0.15)
	_sway = _sway.lerp(Vector2(clampf(wrapf(p.yaw - _py, -PI, PI), -0.06, 0.06), clampf(p.pitch - _pp, -0.06, 0.06)), 1.0 - exp(-12.0 * dt))
	_py = p.yaw
	_pp = p.pitch
	var calm: float = 1.0 if act == "idle" else 0.35
	var ph: float = p.bob
	position = Vector3(_sway.x * 0.5 + 0.014 * move * calm * cos(ph), 0.009 * move * calm * sin(ph * 2.0) + 0.004 * sin(float(ctx.time) * 2.2) - _sway.y * 0.4 - (0.03 * move if p.sprint and act == "idle" else 0.0), 0.0)
	rotation = Vector3(_sway.y, _sway.x, 0.02 * move * sin(ph))

## The glove turns round the handle so the forearm runs back to the elbow.
func _turn_hand(dt: float) -> void:
	var h: Basis = arm.basis * HAND
	var to: Vector3 = h.inverse() * (ELBOW - arm.position)
	var want: float = clampf(wrapf(atan2(to.x, to.z) - atan2(FOREARM.x, FOREARM.z), -PI, PI), -2.6, 2.6)
	_hand_turn = want if _hand_turn == 0.0 else lerp_angle(_hand_turn, want, 1.0 - exp(-16.0 * dt))
	hand.basis = HAND * Basis(Vector3.UP, _hand_turn)
	hand.aim(arm.transform.affine_inverse() * ELBOW, 0.35) # and the wrist gives a little

func _beats(u: float) -> void:
	if act != "inspect":
		return
	var list: Variant = (table("beats") as Dictionary).get("alternate" if _rare and id == "butterfly" else id)
	if list == null or (_rare and id == "falchion") or _beat >= (list as Array).size() or u < float(list[_beat]):
		return
	_beat += 1
	ctx.sound("knifeSpin" if id in ["karambit", "gold", "falchion", "gut"] else "knifeFlick", {"vol": 0.43, "rate": randf_range(0.95, 1.13)})

## Samples the real path between frames, so the arc is smooth at any frame rate.
func _draw_trail(u: float) -> void:
	_strip.clear_surfaces()
	_trail.visible = busy
	if not busy:
		return
	var heavy: bool = act == "stab"
	var from: float = 0.27 if heavy else 0.17
	var to: float = 0.38 if _impact == "wall" else (0.43 if heavy else 0.525)
	var light: float = GunMotion.windowed(u, from, to + 0.115, 0.097)
	if light <= 0.0:
		return
	var a: Vector3 = _tip
	var b := Vector3(0.0, a.y * 0.32, a.z * 0.45)
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in TRAIL:
		var f: float = i / float(TRAIL - 1)
		var at: Transform3D = arm_at(_keys, maxf(from, minf(to, u) - f * (0.091 if heavy else 0.152)))
		var glow: float = light * pow(1.0 - f, 1.65)
		_strip.surface_set_color(Color(_tint, 0.42 * glow))
		_strip.surface_add_vertex(at * a)
		_strip.surface_set_color(Color(_tint, 0.004 * glow))
		_strip.surface_add_vertex(at * b)
	_strip.surface_end()
