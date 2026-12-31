class_name WorldLook
extends RefCounted
## Local art direction. Only the owner keeps overrides. Old saves wrote zero for an untouched look.
const PATH := "user://dev_look.json"
const ROWS := "res://world/view/look.json"
const GROUP := "world_look"
const DEFAULTS := {
	"strength": 0.6, "exposure": 1.0, "contrast": 1.0, "saturation": 1.0,
	"shadows": "#80d1ff", "lights": "#ffe1b9", "fog": "#101c30", "density": 1.0,
	"bloom": 1.0, "vignette": 0.0, "grain": 0.0, "outline": 1.0, "lamps": 1.0,
}
const PRESETS := {
	"Darker": {},
	"Bright": {"strength": 0.0},
	"Cold night": {"strength": 0.95, "shadows": "#527aff", "lights": "#80eeff", "fog": "#305b92", "density": 1.55,
		"exposure": 0.94, "bloom": 1.55, "saturation": 0.88, "vignette": 0.4, "outline": 1.45},
	"Sickly green": {"strength": 0.9, "shadows": "#67ff87", "lights": "#daff56", "fog": "#508c46", "density": 1.8,
		"contrast": 1.08, "bloom": 1.4, "lamps": 1.15, "vignette": 0.52},
	"Old film": {"strength": 0.78, "shadows": "#ffb573", "lights": "#ffbc63", "fog": "#a3784e", "density": 1.4,
		"contrast": 1.12, "saturation": 0.22, "grain": 0.2, "vignette": 0.72, "bloom": 0.6},
	"Comic ink": {"strength": 0.42, "contrast": 1.34, "saturation": 1.6, "outline": 2.65,
		"lamps": 1.25, "density": 0.48, "bloom": 0.25, "shadows": "#c469ff", "lights": "#ffad7e"},
}

static var _values: Dictionary = {}
static var _rows: Dictionary = {}

static func from_save(saved: Dictionary) -> Dictionary:
	if saved.get("version") != 2:
		var old: float = float(saved.get("amount", 0.0))
		return DEFAULTS.merged({"strength": minf(old, 1.0)}, true) if old > 0.0 else DEFAULTS.duplicate()
	var out := DEFAULTS.duplicate()
	for k: String in out:
		var v: Variant = saved.get(k)
		if out[k] is String and v is String and v.is_valid_html_color():
			out[k] = v
		elif out[k] is float and (v is float or v is int) and is_finite(v):
			out[k] = clampf(v, 0.0, 1.0 if k in ["strength", "grain", "vignette"] else 3.0)
	return out

static func values() -> Dictionary:
	if _values.is_empty():
		_values = DEFAULTS.duplicate()
		if Args.identity != null and FileAccess.file_exists(PATH):
			_values = from_save(Data.read_json(PATH))
		if Args.has("look") and (OS.has_feature("editor") or Args.identity != null):
			var arg := Args.text("look")
			_values = DEFAULTS.duplicate()
			_values.strength = 1.0 if arg == "dark" else clampf(arg.to_float(), 0.0, 1.0)
	return _values

static func amount() -> float:
	return values().strength

static func is_dark() -> bool:
	return amount() > 0.0

static func choose(v: float, keep: bool = true) -> void:
	apply({"strength": clampf(v, 0.0, 1.0)}, keep)

static func apply(settings: Dictionary, keep: bool = true) -> void:
	_values = DEFAULTS.merged(settings, true)
	if keep and Args.identity != null and not Args.has("scenario"):
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(_values.merged({"version": 2})))
	(Engine.get_main_loop() as SceneTree).call_group(GROUP, "look_changed")

static func rows() -> Dictionary:
	if _rows.is_empty():
		_rows = Data.read_json(ROWS)
	return _rows

## Tints scale the baked palette, so the default is exactly the original 0.6 mix.
static func tint(key: String) -> Vector3:
	var c := Color(str(values()[key]))
	var base := Color(str(DEFAULTS[key]))
	return Vector3(c.r / base.r, c.g / base.g, c.b / base.b)

static func light_params() -> Dictionary:
	return {"dark": amount(), "shadow_tint": tint("shadows"), "lamp_tint": tint("lights"),
		"outline_gain": values().outline, "lamp_gain": values().lamps}

## Menu art and map postcards are paper drawings, with no 3D environment.
static func paper() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/paper_look.gdshader")
	for key: String in ["strength", "exposure", "contrast", "saturation"]:
		m.set_shader_parameter(key, values()[key])
	m.set_shader_parameter("shadow_tint", tint("shadows"))
	m.set_shader_parameter("lamp_tint", tint("lights"))
	return m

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
