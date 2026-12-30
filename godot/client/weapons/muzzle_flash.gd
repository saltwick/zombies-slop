class_name MuzzleFlash
extends RefCounted
## Star and a tongue of fire at the muzzle in the gun's own field of view, a light in the world, a wisp of smoke. Held triggers keep a steady glow instead of a strobe.

const LIFE := 0.06

var view: Viewmodel
var _quad := MeshInstance3D.new()
var _tongue := MeshInstance3D.new() # two crossed cards along the barrel
var _fresh := false                # the first picture shows it whole, however long the last frame took
var _mat := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _parts: GunParts
var _t: float = 0.0
var _power: float = 0.0
var _last: float = 9.0

func setup(v: Viewmodel) -> void:
	view = v
	_mat.shader = preload("res://client/weapons/shaders/muzzle_flash.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_quad.mesh = q
	_quad.material_override = _mat
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.extra_cull_margin = 4.0
	_quad.visible = false
	view.rig.add_child(_quad)
	var flat := ArrayMesh.new()
	for turn: int in 2:
		var side: Vector3 = Vector3.RIGHT if turn == 0 else Vector3.UP
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector3Array([-side * 0.5, side * 0.5, side * 0.5 + Vector3.FORWARD, -side * 0.5 + Vector3.FORWARD])
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_tongue.mesh = flat
	_tongue.material_override = _mat
	_tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tongue.extra_cull_margin = 4.0
	_tongue.visible = false
	_tongue.set_instance_shader_parameter("tongue", 1.0)
	view.rig.add_child(_tongue)
	_light.top_level = true
	_light.omni_range = 11.0
	_light.omni_attenuation = 1.1
	_light.light_energy = 0.0
	_light.visible = false
	view.add_child(_light)

func fit(parts: GunParts, feel: Dictionary) -> void:
	_parts = parts
	_mat.set_shader_parameter("view_fov", float(feel["view_fov"]))
	_quad.visible = false
	_tongue.visible = false
	_t = 0.0

func fire(feel: Dictionary, strength: float, s: WeaponSlot) -> void:
	var size: float = float(feel["flash"])
	var brightness: float = clampf(float(Settings.value("flashes")), 0.0, 1.0)
	var c := Color(str(feel["flash_color"])) if str(feel["flash_color"]) != "" else Color("ffb45a")
	var el: Variant = s.inst.get("el")
	if s.pap and el != null and GunLook.ELEMENTS.has(str(el)):
		c = GunLook.ELEMENTS[str(el)][0]
	elif s.pap:
		c = c.lerp(Color("d06bff"), 0.6)
	var m: Node3D = _parts.muzzle(s.shots - 1)
	if m == null or size <= 0.0:
		return
	_t = LIFE
	_fresh = true
	_quad.visible = brightness > 0.05
	_quad.transform = Transform3D(Basis(Vector3.BACK, randf() * TAU).scaled(Vector3.ONE * size * 2.15 * randf_range(0.85, 1.2)), GunModels._to_root(m, _parts.gun).origin + Vector3(0.0, 0.0, -0.02))
	_tongue.visible = _quad.visible
	_tongue.transform = Transform3D(Basis(Vector3.BACK, randf() * PI).scaled_local(Vector3(size * 1.3, size * 1.3, size * randf_range(2.4, 3.4))), _quad.transform.origin)
	_mat.set_shader_parameter("color", c)
	_mat.set_shader_parameter("life", 1.0)
	_mat.set_shader_parameter("seed", randf() * 20.0)
	_power = maxf(_power, float(feel["light"]) * 3.0 * brightness) if _last < 0.3 else float(feel["light"]) * 4.6 * brightness
	_last = 0.0
	_light.light_color = c
	_light.visible = _power > 0.0
	_light.global_position = view.muzzle_world()
	view.w.fx("smoke", [_light.global_position + view.w.aim() * 0.1, Color(c.lerp(Color("8d8aa0"), 0.75), 0.5), 1 if strength < 1.0 else 3, 0.03, 0.04 + size * 0.2])

func update(dt: float) -> void:
	_last += dt
	if _t > 0.0:
		if not _fresh:
			_t -= dt
		_fresh = false
		_mat.set_shader_parameter("life", clampf(_t / LIFE, 0.0, 1.0))
		_quad.visible = _t > 0.0 and _quad.visible
		_tongue.visible = _quad.visible
	if _light.visible:
		_power *= exp(-dt * (9.0 if _last < 0.14 else 20.0))
		_light.light_energy = _power
		if _power < 0.02:
			_light.visible = false
