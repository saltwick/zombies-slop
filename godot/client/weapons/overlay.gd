class_name WeaponOverlay
extends CanvasLayer
## Flat things on the screen that belong to a weapon: the lock marker, the scope, the red flash of an assassination.

const LOCK := {"seek": [54.0, Color("ffca61"), false], "lock": [37.0, Color("ff493b"), true], "blade": [19.0, Color("ffad88"), false]}
const FLASH_TIME := 0.56

var ctx
var _marker := Control.new()
var _scope := ColorRect.new()
var _flash := Control.new()
var _dot := Control.new()          # point of aim for guns whose sight stays below it
var _at := Vector2.ZERO
var _kind: String = ""
var _marked: bool = false
var _flash_t: float = 0.0
var _scope_k: float = 0.0

func setup(ctx_) -> void:
	ctx = ctx_
	layer = 2 # under the HUD
	for c: Control in [_scope, _dot, _marker, _flash]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.visible = false
		add_child(c)
	var m := ShaderMaterial.new()
	m.shader = preload("res://client/weapons/shaders/scope.gdshader")
	_scope.material = m
	_marker.draw.connect(_draw_marker)
	_flash.draw.connect(_draw_flash)
	_dot.draw.connect(_draw_dot)

## Call every frame while something is marked.
func mark(world: Vector3, kind: String) -> void:
	var cam: Camera3D = ctx.camera
	if cam.is_position_behind(world):
		return
	_at = cam.unproject_position(world)
	_kind = kind
	_marked = true

func assassinate() -> void:
	_flash_t = FLASH_TIME

func update(dt: float, scoped: bool, dot: bool = false) -> void:
	_dot.visible = dot
	_marker.visible = _marked
	if _marked:
		_marker.queue_redraw()
	_marked = false
	_scope_k = move_toward(_scope_k, 1.0 if scoped else 0.0, dt / 0.07)
	_scope.visible = _scope_k > 0.0
	if _scope.visible:
		(_scope.material as ShaderMaterial).set_shader_parameter("open", _scope_k)
		(_scope.material as ShaderMaterial).set_shader_parameter("aspect", _scope.size.x / maxf(1.0, _scope.size.y))
	_flash_t = maxf(0.0, _flash_t - dt)
	_flash.visible = _flash_t > 0.0
	if _flash.visible:
		_flash.queue_redraw()

func _draw_marker() -> void:
	var look: Array = LOCK.get(_kind, LOCK["seek"])
	var half: float = float(look[0]) * 0.5 * maxf(0.6, _marker.size.y / 900.0)
	var c: Color = look[1]
	_marker.draw_set_transform(_at, PI / 4.0 if _kind == "blade" else float(ctx.time) * 1.71)
	for pass_i: int in 2:
		var ink: Color = Color(0, 0, 0, 0.55) if pass_i == 0 else c
		var wide: float = 6.0 if pass_i == 0 else 3.0
		for i: int in 4:
			var a := Vector2(half, half).rotated(i * PI / 2.0)
			_marker.draw_line(a, a.lerp(Vector2(-half, half).rotated(i * PI / 2.0), 0.32), ink, wide)
			_marker.draw_line(a, a.lerp(Vector2(half, -half).rotated(i * PI / 2.0), 0.32), ink, wide)
		if look[2]: # locked: also a cross, not only another colour
			_marker.draw_line(Vector2(-half * 0.3, 0), Vector2(half * 0.3, 0), ink, wide)
			_marker.draw_line(Vector2(0, -half * 0.3), Vector2(0, half * 0.3), ink, wide)
	_marker.draw_set_transform(Vector2.ZERO)

func _draw_dot() -> void:
	var r: float = maxf(2.0, _dot.size.y / 270.0)
	_dot.draw_circle(_dot.size * 0.5, r + 1.5, Color(0, 0, 0, 0.6))
	_dot.draw_circle(_dot.size * 0.5, r, Color("fff3d0"))

func _draw_flash() -> void:
	var u: float = 1.0 - _flash_t / FLASH_TIME
	var a: float = (1.0 - 0.2 * u / 0.22 if u < 0.22 else 0.8 * (1.0 - (u - 0.22) / 0.78)) * clampf(float(Settings.value("flashes")), 0.0, 1.0)
	var size: Vector2 = _flash.size
	var mid: Vector2 = size * 0.5
	for i: int in 10: # a frame of red that thins out towards the middle
		var k: float = i / 10.0
		var w: float = size.y * 0.045
		_flash.draw_rect(Rect2(Vector2.ONE * w * i, size - Vector2.ONE * w * i * 2.0).grow(-w * 0.5), Color(0.7, 0.03, 0.04, a * 0.75 * (1.0 - k) * (1.0 - k)), false, w)
	var r: float = size.y * 0.035 * (1.45 - 0.45 * minf(1.0, u / 0.22))
	for s: float in [-1.0, 1.0]:
		_flash.draw_line(mid + Vector2(-r, -r * s), mid + Vector2(r, r * s), Color(1.0, 0.95, 0.86, a), size.y * 0.008)
