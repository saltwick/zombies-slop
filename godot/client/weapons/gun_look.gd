class_name GunLook
extends RefCounted
## Paints models from the arms folder. A model says what a surface is by its material name:
##   enamel = normal paint · accent = shows the tier · pack = where the machine's pattern lives · filament = glows, in the element's colour
## Materials are shared: one per role, look and use, so thirty guns cost a handful of them.

const WORLD := preload("res://client/weapons/shaders/gun.gdshader")
const VIEW := preload("res://client/weapons/shaders/gun_view.gdshader")
const TIER_COLORS := {"common": Color("b4bcc6"), "uncommon": Color("5fd35a"), "rare": Color("3f8cff"), "epic": Color("a94dff"), "unreal": Color("ff5a26"), "bananas": Color("ffd21f")}
const ELEMENTS := {
	"fire": [Color("ff6a1a"), Color("5a0f05"), Color("ff7a1a"), Color("ffd23a")],
	"ice": [Color("7fe9ff"), Color("0b2f6b"), Color("7fe9ff"), Color("eafcff")],
	"shock": [Color("ffe95a"), Color("2a1670"), Color("fff06a"), Color("8ab6ff")],
	"holy": [Color("fff0b0"), Color("6b4a10"), Color("fff0b0"), Color("ffffff")],
	"toon": [Color("ff6fc4"), Color("4a1060"), Color("ff6fc4"), Color("ffe04a")],
}
const PACK := [Color("6cfff0"), Color("41107d"), Color("22e0c4"), Color("ff5fc8")]   # glow, deep, vein a, vein b
const OLD_ROLES := {"oil": "filament", "glow": "filament", "void": "filament", "brass": "accent", "lit": "filament", "florentine gold": "enamel"}

static var _cache: Dictionary = {}

## The look of one weapon instance as a short key.
static func key_of(inst: Dictionary) -> String:
	return "%s|%d|%s|%d" % [tier_of(inst), int(bool(inst.get("pap", false))), str(inst.get("el", "")) if inst.get("el") != null else "", int(bool(inst.get("sig", false)))]

static func tier_of(inst: Dictionary) -> String:
	var t: Variant = inst.get("tier")
	if t == null:
		return ""
	return str(t) if t is String else E.TIERS[clampi(int(t), 0, E.TIERS.size() - 1)]

static func tier_color(tier: String) -> Color:
	var row: Dictionary = Data.row("tiers", tier)
	return Color(str(row["color"])) if row.has("color") else TIER_COLORS.get(tier, TIER_COLORS["common"])

static func role_of(m: Material) -> String:
	var n: String = m.resource_name.to_lower() if m else "enamel"
	return OLD_ROLES.get(n, n)

static func material(src: Material, inst: Dictionary, view: bool) -> ShaderMaterial:
	var role: String = role_of(src)
	var key: String = "%s/%s/%d/%s" % [role, key_of(inst), int(view), _src_key(src)]
	if not _cache.has(key):
		_cache[key] = _build(src, role, inst, view)
	return _cache[key]

static func _src_key(src: Material) -> String: # models with vertex paint share everything
	var b := src as BaseMaterial3D
	if b == null:
		return ""
	return "v" if b.vertex_color_use_as_albedo and b.albedo_texture == null else "%s%s" % [b.albedo_color.to_html(), b.albedo_texture.get_rid().get_id() if b.albedo_texture else ""]

const BODY_TINT := {"uncommon": 0.22, "rare": 0.27, "epic": 0.32, "unreal": 0.36, "bananas": 0.5}

static func _build(src: Material, role: String, inst: Dictionary, view: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = VIEW if view else WORLD
	m.resource_name = role
	var b := src as BaseMaterial3D
	if b:
		m.set_shader_parameter("use_vertex_color", b.vertex_color_use_as_albedo)
		m.set_shader_parameter("albedo", b.albedo_color)
		m.set_shader_parameter("roughness", clampf(b.roughness, 0.25, 0.8))
		m.set_shader_parameter("metallic", minf(b.metallic, 0.35))
		if b.albedo_texture:
			m.set_shader_parameter("albedo_tex", b.albedo_texture)
	var tier: String = tier_of(inst)
	var pap: bool = bool(inst.get("pap", false))
	var el: String = str(inst.get("el", "")) if inst.get("el") != null else ""
	var pal: Array = ELEMENTS.get(el, PACK)
	m.set_shader_parameter("pack_a", pal[1])
	m.set_shader_parameter("pack_b", pal[2])
	m.set_shader_parameter("pack_c", pal[3])
	match role:
		"accent":
			if tier != "":
				m.set_shader_parameter("tint", tier_color(tier))
				m.set_shader_parameter("tint_mix", 0.45 if tier == "common" else 0.92)
				m.set_shader_parameter("tint_anim", 1.0 if tier == "bananas" else 0.0)
				m.set_shader_parameter("roughness", 0.3)
		"pack":
			m.set_shader_parameter("packed_mix", 1.0 if pap else 0.0)
		"filament":
			m.set_shader_parameter("glow", pal[0] if pap or el != "" else (tier_color(tier) if tier not in ["", "common"] else Color("49ffe2")))
			m.set_shader_parameter("glow_power", 2.6 if pap else 1.1)
			m.set_shader_parameter("glow_beat", 0.8 if el != "" else 0.0)
		"doppler":
			m.set_shader_parameter("doppler", 1.0)
			m.set_shader_parameter("roughness", 0.25)
		"steel":
			m.set_shader_parameter("roughness", 0.28)
			m.set_shader_parameter("metallic", 0.35)
		_:
			m.set_shader_parameter("packed_mix", 0.16 if pap else 0.0)
			if BODY_TINT.has(tier) and not pap: # the whole gun leans towards its tier colour, the accents carry it fully
				m.set_shader_parameter("tint", tier_color(tier))
				m.set_shader_parameter("tint_mix", BODY_TINT[tier])
				m.set_shader_parameter("tint_anim", 0.3 if tier == "bananas" else 0.0)
	return m

## Dress every mesh below a node. View models get their own copy of nothing: materials stay shared.
static func dress(root: Node, inst: Dictionary, view: bool) -> void:
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, material(mi.mesh.surface_get_material(i), inst, view))
		if view:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 4.0

## All view materials in use, to set their field of view.
static func set_view(fov: float) -> void:
	for k: String in _cache:
		var m: ShaderMaterial = _cache[k]
		if m.shader == VIEW:
			m.set_shader_parameter("view_fov", fov)

static func forget() -> void:
	_cache.clear()
