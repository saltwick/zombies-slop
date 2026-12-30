class_name SpellPaper
extends Node3D
## Paper cut-outs of players: what a Blip leaves behind, the decoy, and the dotted figure that shows where you will land.
## The player model is baked once into one pose and squashed flat by the shader, so a cut-out costs one mesh.

const SHADER := preload("res://client/abilities/shaders/paper.gdshader")
const MODEL := "res://assets/models/chars/player.glb"
const MANY := 8

class Sheet:
	var node: MeshInstance3D
	var id: int = 0              # summon id, 0 = my own clock
	var t: float = 0.0
	var life: float = 0.0
	var pop: bool = false        # leaves scraps when it falls

var ctx
var mesh: ArrayMesh
var _paint: Array[ShaderMaterial] = []
var _ghost: Array[ShaderMaterial] = []
var _cards: Array[Sheet] = []
var _next: int = 0

func setup(c) -> void:
	ctx = c
	mesh = _bake()
	for i: int in mesh.get_surface_count():
		_paint.append(_mat(mesh.surface_get_material(i), false))
		_ghost.append(_mat(mesh.surface_get_material(i), true))
	for i: int in MANY:
		var k := Sheet.new()
		k.node = figure(false)
		k.node.visible = false
		add_child(k.node)
		_cards.append(k)

## One standing figure. ghost = the dotted outline.
func figure(ghost: bool) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 1.0
	for i: int in mesh.get_surface_count():
		m.set_surface_override_material(i, _ghost[i] if ghost else _paint[i])
	return m

func _mat(src: Material, ghost: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var b := src as BaseMaterial3D
	if b:
		m.set_shader_parameter("albedo", b.albedo_color)
		m.set_shader_parameter("use_vertex_color", 1.0 if b.vertex_color_use_as_albedo else 0.0)
		m.set_shader_parameter("tinted", 1.0 if b.resource_name.containsn("tint") else 0.0)
		if b.albedo_texture:
			m.set_shader_parameter("albedo_tex", b.albedo_texture)
	if ctx.world and ctx.world.has_method("bind_light"):
		ctx.world.bind_light(m)
	if ghost:
		m.set_shader_parameter("ghost", 1.0)
		m.set_shader_parameter("border", 0.02)
		return m
	var edge: ShaderMaterial = m.duplicate()
	edge.set_shader_parameter("border", 0.045)
	m.next_pass = edge
	return m

func _bake() -> ArrayMesh:
	if ResourceLoader.exists(MODEL):
		var body: Node = (load(MODEL) as PackedScene).instantiate()
		add_child(body)
		var anim: AnimationPlayer = null
		var skin: MeshInstance3D = null
		for n: Node in body.find_children("*", "", true, false):
			if n is AnimationPlayer:
				anim = n
			elif n is MeshInstance3D and skin == null and (n as MeshInstance3D).skin:
				skin = n
		if anim and anim.has_animation("wave"):
			anim.play("wave")
			anim.seek(0.35, true)
		if skin:
			for sk: Node in body.find_children("*", "Skeleton3D", true, false):
				(sk as Skeleton3D).force_update_all_bone_transforms()
			var blind: bool = DisplayServer.get_name() == "headless" # the tests: no skeleton to bake, the figure as it was modelled
			var out: ArrayMesh = skin.mesh.duplicate() if blind else skin.bake_mesh_from_current_skeleton_pose()
			for i: int in out.get_surface_count():
				out.surface_set_material(i, skin.mesh.surface_get_material(i))
			body.free()
			return out
		body.free()
	push_warning("no player model for cut-outs, using a plain card")
	return PrimKit.new().box(Color("e8d9b0"), 0, 0.75, 0, 0.6, 1.2, 0.1).ball(Color("e8d9b0"), 0, 1.6, 0, 0.26).mesh(PrimKit.paint())

func leave(at: Vector3, yaw: float, color: Color, secs: float, id: int = 0) -> void:
	var k: Sheet = null
	for i: int in MANY: # decoys that still stand are never taken away
		var q: Sheet = _cards[(_next + i) % MANY]
		if q.life <= 0.0 or q.id == 0:
			k = q
			_next = (_next + i + 1) % MANY
			break
	if k == null:
		return
	k.id = id
	k.t = 0.0
	k.life = secs
	k.node.position = at
	k.node.rotation.y = yaw + PI
	k.node.visible = true
	k.node.set_instance_shader_parameter("tint", color)

func end(id: int) -> void:
	for k: Sheet in _cards:
		if k.id == id and k.life > 0.0:
			k.life = minf(k.life, k.t + 0.22)

func tick(dt: float) -> void:
	for k: Sheet in _cards:
		if k.life <= 0.0:
			continue
		k.t += dt
		k.node.set_instance_shader_parameter("age", k.t)
		k.node.set_instance_shader_parameter("left", k.life - k.t)
		if k.t >= k.life:
			k.life = 0.0
			k.id = 0
			k.node.visible = false

func reset() -> void:
	for k: Sheet in _cards:
		k.life = 0.0
		k.id = 0
		k.node.visible = false
