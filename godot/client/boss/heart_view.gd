class_name HeartView
extends Node3D
## One soul pump: beats faster the less is left of it, sends a stream to him, bursts.

const HIGH := 2.2

static var _stream_mat: ShaderMaterial

var ctx: Ctx
var z: ZView
var rig: CharRig
var gone: bool = false
var _stream := MeshInstance3D.new()
var _until: float = 0.0
var _flash: float = -9.0
var _hp: int = 100
var _dead: float = 0.0
var _beat: float = 0.0

func setup(c: Ctx, view: ZView) -> void:
	ctx = c
	z = view
	rig = CharRig.make(["heart"], ctx.world, HIGH)
	add_child(rig)
	rig.play("spawn", 0.0)
	_until = ctx.time + rig.secs("spawn")
	rig.paint("rim", Color(1.0, 0.25, 0.75, 0.6))
	if _stream_mat == null:
		_stream_mat = ShaderMaterial.new()
		_stream_mat.shader = preload("res://client/boss/jet.gdshader")
		_stream_mat.render_priority = 2
	_stream.mesh = BossShapes.tube()
	_stream.material_override = _stream_mat
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stream.custom_aabb = AABB(Vector3(-3, -3, -1), Vector3(6, 12, 60))
	_stream.top_level = true
	_stream.set_instance_shader_parameter("mood", 1.0)
	_stream.set_instance_shader_parameter("wide", 0.11)
	add_child(_stream)
	position = z.pos
	rotation.y = z.yaw

func hurt() -> void:
	if gone or ctx.time - _flash < 0.34:
		return
	_flash = ctx.time
	rig.paint("flash", Color(1, 1, 1, 0.6))
	rig.play("hit", 0.05, true)
	rig.speed(1.0)
	_until = ctx.time + rig.secs("hit")

func burst() -> void:
	gone = true
	_stream.visible = false
	rig.play("death", 0.05, true)
	rig.speed(1.2)
	if ctx.fx:
		var mid: Vector3 = z.pos + Vector3.UP * 1.2
		ctx.fx.explosion(mid, 3.2, Color("ff3f8e"), 0.8, {"smoke": Color("7a3560"), "chunks": 0})
		ctx.fx.burst(mid, Color("ff4fa0"), 26, 7.0, 0.22)
		ctx.fx.shockwave(z.pos, 3.5, Color("ff4fa0"), 0.5)
		ctx.fx.gib(mid, 8, 1.6)

## True = over, may be freed.
func update(dt: float, to: Vector3) -> bool:
	if gone:
		_dead += dt
		rig.advance(dt)
		return _dead > rig.secs("death") * 0.95
	position = z.pos
	if ctx.time > _until:
		rig.play("pump" if z.hp < 70 else "idle", 0.15)
		rig.speed(1.0 + 0.9 * (1.0 - z.hp * 0.01))
	if _flash > 0.0 and ctx.time - _flash > 0.09:
		rig.paint("flash", Color(0, 0, 0, 0))
		_flash = _flash if ctx.time - _flash < 0.34 else -9.0
	if ctx.camera:
		rig.far(ctx.camera.global_position.distance_to(z.pos))
	rig.advance(dt)
	var from: Vector3 = z.pos + Vector3.UP * 1.75
	var d: float = from.distance_to(to)
	_stream.visible = d > 1.0
	if _stream.visible:
		_beat -= dt
		if _beat <= 0.0 and ctx.fx:
			_beat = 0.52 + 0.42 * z.hp * 0.01
			ctx.fx.ring(z.pos, 2.1, Color("ff6ba7"), _beat)
			ctx.fx.rise(z.pos, Color("f197ff"), 4, 0.74)
		_stream.look_at_from_position(from, from + (from - to))
		_stream.set_instance_shader_parameter("len", d)
		_stream.set_instance_shader_parameter("arc", 1.1)
	return false
