class_name MachineView
extends RefCounted
## Buttons and pumps of the resort's machines: the button goes in, the wheel turns while somebody works it, needle and lamps say how things are.
## Lamps have a shape each: red cross = nothing works, amber square = wait, green disc = go. States from ctx.G.pumps and ctx.G.surges, so late joiners see them right.

const LEVEL := {"off": 0.0, "wait": 0.5, "go": 1.0}
const LAMPS: Array[Color] = [Color("#ff2f3a"), Color("#ffa414"), Color("#22e05a")]
const TAG := {"wave": 2.55, "steam": 2.75, "blue": 2.75, "boiler": 2.75}

var ctx: Ctx
var id: String
var _props: PropsView
var _row: Dictionary
var _what: String
var _pump: bool
var _s: String = ""                    # off, wait, go
var _needle: float = 0.0
var _spin: float = 0.0
var _press: float = 0.0
var _hands: Dictionary[int, bool] = {} # who is at the wheel
var _turn_h: int = 0                   # sounds that run
var _run_h: int = 0
var _look: float = 0.0

func _init(props: PropsView, row: Dictionary) -> void:
	ctx = props.ctx
	_props = props
	_row = row
	var it: Dictionary = row["it"]
	id = str(it["id"])
	_pump = it["kind"] == "pump"
	_what = str(it.get("pump" if _pump else "surge", ""))
	var y: float = TAG.get(_what, 2.6)
	var cost: float = float(Data.row("surges", _what).get("cost", 0)) if not _pump else 0.0
	props._tag(row, Data.text("sign_pump_" + _what if _pump else "sign_" + _what), cost, Vector3(0, y, 0.3), Color(str(Data.row("pumps", _what).get("color", "#ffd45e"))) if _pump else Color("#ffd45e"))
	for i: int in 3:                   # each its own colour: the models share one white glow
		var lamp: MeshInstance3D = row["parts"].get("lamp%d" % i) as MeshInstance3D
		if lamp:
			var m: ShaderMaterial = props.mats.make("prop")
			m.set_shader_parameter("tint", LAMPS[i])
			m.set_shader_parameter("emit", LAMPS[i])
			m.set_shader_parameter("emit_gain", 0.9)
			lamp.material_override = m
	ctx.on("g", func(_e: Dictionary) -> void: _read())
	ctx.on("crank", _on_crank)
	ctx.on("pump", _on_pump)
	ctx.on("surge", _on_surge)
	ctx.on("welcome", func(_e: Dictionary) -> void: _quiet())
	ctx.on("phase", func(_e: Dictionary) -> void: _quiet())
	_read()

func _read() -> void:
	var on: bool = bool(ctx.G.get("power", false))
	var pumps: Dictionary = ctx.G.get("pumps", {})
	var s: String = "off"
	if _pump:
		s = "go" if pumps.get(id, false) else ("wait" if on else "off")
	elif on and pumps.get(str(_row["it"].get("feed", "")), true):
		s = "go" if str((ctx.G.get("surges", {}) as Dictionary).get(id, {}).get("s", "ready")) == "ready" else "wait"
	if s == _s:
		return
	_s = s
	for i: int in 3:
		var lamp: MeshInstance3D = _row["parts"].get("lamp%d" % i) as MeshInstance3D
		if lamp:
			lamp.set_instance_shader_parameter("alive", 1.0 if i == ["off", "wait", "go"].find(s) else 0.06)

func _at() -> Vector3:
	return (_row["node"] as Node3D).global_position + Vector3.UP * 1.3

func _on_crank(e: Dictionary) -> void:
	var pid: int = int(e.get("pid", 0))
	if e.get("on", false) and str(e.get("id", "")) == id:
		_hands[pid] = true
	else:
		_hands.erase(pid)
	var turning: bool = not _hands.is_empty()
	if turning and _turn_h == 0 and ctx.audio:
		_turn_h = ctx.audio.loop("crank_turn", {"pos": _at()})
	elif not turning and _turn_h != 0:
		ctx.audio.stop(_turn_h, true)
		_turn_h = 0

func _on_pump(e: Dictionary) -> void:
	if _pump and str(e.get("id", "")) == id:
		ctx.sound("boiler_start" if _what == "boiler" else "pump_start", {"pos": _at()})
		if ctx.fx:
			ctx.fx.smoke(_at() + Vector3.UP * 0.8, Color("#e8f2f4"), 10, 0.5, 0.9)

func _on_surge(e: Dictionary) -> void:
	if str(e.get("id", "")) == id and str(e.get("a", "")) == "warn":
		_press = 0.5
		if not _pump and _row["parts"].has("button"):
			ctx.sound("slot_pull", {"pos": _at(), "rate": 0.7})

func _quiet() -> void:
	_hands.clear()
	for h: int in [_turn_h, _run_h]:
		if h != 0 and ctx.audio:
			ctx.audio.stop(h, true)
	_turn_h = 0
	_run_h = 0

func tick(t: float, dt: float) -> void:
	var runs: bool = _pump and _s == "go"
	var work: bool = not _hands.is_empty()
	var s: String = str((ctx.G.get("surges", {}) as Dictionary).get(id, {}).get("s", ""))
	var busy: bool = s == "warn" or s == "run"
	_needle = move_toward(_needle, (1.0 if runs else (0.8 if work else 0.0)) if _pump else (1.0 if busy else LEVEL[_s] * 0.8), dt * (0.35 if work else 0.9))
	_props._move(_row, "needle", Vector3.ZERO, Basis(Vector3.BACK, lerpf(2.1, -2.1, _needle) + (sin(t * 23.0) * 0.05 if runs or busy else 0.0)))
	_spin += dt * (4.2 if work else (0.5 if runs else 0.0))
	_props._move(_row, "wheel", Vector3.ZERO, Basis(Vector3.BACK, -_spin))
	_press = maxf(0.0, _press - dt)
	_props._move(_row, "button", Vector3(0, 0, -0.07 * smoothstep(0.0, 0.12, _press)))
	_props._move(_row, "beacon", Vector3.ZERO, Basis(Vector3.UP, t * 5.0) if busy else Basis.IDENTITY)
	var beacon: MeshInstance3D = _row["parts"].get("beacon") as MeshInstance3D
	if beacon:
		beacon.set_instance_shader_parameter("alive", (0.6 + 0.4 * sin(t * 9.0)) if busy else 0.12)
	_look -= dt
	if _look <= 0.0 and _pump:
		_look = 0.5
		_hum(runs)

## The sound of a pump that runs, only while I am close enough to hear it.
func _hum(runs: bool) -> void:
	if ctx.audio == null or not ctx.camera:
		return
	var near: bool = runs and ctx.playing() and ctx.camera.global_position.distance_to(_at()) < 17.0
	if near and _run_h == 0:
		_run_h = ctx.audio.loop(str(Data.row("pumps", _what).get("loop", "")), {"pos": _at()})
	elif not near and _run_h != 0:
		ctx.audio.stop(_run_h, true)
		_run_h = 0
