class_name WorldMats
extends RefCounted
## Materials of the visible world. One opaque material for everything static, so a chunk is one draw call.
## Layer order = LAYERS in tools/blender/kit_textures.py.

const LAYERS: Array[String] = ["paint", "planks", "beam", "dockwood", "cobble", "brick", "ashlar", "plaster", "pooltile", "wardtile", "checker", "terrazzo",
	"funkcarpet", "rug", "plate", "rust", "shingle", "moss", "concrete", "damask", "stripes", "flagstone", "books", "canvas"]
## metres per tile, wetness (0 dry, .5 some puddles), moss, normal strength
const INFO := {
	"paint": [1.6, 0.0, 0.0, 0.7], "planks": [3.0, 0.0, 0.0, 1.0], "beam": [1.6, 0.0, 0.0, 1.0], "dockwood": [3.0, 0.42, 0.55, 1.0],
	"cobble": [3.4, 0.55, 0.8, 1.1], "brick": [2.6, 0.0, 0.5, 1.0], "ashlar": [2.4, 0.2, 0.6, 1.0], "plaster": [4.4, 0.0, 0.0, 0.9],
	"pooltile": [2.4, 0.5, 0.25, 0.9], "wardtile": [2.6, 0.3, 0.0, 0.9], "checker": [3.6, 0.12, 0.0, 0.8], "terrazzo": [3.0, 0.2, 0.0, 0.8],
	"funkcarpet": [4.0, 0.0, 0.0, 1.0], "rug": [2.6, 0.0, 0.0, 1.0], "plate": [3.2, 0.34, 0.0, 1.0], "rust": [3.2, 0.0, 0.0, 1.0],
	"shingle": [3.0, 0.0, 0.5, 1.2], "moss": [2.6, 0.0, 0.0, 1.0], "concrete": [4.0, 0.42, 0.4, 0.9], "damask": [3.4, 0.0, 0.0, 0.8],
	"stripes": [3.2, 0.0, 0.0, 0.8], "flagstone": [3.6, 0.45, 0.7, 1.1], "books": [2.6, 0.0, 0.0, 1.0], "canvas": [3.4, 0.0, 0.0, 0.9],
}

static var _index: Dictionary = {}
var world: ShaderMaterial
var glow: ShaderMaterial
var water: ShaderMaterial                # pools, puddles you wade through
var sea: ShaderMaterial
var lit: Array[ShaderMaterial] = []      # everything that reads the light volume
var _light: Dictionary = {}

static func layer(name: String) -> int:
	if _index.is_empty():
		for i: int in LAYERS.size():
			_index[LAYERS[i]] = i
	return _index.get(name, 0)

func _init() -> void:
	world = make("world")
	var tex: String = "res://assets/textures/"
	world.set_shader_parameter("tex_albedo", load(tex + "world_albedo.png"))
	world.set_shader_parameter("tex_normal", load(tex + "world_normal.png"))
	var info: PackedVector4Array = []
	for l: String in LAYERS:
		var a: Array = INFO[l]
		info.append(Vector4(a[0], a[1], a[2], a[3]))
	world.set_shader_parameter("layer_info", info)
	WorldLook.dress(world)
	glow = make("glow", false)
	water = make("water")
	sea = make("water")
	sea.set_shader_parameter("shallow", Color("#2c7f96"))
	sea.set_shader_parameter("deep", Color("#0d2c4c"))
	sea.set_shader_parameter("clear", 0.2)
	sea.set_shader_parameter("flow", Vector2(0.12, 0.2))

## A material from assets/shaders that takes part in the world light (and gets `power`).
func make(shader: String, takes_light: bool = true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/%s.gdshader" % shader)
	for u: Dictionary in m.shader.get_shader_uniform_list():
		if u["name"] == "grime":
			m.set_shader_parameter("grime", load("res://assets/textures/grime.png"))
	if takes_light:
		bind(m)
	return m

func bind(m: ShaderMaterial) -> void:
	lit.append(m)
	for k: String in _light:
		m.set_shader_parameter(k, _light[k])

func set_light(params: Dictionary) -> void:
	_light.merge(params, true)
	for m: ShaderMaterial in lit:
		for k: String in params:
			m.set_shader_parameter(k, params[k])

func set_power(v: float) -> void:
	_light["power"] = v
	for m: ShaderMaterial in lit:
		m.set_shader_parameter("power", v)
	glow.set_shader_parameter("power", v)

# ---- models of other tasks

var _adopted: Dictionary = {}

## Gives a loaded model the world's light: same colours and textures, my shader. Glass stays glass.
func adopt(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.material_override:
			continue
		for s: int in mi.mesh.get_surface_count():
			var m: BaseMaterial3D = mi.get_active_material(s) as BaseMaterial3D
			if m == null:
				continue
			var key: String = "%s|%s|%s|%s|%s|%s" % [m.albedo_texture.get_rid() if m.albedo_texture else "", m.albedo_color, m.emission if m.emission_enabled else "", m.vertex_color_use_as_albedo, m.transparency, m.roughness]
			if not _adopted.has(key):
				_adopted[key] = _convert(m)
			mi.set_surface_override_material(s, _adopted[key])

func _convert(m: BaseMaterial3D) -> Material:
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(0.75, 0.95, 1.0, 0.13)
		glass.roughness = 0.05
		glass.metallic_specular = 0.9
		glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		return glass
	var o: ShaderMaterial = make("prop")
	if m.albedo_texture:
		o.set_shader_parameter("tex", m.albedo_texture)
	o.set_shader_parameter("tint", m.albedo_color)
	o.set_shader_parameter("use_vertex_color", 1.0 if m.vertex_color_use_as_albedo else 0.0)
	o.set_shader_parameter("rough", m.roughness)
	o.set_shader_parameter("metal", m.metallic)
	if m.emission_enabled:
		o.set_shader_parameter("emit", m.emission)
		o.set_shader_parameter("emit_gain", clampf(m.emission_energy_multiplier * 0.8, 0.4, 2.2))
		if m.emission_texture:
			o.set_shader_parameter("emit_tex", m.emission_texture)
	return o
