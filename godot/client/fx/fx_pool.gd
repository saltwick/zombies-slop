extends RefCounted
## A fixed number of things of one shape, all moved by their shader. The script writes a row once, when a thing is born; a full pool replaces its oldest.
## What the twelve numbers of the transform mean is up to the shader. color.a = lifetime in seconds, custom.w = birth on the clock of client/fx/fx.gd.

var mesh := MultiMesh.new()
var material := ShaderMaterial.new()
var node := MultiMeshInstance3D.new()
var cursor := 0
var used := 0
var until := 0.0

func _init(parent: Node, shader: Shader, geo: Mesh, most: int, priority: int = 0) -> void:
	material.shader = shader
	material.render_priority = priority
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.use_custom_data = true
	mesh.mesh = geo
	mesh.instance_count = most
	mesh.visible_instance_count = 0
	mesh.custom_aabb = AABB(Vector3.ONE * -512.0, Vector3.ONE * 1024.0)
	node.material_override = material
	node.multimesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	parent.add_child(node)

## wait: born that many seconds from now.
func emit(now: float, row: Transform3D, c: Color, life: float, extra: Vector3 = Vector3.ZERO, wait: float = 0.0) -> void:
	until = maxf(until, now + wait + life)
	c = c.srgb_to_linear()
	c.a = life
	mesh.set_instance_transform(cursor, row)
	mesh.set_instance_color(cursor, c)
	mesh.set_instance_custom_data(cursor, Color(extra.x, extra.y, extra.z, now + wait))
	cursor = (cursor + 1) % mesh.instance_count
	if used < mesh.instance_count:
		used += 1
		mesh.visible_instance_count = used
	node.visible = true

func advance(now: float) -> void:
	if used == 0:
		return
	if now >= until:
		clear()
	else:
		material.set_shader_parameter("clock", now)

func clear() -> void:
	cursor = 0
	used = 0
	until = 0.0
	mesh.visible_instance_count = 0
	node.visible = false
