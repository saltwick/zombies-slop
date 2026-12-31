class_name Game
extends Node3D
## One running game on this machine: builds ctx, the grid and all modules, and feeds them the server's messages.
## Made by App when a round starts, thrown away when the lobby comes back or the map layout changes.

var ctx: Ctx
var assets: Array[Resource] = []
var layout_key: String = ""
var failed: Array[String] = []
var _fx: Array = []
var _first_state := true

static func key_of(g: Dictionary) -> String:
	return "%s|%s|%s" % [g.get("run", 0), g.get("map", ""), var_to_str(g.get("layout", {}))]

func setup(net: NetClient, prepared: RefCounted) -> void:
	ctx = prepared.context
	assets = prepared.assets
	var g: Dictionary = prepared.state
	name = "Game"
	layout_key = key_of(g)
	ctx.game = self
	ctx.scene = self
	ctx.net = net
	ctx.my_id = net.my_id
	ctx.dev = Args.dev()
	ctx.ground = GroundPatches.new()
	ctx.camera = Camera3D.new()
	ctx.camera.near = 0.05
	ctx.camera.far = 260.0
	ctx.camera.rotation_order = EULER_ORDER_YXZ
	ctx.camera.current = true
	add_child(ctx.camera)
	ctx.on("surf", ctx.ground.on_surf)
	ctx.on("welcome", func(_e: Dictionary) -> void: ctx.ground.clear())
	_apply_state(g)
	_add(EntitySync.new(), "EntitySync")
	_add(Player.new(), "Player")
	_add((load("res://client/entities/remote_players.gd") as GDScript).new(), "RemotePlayers")

var _next := 0
func add_modules() -> bool:
	# Give the transport and the loading page another frame after expensive setups.
	var until := Time.get_ticks_usec() + 5000
	while _next < ClientModules.LIST.size():
		var path: String = ClientModules.LIST[_next]
		_next += 1
		Trail.mark("module " + path.get_file().get_basename())
		if path == "res://world/view/world_view.gd":
			_add(ctx.world, "WorldView")
		elif ResourceLoader.exists(path):
			_add(_make(path), path.get_file().get_basename().to_pascal_case())
		if Time.get_ticks_usec() >= until:
			return false
	ctx.emit("g", ctx.G)
	ctx.emit("phase", {"now": ctx.G.get("phase"), "was": "lobby"})
	return true

func _make(path: String) -> Node:
	var res: Resource = load(path)
	if res is PackedScene:
		return res.instantiate()
	if res is GDScript and res.can_instantiate():
		var made: Variant = res.new()
		if made is Node:
			return made
	failed.append(path)
	push_error("client module skipped: " + path)
	return null

func _add(n: Node, node_name: String) -> void:
	if n == null:
		return
	n.name = node_name
	add_child(n)
	if n.has_method("setup"):
		n.call("setup", ctx)

# ---- messages, in the order the server sent them ----
func on_message(m: Dictionary) -> void:
	match m["t"]:
		"g":
			var was: String = str(ctx.G.get("phase", "lobby"))
			_apply_state(m)
			ctx.emit("g", m)
			if was != str(m["phase"]):
				ctx.emit("phase", {"now": m["phase"], "was": was})
		"welcome":
			ctx.my_id = int(m["id"])
			ctx.emit("welcome", m)
		"e":
			var kind: String = str(m.get("k", ""))
			if kind == "boom" and int(m.get("by", 0)) == ctx.my_id and E.WEAPONS.has(str(m.get("w", ""))) or kind == "boom" and str(m.get("w", "")) == "grenade" and int(m.get("by", 0)) == ctx.my_id:
				return # my own shot: drawn when it went off here
			Trail.count(kind)
			ctx.emit(kind, m)
			ctx.emit("event", m)

func _apply_state(g: Dictionary) -> void:
	ctx.G = g
	ctx.me = ctx.row(ctx.my_id)
	var doors: Dictionary = g.get("doors", {})
	for id: String in doors:
		if doors[id] and not ctx.grid.open.has(id):
			ctx.grid.set_open(id, true)
	var fx: Array = ctx.me.get("fx", [])
	if _first_state or fx != _fx:
		_first_state = false
		_fx = fx
		var ids: Array[String] = []
		ids.assign(fx)
		ctx.stats.rebuild(ids)
		ctx.emit("stats")
	ctx.stats.sync_buffs(ctx.me.get("buffs", []))

func _process(dt: float) -> void:
	ctx.dt = dt
	ctx.time += dt
