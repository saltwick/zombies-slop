class_name WorldLook
extends RefCounted
## Which look the world wears: today's, or the darker one. Only what you see: nothing goes to the host or to the other players.
## Picked on the Look page of the dev panel and kept for the next --dev start; --look=dark or --look=today wins. Without either it is today's look.

const PATH := "user://dev_look.json"
const ROWS := "res://world/view/look.json"
const GROUP := "world_look"

static var _amount: float = -1.0
static var _rows: Dictionary = {}

## 0 = today, 1 = dark.
static func amount() -> float:
	if _amount < 0.0:
		_amount = 0.0
		if Args.has("look"):
			_amount = 1.0 if Args.text("look") == "dark" else clampf(Args.text("look").to_float(), 0.0, 1.0)
		elif Args.dev() and FileAccess.file_exists(PATH):
			_amount = clampf(float(Data.read_json(PATH).get("amount", 0.0)), 0.0, 1.0)
	return _amount

static func is_dark() -> bool:
	return amount() > 0.0

## Changes a running game at once.
static func choose(v: float, keep: bool = true) -> void:
	_amount = clampf(v, 0.0, 1.0)
	if keep:
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"amount": _amount}))
	(Engine.get_main_loop() as SceneTree).call_group(GROUP, "look_changed")

static func rows() -> Dictionary:
	if _rows.is_empty():
		_rows = Data.read_json(ROWS)
	return _rows

## What every shader with world_light.gdshaderinc gets.
static func light_params() -> Dictionary:
	return {"dark": amount()}

static func dress(world: ShaderMaterial) -> void:
	var paint: PackedVector4Array = []
	var wet: PackedFloat32Array = []
	for l: String in WorldMats.LAYERS:
		var p: Array = rows()["paint"].get(l, ["#000000", 0.0])
		var c: Color = Color(str(p[0])).srgb_to_linear()
		paint.append(Vector4(c.r, c.g, c.b, float(p[1])))
		wet.append(float(rows()["wet"].get(l, 0.0)))
	world.set_shader_parameter("dark_paint", paint)
	world.set_shader_parameter("dark_wet", wet)
