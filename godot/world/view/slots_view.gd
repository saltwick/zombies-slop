class_name SlotsView
extends RefCounted
## One slot machine: lever, three reels that stop one after the other, chasing bulbs, a lamp on top and a sign with something dry on it.
## What it shows follows from ctx.G.reels and the event `slot`, so somebody who joins in the middle sees the same.

const FACE := TAU / 6.0                  # one symbol on a reel, tools/blender/props_fun.py
const REEL_X := 0.313
const REEL_AT := Vector3(0, 1.413 - 0.26, 0.262)
const SPEED := 15.0                      # radians a second
const FULL := Color("#ffd98a")

var ctx: Ctx
var id: String
var node: Node3D
var _row: Dictionary
var _props: PropsView
var _reels: Array[Node3D] = []
var _base: Array[Basis] = []
var _goal: Array[float] = [0.0, 0.0, 0.0]
var _sign: Label3D
var _beams: MeshInstance3D
var _lamp: OmniLight3D
var _s: String = "idle"
var _since: float = -99.0                # ctx.time when this state began
var _stops: Array = [1.0, 1.6, 2.3]
var _near: bool = false
var _stopped: int = 3
var _hum: int = 0                        # sound that runs: the reels or the siren
var _hum_key: String = ""
var _lit: int = -1
var _party: float = 0.0
var _home: Vector3

func _init(props: PropsView, row: Dictionary) -> void:
	ctx = props.ctx
	_props = props
	_row = row
	id = str(row["it"]["id"])
	node = row["node"]
	_home = node.position
	for i: int in 3:
		var holder: Node3D = props.model("slot_reel")
		holder.position = REEL_AT + Vector3((i - 1) * REEL_X, 0, 0)
		node.add_child(holder)
		var reel: Node3D = holder.find_child("reel", true, false)
		_reels.append(reel if reel else holder)
		_base.append(_reels[i].basis)
	_sign = WorldText.label(Data.text("slots_name"), 0.15, FULL, false, PropsView.TAG_REACH)
	_sign.position = Vector3(0, 1.96, 0.47)
	_sign.outline_size = 16
	_sign.width = 0.94 / _sign.pixel_size
	_sign.autowrap_mode = TextServer.AUTOWRAP_WORD
	node.add_child(_sign)
	var price := WorldText.label(Data.text("slots_price", {"n": int(Data.t("slots").get("cost", 5))}), 0.1, Color("#ec3947"), false, 9.0)
	price.position = Vector3(0, 0.24, 0.61)
	price.outline_size = 0
	node.add_child(price)
	var bin := MeshBin.new()
	for s: int in 3:                       # a finger of light, three times over or nobody sees it in a lit room
		bin.cone(Vector3.ZERO, 4.6, 0.06, 0.9, Color("#ffe27a"), 1.0, 0.0)
	bin.halo(Vector3.ZERO, 0.8, Color("#ffb03a"), 0.8, 0.0)
	bin.glow.set_material(props.mats.glow)
	var cone: Mesh = bin.glow.commit()
	_beams = MeshInstance3D.new()
	for s: int in 2:
		var arm := MeshInstance3D.new()
		arm.mesh = cone
		arm.rotation = Vector3(0, 0, PI * 0.5 * (1 if s == 0 else -1))
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beams.add_child(arm)
	_beams.position = Vector3(0, 2.32, 0)
	_beams.visible = false
	node.add_child(_beams)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("#ffd75e")
	_lamp.omni_range = 7.0
	_lamp.position = Vector3(0, 2.5, 1.0)
	_lamp.visible = false
	node.add_child(_lamp)
	ctx.on("g", func(_e: Dictionary) -> void: _state())
	ctx.on("slot", _on_slot)
	ctx.on("phase", func(e: Dictionary) -> void: if e.get("now") != "play": _quiet())
	ctx.on("welcome", func(_e: Dictionary) -> void:
		_quiet()
		_s = "")

func _symbol(k: Variant) -> float:
	return float((Data.t("slots").get("symbols", []) as Array).find(k)) * FACE

## The state everybody gets. Only acts on what I did not hear as an event: joined late, or dev.
func _state() -> void:
	var m: Dictionary = (ctx.G.get("reels", {}) as Dictionary).get(id, {})
	if m.is_empty():
		return
	var s: String = str(m["s"])
	if s == "spin" and _s != "spin":
		_near = bool(m.get("near", false))
		_stops = m.get("stops", _stops)
		_begin("spin", float(m["t"]))
		_stopped = 3 # no clunks for reels that stopped before I came
	elif s != _s:
		_begin(s, float(m["t"]))
	for i: int in 3:
		_goal[i] = _symbol(m["show"][i])

func _begin(s: String, ago: float = 0.0) -> void:
	_s = s
	_since = ctx.time - ago
	match s:
		"spin": _loop("slot_spin")
		"spit": _loop("slot_siren")
		_: _quiet()
	match s:
		"idle": _say(Data.text("slots_name"), FULL)
		"spin": _say(Data.text("slots_spin"), Color("#8ff0ea"))
		"spit": _say(Data.text("slots_win"), Color.WHITE)
		"rest": _say(Data.text("slots_rest"), Color("#ff9d8a"))

func _say(text: String, c: Color) -> void:
	_sign.text = text
	_sign.modulate = c

func _loop(key: String) -> void:
	if _hum_key == key:
		return
	_quiet()
	if ctx.audio:
		_hum = ctx.audio.loop(key, {"pos": node.global_position + Vector3.UP * 1.4})
		_hum_key = key

func _quiet() -> void:
	if _hum != 0 and ctx.audio:
		ctx.audio.stop(_hum, true)
	_hum = 0
	_hum_key = ""

func _sound(key: String, opts: Dictionary = {}) -> void:
	ctx.sound(key, {"pos": node.global_position + Vector3.UP * 1.3}.merged(opts))

func _on_slot(e: Dictionary) -> void:
	if str(e.get("id", "")) != id:
		return
	match str(e.get("a", "")):
		"pull":
			_stops = e["stops"]
			_near = bool(e.get("near", false))
			for i: int in 3:
				_goal[i] = _symbol(e["show"][i])
			_begin("spin")
			_stopped = 0
			_sound("slot_pull")
		"lose":
			_begin("sad")
			_say(Data.text("slots_near" if _near else "slots_lose"), Color("#d8cbb0"))
			_sound("slot_sad")
		"jackpot":
			_begin("spit")
			_sound("slot_jackpot")
			_party = 0.0
			if ctx.fx:
				ctx.fx.text3d(node.global_position + Vector3.UP * 2.9, Data.text("slots_jackpot"), FULL, 2.4)
		"spit":
			_sound("slot_spit", {"rate": randf_range(0.92, 1.12)})
			if ctx.fx:
				ctx.fx.sparks(node.to_global(Vector3(0, 0.62, 0.75)), FULL, 7)
		"end":
			_begin("rest")
			_sound("slot_end")
			if ctx.fx:
				ctx.fx.smoke(node.to_global(Vector3(0, 2.2, 0.2)), Color("#4a4170"), 10, 0.4, 0.8)

# ---- every frame

## How far a reel still is from its place `u` seconds before it stops. The last one of a near miss creeps.
static func behind(u: float, creep: bool) -> float:
	if not creep:
		return SPEED * u
	return 2.0 * u + 5.4 * u * u if u < 1.2 else 2.4 + 7.776 + SPEED * (u - 1.2)

func tick(t: float, _dt: float) -> void:
	var age: float = t - _since
	for i: int in 3:
		var a: float = _goal[i]
		if _s == "spin":
			var u: float = float(_stops[i]) - age
			if u > 0.0:
				a -= behind(u, _near and i == 2)
			else:
				a += sin(-u * 30.0) * 0.16 * exp(u * 11.0) # falls into place and shakes
				if _stopped == i:
					_stopped = i + 1
					if u > -0.4:
						_sound("slot_stop", {"rate": 1.0 + i * 0.07})
						if i == 1 and _near:
							_sound("slot_near")
		_reels[i].basis = _base[i] * Basis(Vector3.RIGHT, a)
	var pull: float = clampf(age / 0.16, 0.0, 1.0) * (1.0 - smoothstep(0.3, 0.75, age)) if _s == "spin" else 0.0
	_props._move(_row, "lever", Vector3.ZERO, Basis(Vector3.RIGHT, pull * 1.25))
	_bulbs(t, age)
	var party: bool = _s == "spit"
	_beams.visible = party
	_beams.rotation.y = t * 5.0
	_lamp.visible = party
	_lamp.light_energy = (2.2 + 1.4 * sin(t * 10.0)) * float(Settings.value("flashes"))
	_props._move(_row, "beacon", Vector3.ZERO, Basis(Vector3.UP, t * 5.0 if party else 0.0))
	node.position = _home + (Vector3(sin(t * 47.0), absf(sin(t * 31.0)), cos(t * 41.0)) * 0.012 if party else Vector3.ZERO)
	if party and t > _party and ctx.fx:
		_party = t + 0.8
		ctx.fx.confetti(node.to_global(Vector3(0, 2.4, 0.5)), 26)

## Two sets of bulbs that take turns, never more than three times a second. Out of order: one that cannot quite give up.
func _bulbs(t: float, age: float) -> void:
	var want: int = 0                      # bit 0 and 1: which set is lit, bit 2: the lamp on top
	match _s:
		"idle": want = 1 if fmod(t, 1.6) < 0.8 else 2
		"spin": want = 1 if fmod(t, 0.36) < 0.18 else 2
		"sad": want = 3 if age < 0.12 else 0
		"spit": want = 4 + (1 if fmod(t, 0.36) < 0.18 else 2)
		"rest": want = 1 if fmod(t, 3.7) < 0.12 else 0
	if want == _lit:
		return
	_lit = want
	for v: Array in [["bulbs0", 1], ["bulbs1", 2], ["beacon", 4]]:
		var part: MeshInstance3D = _row["parts"].get(v[0]) as MeshInstance3D
		if part:
			part.set_instance_shader_parameter("alive", 1.0 if want & int(v[1]) else 0.12)
