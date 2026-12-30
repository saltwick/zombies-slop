class_name CaseView
extends RefCounted
## The luggage case: its lid swings back while somebody's reel runs, then what came out of it hangs above it with its name until its owner takes it.
## Everything follows from ctx.G.cases, so all players see it, whoever joins in between too. Closed it has no sign, no price and no light on purpose: nobody is told.

const OPEN := 1.85                       # radians the lid swings back
const HANG := Vector3(0, 0.95, 0.05)
const SLEEVE := Vector3(0.191, -0.149, 0.36)   # palm to elbow of the right open glove, see tools/blender/arms_gloves.py
const NEAR := 3.2                        # closer than this the prompt and the card say what it is

var ctx: Ctx
var id: String
var _props: PropsView
var _row: Dictionary
var _lid: float = 0.0
var _speed: float = 0.0
var _s: String = "idle"
var _since: float = 0.0
var _item: Node3D = null
var _tag: Label3D = null

func _init(props: PropsView, row: Dictionary) -> void:
	ctx = props.ctx
	_props = props
	_row = row
	id = str(row["it"]["id"])
	ctx.on("g", func(_e: Dictionary) -> void: _state())

func _state() -> void:
	var k: Dictionary = (ctx.G.get("cases", {}) as Dictionary).get(id, {})
	var s: String = str(k.get("s", "idle"))
	if s == _s:
		return
	if s == "idle":
		ctx.sound("crateOpen", {"pos": (_row["node"] as Node3D).global_position, "rate": 0.7})
	_s = s
	_since = ctx.time - float(k.get("t", 0.0))
	if _item:
		_item.queue_free()
		_item = null
	if s == "wait" and not (k["item"] as Array).is_empty():
		_item = _make(k["item"])
		(_row["node"] as Node3D).add_child(_item)
		_label(k["item"])
	elif _tag:
		_tag.queue_free()
		_tag = null

## Clear enough to read from across the room: this is what I ran back for.
func _label(it: Array) -> void:
	var kind: String = ReelPanel.kind_of(it)
	var s: String = UiData.name_of(kind, it[1])
	if it[0] == "gun":
		s += "\n" + TierBadge.title(TierBadge.id_of(it[2]))
	_tag = WorldText.label(s, 0.24, ReelPanel.tone(it).lerp(Color.WHITE, 0.35), true, PropsView.TAG_REACH)
	_tag.position = Vector3(0, 1.62, 0.05)
	(_row["node"] as Node3D).add_child(_tag)

func _make(it: Array) -> Node3D:
	if it[0] == "gun":
		return _props.gun_model(it[1], 1.15, {"tier": E.TIERS[clampi(int(it[2]), 0, E.TIERS.size() - 1)]})
	var out := Node3D.new()
	if it[0] == "knife":
		var knife: Node3D = KnifeModels.make(it[1])
		knife.scale = Vector3.ONE * 2.6
		knife.rotation.x = 0.45
		out.add_child(knife)
		return out
	# Two gloves held up out of the case, backs to whoever opened it. The sleeves run straight down into it.
	for side: String in ["l", "r"]:
		var mi := MeshInstance3D.new()
		mi.mesh = HandModel.meshes(it[1]).get("open_" + side)
		var k: float = -1.0 if side == "l" else 1.0
		var arm: Vector3 = (SLEEVE * Vector3(k, 1, 1)).normalized()
		var back: Vector3 = (Vector3.UP - arm * arm.y).normalized()
		mi.basis = Basis(Vector3.UP, Vector3.LEFT, Vector3.UP.cross(Vector3.LEFT)) * Basis(-arm, back, (-arm).cross(back)).transposed() * Basis.from_scale(Vector3.ONE * 1.6)
		mi.position = Vector3(0, -0.12, 0.2 * k)
		if mi.mesh:
			for i: int in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, GunLook.material(mi.mesh.surface_get_material(i), {}, false))
		out.add_child(mi)
	return out

func tick(t: float, dt: float) -> void:
	var goal: float = 0.0 if _s == "idle" else OPEN
	if Ui.motion() or goal < _lid: # a heavy lid: it overshoots a little and settles
		_speed += ((goal - _lid) * 60.0 - _speed * 9.0) * minf(dt, 0.03)
		_lid += _speed * minf(dt, 0.03)
		if _lid < 0.0:
			_lid = 0.0
			_speed *= -0.25
	else:
		_lid = goal
		_speed = 0.0
	_props._move(_row, "lid", Vector3.ZERO, Basis(Vector3.RIGHT, -_lid))
	if _tag:
		_tag.visible = ctx.camera.global_position.distance_to(_tag.global_position) > NEAR
	if _item:
		var up: float = smoothstep(0.0, 0.5, ctx.time - _since)
		_item.position = Vector3(0, 0.3, 0).lerp(HANG, up) + Vector3.UP * sin(t * 2.0) * 0.03 * up
		_item.scale = Vector3.ONE * lerpf(0.4, 1.0, up)
		_item.rotation.y = PI * 0.5 + sin(t * 1.1) * 0.5
