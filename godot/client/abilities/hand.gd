class_name SpellHand
extends Node3D
## My left hand while it casts: comes up from below with a silly thing in it, does the one move that spell needs, and goes back to the gun.
## No glowing signs on it, only the thing it holds. Poses and which spell uses what: data/spell_feel.json "hands" and "poses".

const ELBOW := Vector3(-0.34, -0.62, -0.02)
const REST := {"pos": [-0.26, -0.62, -0.28], "rot": [0.5, -0.1, 0.2]}

var ab: SpellCasting
var ctx
var model := HandModel.new("l")
var aura := SpellAura.new()
var swell: float = 1.0           # and how much bigger it is than usual
var gather: float = -1.0         # a spell that charges says how much there is in the hand, -1 = as usual
var held: Node3D = null
var _gadgets: Dictionary = {}
var _what: String = ""
var _t: float = 9.0              # since the last cast
var _secs: float = 0.4
var _row: Dictionary = {}
var _show_t: float = 0.0         # just chosen: held up for a moment
var _no: float = 0.0
var _pos := Vector3(-0.26, -0.62, -0.28)
var _rot := Vector3(0.5, -0.1, 0.2)
var _fov: float = 0.0
var _gone: float = 0.0           # seconds the thing stays away after it was thrown

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	name = "SpellHand"
	get_parent().remove_child(self)
	ctx.camera.add_child(self)
	add_child(model)
	add_child(aura)
	aura.setup(ab.vfx)
	model.wear("plain")
	model.set_pose("open")
	visible = false

func reset() -> void:
	_t = 9.0
	_show_t = 0.0
	_no = 0.0
	gather = -1.0
	swell = 1.0
	aura.reset()
	visible = false
	ab.hand_up = false

func _feel(id: String) -> Dictionary:
	return Data.row("spell_feel", "hands").get(id, {})

func _pose(id: String) -> Dictionary:
	return Data.row("spell_feel", "poses").get(id, REST)

func _hold(id: String) -> void:
	var want: String = str(_feel(id).get("gadget", ""))
	if want == _what:
		return
	if held:
		held.visible = false
	_what = want
	held = null
	if want == "":
		return
	if not _gadgets.has(want):
		var n: Node3D = ab.props.gadget(want)
		var at: Array = (Data.row("spell_feel", "grips").get(want, [0, 0, 0, 1.0]) as Array)
		n.position = Vector3(at[0], at[1], at[2])
		n.scale = Vector3.ONE * float(at[3])
		model.add_child(n)
		_gadgets[want] = n
		_fov = 0.0
	held = _gadgets[want]

func cast(id: String) -> void:
	_row = _feel(id)
	_hold(id)
	_t = 0.0
	_gone = 0.0
	_secs = float(_row.get("secs", 0.42))
	_show_t = 0.0

## What it held back flies now: the second half of the throw.
func release() -> void:
	_t = _secs * 0.16
	_gone = 0.0

func show_off(id: String) -> void:
	if _t > _secs:
		_row = _feel(id)
		_hold(id)
		_show_t = 0.7
		_gone = 0.0

func shrug() -> void:
	_no = 0.3

## World point that sits on the screen where the thing in the hand is.
func tip() -> Vector3:
	var p: Vector3 = global_transform * (_pos + Vector3(0.0, 0.05, -0.08)) if visible else ctx.camera.global_transform * Vector3(-0.2, -0.24, -0.5)
	return ctx.weapons.view.to_world(p) if ctx.weapons and ctx.weapons.get("view") else p

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func tick(dt: float) -> void:
	_t += dt
	_show_t = maxf(0.0, _show_t - dt)
	_no = maxf(0.0, _no - dt)
	var aiming: bool = ab.aim != ""
	var working: bool = ab.running != null
	var riding: bool = not working and not aiming and _t > _secs * 0.7 and ab.moves.mode == SpellMoves.RIDE
	if riding: # the hand stays out: it lays the ribbon
		_row = _feel("frost_shot")
		_hold("frost_shot")
		working = true
	if aiming and _t > _secs * 0.6:
		_row = _feel(ab.aim)
		_hold(ab.aim)
	elif working and not riding:
		_row = _feel(ab.running.spell)
		_hold(ab.running.spell)
	var up: bool = aiming or working or _t < _secs or _show_t > 0.0
	var to: Dictionary = REST
	var rate: float = 11.0
	var fingers: String = str(_row.get("hold", "fist"))
	if _t < _secs:
		var k: float = _t / _secs
		var anim: String = str(_row.get("anim", "throw"))
		to = _pose(anim + "_a") if k < 0.16 else _pose(anim + "_b")
		rate = 46.0 if k < 0.45 else 20.0
		if k > 0.7 and not working:
			to = REST
			rate = 12.0
		if k >= 0.16:
			fingers = str(_row.get("open", "open"))
		_gone = 0.35 if k >= 0.16 and _row.get("leaves", false) else _gone
	elif working:
		to = _pose(str(_row.get("work", "work")))
		rate = 16.0
		fingers = str(_row.get("open", fingers))
	elif aiming or _show_t > 0.0:
		to = _pose(str(_row.get("aim", "aim")))
		rate = 18.0
	_gone = maxf(0.0, _gone - dt)
	var e: float = 1.0 - exp(-dt * rate)
	_pos = _pos.lerp(_v(to["pos"]), e)
	_rot = _rot.lerp(_v(to["rot"]), e)
	visible = _pos.y > -0.6 and not ctx.player.dead and not ctx.player.free_cam
	ab.hand_up = up and _pos.y > -0.5
	if not visible:
		aura.reset()
		return
	model.set_pose(fingers)
	if held:
		held.visible = _gone <= 0.0
	var glove: String = str(ctx.me.get("gloves", "plain"))
	model.wear(glove)
	var fov: float = float(ctx.weapons.view.feel.get("view_fov", 54.0)) if ctx.weapons and ctx.weapons.get("view") and not ctx.weapons.view.feel.is_empty() else 54.0
	if fov != _fov:
		_fov = fov
		GunLook.set_view(fov)
		ab.props.glow_view.set_shader_parameter("view_fov", fov)
	aura.wear(str(_row.get("aura", "")))
	aura.size = lerpf(aura.size, swell, e)
	aura.want = 0.0
	if gather >= 0.0:
		aura.want = gather
	elif _t < _secs and _t < _secs * 0.4 or working and _row.has("work"):
		aura.want = 0.4 if riding else 1.0
	elif aiming or _show_t > 0.0:
		aura.want = 0.75
	if ab.input.channeling():
		aura.want = lerpf(0.20, 0.57, float(ctx.setting("flashes")))
	var b: float = ctx.player.bob
	var amp: float = ctx.player.move_amt
	var sway := Vector3(cos(b) * 0.006 * amp, sin(b * 2.0) * 0.006 * amp + sin(ab.clock * 1.8) * 0.003, 0.0)
	if working or aiming:
		sway += Vector3(sin(ab.clock * 31.0), cos(ab.clock * 27.0), 0.0) * 0.0012 * (1.0 + ab.running.t if working and not riding and not ab.input.channeling() else 1.0)
	var no: float = sin(_no * 42.0) * _no * 0.12
	model.transform = Transform3D(Basis.from_euler(_rot + Vector3(0.0, no * 3.0, 0.0)), _pos + sway + Vector3(no, 0.0, 0.0))
	model.aim(ELBOW, 0.85)
	aura.tick(dt, fov, model.position)
