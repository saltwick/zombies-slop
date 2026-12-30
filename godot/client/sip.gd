extends Node3D
## The moment of drinking at a bar: my left hand lifts the glass, tips it and puts it away. Others hear it and see a splash of its colour.

const HOLD := [Vector3(-0.15, -0.12, -0.36), Vector3(0.25, 0.1, 0.12)]
const MOUTH := [Vector3(-0.045, -0.085, -0.25), Vector3(1.05, 0.12, 0.05)]
const REST := [Vector3(-0.24, -0.62, -0.28), Vector3(0.4, 0.1, 0.2)]
const ELBOW := Vector3(-0.34, -0.62, -0.02)

var ctx: Ctx
var _hand := HandModel.new("l")
var _glass: Node3D
var _t: float = -1.0
var _secs: float = 1.4
var _pos: Vector3 = REST[0]
var _rot: Vector3 = REST[1]
var _color := Color.WHITE

func setup(c: Ctx) -> void:
	ctx = c
	name = "Sip"
	add_child(_hand)
	_hand.set_pose("fist")
	visible = false
	_secs = float(Data.t("economy").get("bar", {}).get("gulp", 1.4))
	ctx.on("bar", _on_bar)
	ctx.on("phase", func(_e: Dictionary) -> void: _stop())
	ctx.on("drink_end", func(e: Dictionary) -> void:
		ctx.sound("bar_end")
		ctx.toast(Data.text("ev_drink_end", {"name": UiData.name_of("drink", str(e["drink"]))}), Pal.PAPER))

func _on_bar(e: Dictionary) -> void:
	var id: String = str(e.get("drink", ""))
	_color = Color(str(Data.row("drinks", id).get("color", "#ffffff")))
	if int(e.get("pid", -1)) != ctx.my_id:
		var who: PView = ctx.players.get(int(e.get("pid", -1)))
		if who != null:
			ctx.sound("bar_gulp", {"pos": who.pos + Vector3.UP * 1.5})
			if ctx.fx:
				ctx.fx.burst(who.pos + Vector3.UP * 1.6, _color, 8, 1.6, 0.05)
		return
	if get_parent() != ctx.camera and ctx.camera:
		reparent(ctx.camera, false)
	if _glass:
		_glass.queue_free()
	_glass = _make("drink_" + id)
	_hand.add_child(_glass)
	_hand.wear(str(ctx.me.get("gloves", "plain")))
	if ctx.weapons and ctx.weapons.get("view") and not ctx.weapons.view.feel.is_empty():
		GunLook.set_view(float(ctx.weapons.view.feel.get("view_fov", 54.0)))
	_t = 0.0
	ctx.sound("bar_gulp")

## The same model as on the bar, in the material of things held in front of the eye.
func _make(model: String) -> Node3D:
	var path: String = str((Data.t("assets").get("props", {}) as Dictionary).get(model, ""))
	if path == "" or not ResourceLoader.exists(path):
		return Node3D.new()
	var n: Node3D = (load(path) as PackedScene).instantiate()
	var clear := StandardMaterial3D.new()     # the glass itself would sit in the wrong place without that material's own lens: leave it out
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.albedo_color = Color(1, 1, 1, 0)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 4.0
		for s: int in mi.mesh.get_surface_count():
			var m: BaseMaterial3D = mi.mesh.surface_get_material(s) as BaseMaterial3D
			var glass: bool = m != null and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			mi.set_surface_override_material(s, clear if glass else GunLook.material(m, {}, true))
	n.scale = Vector3.ONE * 0.4
	n.position = Vector3(0.0, 0.0, -0.03)
	return n

func _stop() -> void:
	_t = -1.0
	visible = false
	_away(false)

func _away(on: bool) -> void: # the gun leaves my left hand out meanwhile
	if ctx.weapons and ctx.weapons.get("view"):
		ctx.weapons.view.left_away = on

func _process(dt: float) -> void:
	if ctx == null or _t < 0.0:
		return
	_t += dt
	var k: float = _t / _secs
	if k >= 1.3 or ctx.player.dead or ctx.player.down:
		_stop()
		_pos = REST[0]
		_rot = REST[1]
		return
	var to: Array = HOLD if k < 0.2 else (MOUTH if k < 0.82 else REST)
	var e: float = 1.0 - exp(-dt * (16.0 if k < 0.2 else 11.0))
	_pos = _pos.lerp(to[0], e)
	_rot = _rot.lerp(to[1] + (Vector3(sin(_t * 21.0) * 0.05 + (k - 0.2) * 0.7, 0, 0) if to == MOUTH else Vector3.ZERO), e)
	visible = not ctx.player.free_cam
	_away(k < 1.1)
	_hand.transform = Transform3D(Basis.from_euler(_rot), _pos)
	_hand.aim(ELBOW, 0.85)
