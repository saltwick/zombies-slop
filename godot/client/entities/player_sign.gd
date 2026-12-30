class_name PlayerSign
extends Node3D
## Name, health bar, coloured ring on the floor and the cross over somebody who is down. About the same size on screen, near or far.

static var _badge: Array[ShaderMaterial] = []

var _tag := Label3D.new()
var _bar := MeshInstance3D.new()
var _icon := MeshInstance3D.new()
var _ring := MeshInstance3D.new()

func setup() -> void:
	if _badge.is_empty():
		for kind: int in 2:
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://client/entities/badge.gdshader")
			mat.set_shader_parameter("kind", kind)
			mat.render_priority = 20 + kind
			_badge.append(mat)
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.font_size = 64
	_tag.outline_size = 18
	_tag.pixel_size = 0.0022
	_tag.render_priority = 22
	_tag.outline_render_priority = 21
	_tag.shaded = false
	add_child(_tag)
	for pair: Array in [[_bar, 0], [_icon, 1]]:
		var mi: MeshInstance3D = pair[0]
		mi.mesh = QuadMesh.new()
		mi.material_override = _badge[pair[1]]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 2.0
		add_child(mi)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.38
	torus.outer_radius = 0.45
	torus.rings = 24
	torus.ring_segments = 5
	_ring.mesh = torus
	_ring.position.y = 0.04
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

func dress(who: String, color: Color) -> void:
	_tag.text = who
	var a: float = _tag.modulate.a
	_tag.modulate = color
	_tag.modulate.a = a
	var mat := _ring.material_override as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring.material_override = mat
	mat.albedo_color = color

## me: this is the body I look out of or watch closely, no need to tell me who it is.
func update(row: Dictionary, me: bool, is_down: bool, sit: bool, dist: float, now: float) -> void:
	_tag.visible = not me
	_bar.visible = not me
	_icon.visible = is_down and not me
	if me:
		return
	var s: float = clampf(dist * 0.1, 0.22, 4.0)
	var y: float = (1.0 if is_down else (1.62 if sit else 2.12)) + s * 0.12
	_tag.scale = Vector3.ONE * s * 1.15
	_tag.position.y = y + s * 0.1
	_tag.modulate.a = clampf(1.3 - dist / 90.0, 0.5, 1.0)
	_bar.position.y = y
	_bar.scale = Vector3(s * 0.62, s * 0.085, 1.0)
	var hp: float = clampf(float(row.get("hp", 100)) / maxf(1.0, float(row.get("maxHp", 100))), 0.0, 1.0)
	var bleed: float = clampf(float(row.get("bleed", 0.0)) / float(Data.t("player").get("bleedout", 45.0)), 0.0, 1.0)
	_bar.set_instance_shader_parameter("fill", bleed if is_down else hp)
	_bar.set_instance_shader_parameter("tint", Color("#ff4433") if is_down or hp <= 0.25 else (Color("#ffc94a") if hp <= 0.5 else Color("#7dff9b")))
	if is_down:
		var pulse: float = s * 0.42 * (1.0 + sin(now * 6.0) * 0.12)
		_icon.scale = Vector3(pulse, pulse, 1.0)
		_icon.position.y = 1.15 + s * 0.42
		_icon.set_instance_shader_parameter("progress", float(row.get("rev", 0.0)))
