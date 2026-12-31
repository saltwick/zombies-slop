class_name SkyView
extends Node3D
## Environment (fog, ambient, tone, glow) and the painted night on a dome that follows the camera.

var env: Environment
var dome: MeshInstance3D
var moon: DirectionalLight3D
var fog_mul: float = 1.0                  # house rule fog
var _fog: Color
var _density: float = 0.012
var _moonlit: float = 1.0                 # 0 under a roof: no shadow map to pay for, no stripes through cracks
var _today: Dictionary = {}               # what look.json changes, as it was
const MOON := 0.55

func setup(mats: WorldMats) -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#141632")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8088d8")
	env.ambient_light_energy = 0.34
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var sky := Sky.new()                   # only for shine on wet floors, never redrawn
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = Color("#10122e")
	look.sky_horizon_color = Color("#4a4a80")
	look.ground_bottom_color = Color("#0c0c1c")
	look.ground_horizon_color = Color("#3a3560")
	look.sun_angle_max = 0.0
	sky.sky_material = look
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.tonemap_white = 5.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.04
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.2
	env.ssao_light_affect = 0.15
	env.fog_enabled = true
	env.fog_light_energy = 1.0
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	dome = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 60.0
	ball.height = 120.0
	ball.radial_segments = 32
	ball.rings = 16
	dome.mesh = ball
	dome.material_override = mats.make("night_sky", false)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.custom_aabb = AABB(Vector3.ONE * -9999.0, Vector3.ONE * 19999.0)
	dome.sorting_offset = -1000.0
	add_child(dome)
	moon = DirectionalLight3D.new()
	moon.light_color = Color("#9fb4ff")
	moon.light_energy = MOON
	moon.look_at_from_position(Vector3(0.24, 0.50, -0.83), Vector3.ZERO)
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.shadow_normal_bias = 1.6
	add_child(moon)
	_today = {}
	for k: String in WorldLook.rows()["env"]:
		_today[k] = env.get(k)
	if is_inside_tree():
		apply_look()
		Settings.apply(get_viewport(), env)

## Mixes the darker look in (look.json). Wet floors mirror the picture itself on high and ultra.
func apply_look() -> void:
	var a: float = WorldLook.amount()
	var rows: Dictionary = WorldLook.rows()
	for k: String in _today:
		var to: Variant = Color(str(rows["env"][k])) if _today[k] is Color else float(rows["env"][k])
		env.set(k, lerp(_today[k], to, a))
	var v := WorldLook.values()
	env.tonemap_exposure *= v.exposure
	env.adjustment_contrast *= v.contrast
	env.adjustment_saturation *= v.saturation
	env.glow_intensity *= v.bloom
	env.ssr_enabled = a > 0.0 and Settings.value("quality") in ["high", "ultra", "custom"]
	env.ssr_max_steps = int(rows["mirror"]["steps"])
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 1.6
	env.ssr_depth_tolerance = 0.35

func set_fog(color: Color, density: float, instant: bool = false) -> void:
	var dark: Array = WorldLook.rows()["fog"]
	color = color.lerp(Color(str(WorldLook.values().fog)), float(dark[1]) * WorldLook.amount())
	density *= lerpf(1.0, float(dark[2]), WorldLook.amount()) * float(WorldLook.values().density)
	_fog = color
	_density = density
	if instant:
		env.fog_light_color = color
		env.fog_density = density * fog_mul

func set_moon(on: bool, instant: bool = false) -> void:
	_moonlit = 1.0 if on else 0.0
	if instant:
		moon.light_energy = MOON * _moonlit
		moon.visible = on

func tick(dt: float, eye: Vector3) -> void:
	moon.light_energy = move_toward(moon.light_energy, MOON * _moonlit, dt * 1.2)
	moon.visible = moon.light_energy > 0.005
	dome.global_position = eye
	env.fog_light_color = env.fog_light_color.lerp(_fog, minf(1.0, dt * 1.6))
	env.fog_density = lerpf(env.fog_density, _density * fog_mul, minf(1.0, dt * 1.6))
