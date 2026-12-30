class_name BarView
extends RefCounted
## The turntable on a bar: one glass per drink of data/drinks.json, the one on offer stands in front, raised and lit, its name and price above it.
## After a purchase the glass is gone and the table goes round to the next one. State from ctx.G.bar, the moment from the event `bar`.

const SEAT := 0.37                       # tools/blender/props_fun.py, bar_wheel
const SEAT_Y := 0.057                    # over the pivot of the wheel
const SIZE := 1.2

var ctx: Ctx
var id: String
var node: Node3D
var _wheel: Node3D
var _glasses: Dictionary = {}            # drink id -> {node, at: angle of its seat, halo, back: when it stands there again}
var _name: Label3D
var _price: Label3D
var _now: String = ""
var _from: float = 0.0
var _to: float = 0.0
var _t: float = 9.0
var _secs: float = 1.8

func _init(props: PropsView, row: Dictionary) -> void:
	ctx = props.ctx
	id = str(row["it"]["id"])
	node = row["node"]
	_wheel = row["parts"].get("wheel", node)
	_secs = float(Data.t("economy").get("bar", {}).get("turn", 1.8))
	var drinks: Array = Data.t("drinks").keys()
	for i: int in drinks.size():
		var seat := Node3D.new()
		var a: float = TAU * i / maxf(8.0, drinks.size())
		seat.position = Vector3(sin(a) * SEAT, SEAT_Y, cos(a) * SEAT)
		_wheel.add_child(seat)
		var glass: Node3D = props.model("drink_" + str(drinks[i]))
		seat.add_child(glass)
		var bin := MeshBin.new()
		bin.halo(Vector3(0, 0.16, 0), 0.42, Color(str(Data.row("drinks", drinks[i]).get("color", "#ffd45e"))), 0.55, 0.0)
		bin.glow.set_material(props.mats.glow)
		var halo := MeshInstance3D.new()
		halo.mesh = bin.glow.commit()
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.visibility_range_end = PropsView.REACH
		seat.add_child(halo)
		_glasses[str(drinks[i])] = {"node": glass, "at": a, "halo": halo, "back": -1.0}
	var over := WorldText.label(Data.text("bar_sign"), 0.1, Color("#d8cbb0"), true, PropsView.TAG_REACH)
	over.position = Vector3(0, 1.5, 0)
	node.add_child(over)
	_name = WorldText.label("", 0.24, Color.WHITE, true, PropsView.TAG_REACH)
	_name.position = Vector3(0, 1.31, 0)
	node.add_child(_name)
	_price = WorldText.label("", 0.17, Color("#fff6dc"), true, PropsView.TAG_REACH)
	_price.position = Vector3(0, 1.11, 0)
	node.add_child(_price)
	ctx.on("g", func(_e: Dictionary) -> void: _state())
	ctx.on("bar", _on_bar)

func _state() -> void:
	var b: Dictionary = (ctx.G.get("bar", {}) as Dictionary).get(id, {})
	var drink: String = str(b.get("drink", ""))
	var row: Dictionary = Data.row("drinks", drink)
	if row.is_empty():
		return
	_price.text = str(Rules.price(float(row["cost"]), ctx.G))
	if drink == _now:
		return
	var first: bool = _now == ""
	_now = drink
	_name.text = str(row["name"])
	_name.modulate = Color(str(row["color"])).lerp(Color.WHITE, 0.3)
	_from = _wheel.rotation.y
	_to = -float(_glasses[drink]["at"])
	if first:                             # just came in: it stands where it stands
		_wheel.rotation.y = _to
		return
	while _to > _from - PI * 1.5:         # always the same way round, and most of a turn at least
		_to -= TAU
	_t = 0.0

func _on_bar(e: Dictionary) -> void:
	if str(e.get("id", "")) != id:
		return
	var g: Dictionary = _glasses.get(str(e["drink"]), {})
	if not g.is_empty():
		g["back"] = ctx.time + _secs + 2.0
	ctx.sound("bar_turn", {"pos": node.global_position})
	if ctx.fx:
		ctx.fx.sparks(node.global_position + node.global_basis.z * 0.45 + Vector3.UP * 0.7, Color(str(Data.row("drinks", str(e["drink"])).get("color", "#ffffff"))), 10)

func tick(t: float, dt: float) -> void:
	_t += dt
	if _t < _secs:
		_wheel.rotation.y = lerpf(_from, _to, smoothstep(0.0, 1.0, _t / _secs))
	elif _t - dt < _secs:
		_wheel.rotation.y = wrapf(_to, -PI, PI)
	var here: bool = _t >= _secs
	_name.visible = here
	_price.visible = here
	for k: String in _glasses:
		var g: Dictionary = _glasses[k]
		var on: bool = here and k == _now
		var glass: Node3D = g["node"]
		var left: float = float(g["back"]) - t
		glass.visible = left <= 0.0 or on
		glass.scale = Vector3.ONE * SIZE * (1.0 + (0.25 if on else 0.0)) * clampf(1.0 - left * 4.0, 0.05, 1.0) if left > -0.25 and not on else Vector3.ONE * SIZE * (1.25 if on else 1.0)
		glass.position.y = lerpf(glass.position.y, 0.07 + sin(t * 2.2) * 0.015 if on else 0.0, minf(1.0, dt * 9.0))
		glass.rotation.y = t * 0.9 if on else 0.0
		(g["halo"] as Node3D).visible = on
