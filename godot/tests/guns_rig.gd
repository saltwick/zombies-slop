class_name GunsRig
extends Node
## The weapons module alone: a stand-in ctx, an empty test space, time that only runs when told. For tests/test_guns_*.gd and the range.

class Body:
	extends Node
	var yaw: float = 0.0
	var pitch: float = 0.0
	var down: bool = false
	var dead: bool = false
	var seated: bool = false
	var dancing: bool = false
	var spectating: bool = false
	var auto: bool = true
	var pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var on_ground: bool = true
	var sprint: bool = false
	var sliding: bool = false
	var bob: float = 0.0
	var mover: Variant = null
	var rig: Variant = null
	var kicks: float = 0.0
	func locked() -> bool: return true
	func kick(a: float, _side: float = INF) -> void: kicks += a
	func shake(_a: float) -> void: pass

class World: # a floor at 0 and one wall across z = wall_z
	extends RefCounted
	var wall_z: float = -40.0
	var quest: Dictionary = {}
	func ray(o: Vector3, d: Vector3, most: float) -> float:
		return ray_hit(o, d, most)["dist"]
	func ray_hit(o: Vector3, d: Vector3, most: float) -> Dictionary:
		var out: Dictionary = {"dist": most, "pos": o + d * most, "normal": Vector3.UP, "kind": ""}
		if d.y < -1e-6 and -o.y / d.y < out["dist"]:
			out = {"dist": -o.y / d.y, "normal": Vector3.UP, "kind": "floor"}
		if d.z < -1e-6 and (wall_z - o.z) / d.z < out["dist"]:
			out = {"dist": (wall_z - o.z) / d.z, "normal": Vector3.BACK, "kind": "wall"}
		out["pos"] = o + d * float(out["dist"])
		return out
	func floor_at(_p: Vector3, _y: float = 0.0) -> float: return 0.0
	func blocked(_p: Vector3, _r: float = 0.0, _h: float = 0.0, _s: float = 0.0) -> bool: return false

class FakeCtx:
	extends RefCounted
	var G: Dictionary = {"phase": "play", "round": 1, "players": []}
	var me: Dictionary = {}
	var my_id: int = 1
	var stats := Stats.new()
	var zombies: Dictionary[int, ZView] = {}
	var players: Dictionary[int, PView] = {}
	var time: float = 0.0
	var dt: float = 0.0
	var dev: bool = true
	var camera: Camera3D
	var player: Body
	var ground: GroundPatches
	var grid := World.new()
	var scene: Node3D
	var fx: Node
	var hud: Node
	var audio: Node
	var abilities: Node
	var weapons: Node
	var world: Node
	var game: Node
	var sent: Array[Dictionary] = []
	var heard: Array[String] = []
	var _on: Dictionary = {}
	func on(kind: String, fn: Callable) -> void: (_on.get_or_add(kind, []) as Array).append(fn)
	func off(kind: String, fn: Callable) -> void: (_on.get(kind, []) as Array).erase(fn)
	func emit(kind: String, data: Dictionary = {}) -> void:
		for fn: Callable in _on.get(kind, []): fn.call(data)
	func send(m: Dictionary) -> void: sent.append(m)
	func setting(key: String) -> Variant: return Settings.value(key)
	func menu_open() -> bool: return false
	func playing() -> bool: return G["phase"] == "play"
	func sound(name: String, _o: Dictionary = {}) -> void: heard.append(name)
	func toast(_t: String, _c: Color = Color.WHITE) -> void: pass
	func of(t: String) -> Array: return sent.filter(func(m: Dictionary) -> bool: return m["t"] == t)

var ctx := FakeCtx.new()
var w: Weapons
var view: SubViewport

func setup(size: Vector2i = Vector2i(16, 16)) -> void:
	view = SubViewport.new()
	view.size = size
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if size.x > 16 else SubViewport.UPDATE_DISABLED
	add_child(view)
	ctx.scene = Node3D.new()
	view.add_child(ctx.scene)
	ctx.camera = Camera3D.new()
	ctx.camera.near = 0.05
	ctx.camera.fov = CameraRig.base_fov()
	ctx.camera.position = Vector3(0.0, 1.65, 0.0)
	ctx.scene.add_child(ctx.camera)
	ctx.player = Body.new()
	add_child(ctx.player)
	ctx.me = {"id": 1, "weapons": [Guns.fresh("pistol")], "cur": 0, "knife": "bowie", "gloves": "plain", "fx": [], "down": false, "dead": false}
	w = Weapons.new()
	ctx.scene.add_child(w)
	w.set_process(false)
	w.setup(ctx)

func give(id: String, more: Dictionary = {}) -> void:
	ctx.me["weapons"] = [Guns.fresh(id).merged(more, true)]
	ctx.me["cur"] = 0
	w.sync()

func zombie(id: int, at: Vector3, type: String = "walker") -> ZView:
	var z := ZView.new()
	z.id = id
	z.type = type
	z.pos = at
	z.p0 = at
	z.p1 = at
	ctx.zombies[id] = z
	return z

func step(secs: float, dt: float = 1.0 / 60.0) -> void:
	var t: float = 0.0
	while t < secs - 1e-5:
		var d: float = minf(dt, secs - t)
		ctx.time += d
		ctx.dt = d
		if ctx.player.on_ground:
			ctx.player.bob += Vector2(ctx.player.vel.x, ctx.player.vel.z).length() * d * 1.7
		ctx.camera.rotation = Vector3(ctx.player.pitch, ctx.player.yaw, 0.0)
		w.update(d)
		t += d

func grab() -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()

func _exit_tree() -> void:
	# Mirror Ctx.dispose(). The shield owns a reference back to the fake context.
	ctx._on.clear()
