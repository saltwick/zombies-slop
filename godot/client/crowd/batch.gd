extends RefCounted
var mm: MultiMesh
var node: MultiMeshInstance3D
var data := PackedFloat32Array()
var count := 0
var prev := 0
var shadow: MultiMeshInstance3D

# The mid mesh uses the same palette and packed pose, including accessory masks.
# Feed it the identical near transforms without animating or sorting twice.
func shadow_mesh(parent: Node, mid: RefCounted) -> void:
	shadow = MultiMeshInstance3D.new()
	var proxy := MultiMesh.new()
	proxy.transform_format = MultiMesh.TRANSFORM_3D
	proxy.use_custom_data = true
	proxy.use_colors = true
	proxy.mesh = mid.mm.mesh
	proxy.instance_count = mm.instance_count
	proxy.visible_instance_count = 0
	shadow.multimesh = proxy
	shadow.material_override = mid.node.material_override
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parent.add_child(shadow)

var bounds: AABB

func _init(parent: Node, mesh: Mesh, cap: int) -> void:
	node = MultiMeshInstance3D.new()
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = cap
	mm.visible_instance_count = 0
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	data.resize(cap*20)

func put(p: Vector3, yaw: float, scale: float, frame: float, old: float, action: int, style: int, velocity: Vector3 = Vector3.ZERO, rate: float = 0.0) -> void:
	var i := count*20
	if i >= data.size():
		return
	bounds = bounds.expand(p) if count else AABB(p,Vector3.ZERO)
	var x := cos(yaw)*scale
	var y := sin(yaw)*scale
	data[i] = x
	data[i+1] = 0.0
	data[i+4] = 0.0
	data[i+6] = 0.0
	data[i+9] = 0.0
	data[i+2] = y
	data[i+3] = p.x
	data[i+5] = scale
	data[i+7] = p.y
	data[i+8] = -y
	data[i+10] = x
	data[i+11] = p.z
	data[i+12] = velocity.x
	data[i+13] = velocity.y
	data[i+14] = velocity.z
	data[i+15] = rate
	data[i+16] = frame
	data[i+17] = old
	data[i+18] = action
	data[i+19] = style
	count += 1

func flush() -> void:
	if shadow and shadow.visible:
		var proxy := shadow.multimesh
		proxy.visible_instance_count = count
		if count:
			proxy.custom_aabb = bounds.grow(3.4)
			proxy.buffer = data
	if count != prev:
		mm.visible_instance_count = count
		prev = count
	if count:
		# Dynamic chunks follow their visible members, including a shadow apron.
		# Never scan the unused transforms at the end of a full-capacity buffer.
		mm.custom_aabb = bounds.grow(3.4)
		mm.buffer = data
		count = 0
