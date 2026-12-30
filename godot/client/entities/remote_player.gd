class_name RemotePlayer
extends Node3D
## Another player (or me, seen from outside): places the body, shows the name, dies and comes back.
## The poses are in player_body.gd, the signs in player_sign.gd.

const LIE := 2.6                      # s a body stays after the fall
const FADE := 0.7

var ctx: Ctx
var q: PView
var body := PlayerBody.new()
var tag := PlayerSign.new()
var _color: int = -1
var _row_t: float = 0.0
var _row: Dictionary = {}
var _dead_t: float = 99.0             # s since they died, 99 = long gone
var _alive: bool = false
var _skip: float = 0.0
var _spot: Vector3                    # where they fell

func setup(c: Ctx, view: PView) -> void:
	ctx = c
	q = view
	name = "Player%d" % q.id
	add_child(body)
	body.setup(q, ctx.world)
	add_child(tag)
	tag.setup()
	_alive = q.id == ctx.my_id         # my own body appears in the moment I fall
	_dead_t = 0.0 if _alive else 99.0

func update(dt: float) -> void:
	q.cast_t = maxf(0.0, q.cast_t - dt)
	_row_t -= dt
	if _row_t <= 0.0:
		_row_t = 0.1
		_row = ctx.row(q.id)
		_dress()
	if q.has("DEAD"):
		_lie(dt)
		return
	if not _alive:
		_alive = true
		visible = true
		body.rig.paint("fade", 1.0)
		if _dead_t < 90.0 or ctx.time > 4.0:
			body.pop(7.0)
	_dead_t = 0.0
	var is_down: bool = q.has("DOWN")
	var sit: bool = q.has("SIT") and not is_down
	position = q.pos
	rotation = Vector3(0.0, q.yaw + PI, 0.0)
	if sit:
		var chair: Dictionary = _chair()
		if not chair.is_empty():
			var f: Vector3 = Player.facing_of(chair)
			rotation.y = atan2(f.x, f.z)
	if q.ride > 0.01 and not is_down: # sideways on the ice, into the turn
		rotation = Vector3(0.0, rotation.y + 0.7 * q.ride, 0.0)
		body.rotation = Vector3(0.12, 0.0, -q.bank * 1.25 + sin(ctx.time * 2.2) * 0.03) * q.ride
	elif body.rotation != Vector3.ZERO:
		body.rotation = Vector3.ZERO
	var tube: SlidePath = SlidePath.of(ctx.grid, q.pos, 0.2) if q.has("SLIDE") else null
	if tube: # lies along the water slide
		basis = SlidePose.rider(tube, q.pos, q.yaw)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var to: Vector3 = q.pos + Vector3(0.0, 1.0, 0.0) - (cam.global_position if cam else Vector3.ZERO)
	var far: float = to.length()
	var me: bool = q.id == ctx.my_id or (ctx.player != null and ctx.player.spectating == q.id)
	tag.update(_row, me, is_down, sit, far, ctx.time)
	# The place is new every frame, the pose not: every second or third one for whoever is not close, never less than 45 a second.
	_skip += dt
	var every: int = 3 if far > 22.0 or (cam and to.dot(-cam.global_basis.z) < -2.0) else (2 if far > 6.0 else 1)
	if _skip < 0.022 and (Engine.get_process_frames() + q.id) % every != 0:
		return
	body.update(_skip, _row, far)
	_skip = 0.0

## Falls over, stays a moment, goes up in crumbs. Whoever was dead before I looked is not there at all.
func _lie(dt: float) -> void:
	if not _alive:
		visible = false
		return
	if _dead_t == 0.0:
		var low: bool = body.state.begins_with("downed")
		body.state = "death"
		body.rig.play("death", 0.2, true, 0.75 if low else 0.0)
		body.rig.speed(1.0)
		body.hand.visible = false
		tag.visible = false
		_spot = position
	_dead_t += dt
	position = _spot
	body.rig.advance(dt)
	if _dead_t > LIE:
		body.rig.paint("fade", clampf(1.0 - (_dead_t - LIE) / FADE, 0.0, 1.0))
	if _dead_t > LIE + FADE:
		_alive = false
		visible = false
		tag.visible = true
		body.hand.visible = true

func _chair() -> Dictionary:
	for it: Dictionary in ctx.grid.items.values():
		if it.get("kind") == "chair":
			return it
	return {}

func _dress() -> void:
	var c: int = clampi(int(_row.get("color", 0)), 0, E.COLORS.size() - 1)
	if c != _color:
		_color = c
		body.dye(E.COLORS[c])
	tag.dress(str(_row.get("name", "Player %d" % q.id)), E.COLORS[c])

## World position of a fist (or the elbow above it) for things strapped to the arms. side 1 = right.
func arm_point(side: float, fist: bool) -> Vector3:
	var key: String = ("hand_" if fist else "fore_") + ("r" if side > 0.0 else "l")
	if not body.rig.has_bone(key):
		return global_transform * Vector3(-0.28 * side, 1.25, 0.45 if fist else 0.1)
	return body.rig.point(key)
