class_name SpellRig
extends Node
## Both ends of a spell in one process: the real client side (Player, SpellCasting) talks to the real sim without a network.
## Time only runs when told, in frames of any length. `lag` = seconds a message takes each way.

class TestCtx:
	extends Ctx
	var out: Callable
	var said: Array = []
	func send(m: Dictionary) -> void:
		said.append(m)
		out.call(m)
	func toast(_t: String, _c: Color = Color.WHITE) -> void: pass

var magic: MagicRig
var ctx: TestCtx
var ab: SpellCasting
var p: SimPlayer
var lag: float = 0.05
var now: float = 0.0
var step_t: float = 0.0
var log: Array = []                # events the client got
var _up: Array = []                # [when, message]
var _down: Array = []

func start(players: int = 1) -> void:
	Settings.set_process(false)
	magic = MagicRig.new(players)
	p = magic.p
	ctx = TestCtx.new()
	ctx.out = func(m: Dictionary) -> void: _up.append([now + lag, m])
	ctx.grid = magic.sim.grid
	ctx.ground = GroundPatches.new()
	ctx.on("surf", ctx.ground.on_surf)
	ctx.scene = Node3D.new()
	add_child(ctx.scene)
	ctx.camera = Camera3D.new()
	ctx.scene.add_child(ctx.camera)
	var fx: Node3D = (load("res://client/fx/fx.gd") as GDScript).new()
	ctx.scene.add_child(fx)
	fx.setup(ctx)
	ctx.my_id = p.id
	var body := Player.new()
	body.auto = true
	add_child(body)
	body.set_process(false)
	body.setup(ctx)
	ab = SpellCasting.new()
	ctx.scene.add_child(ab)
	ab.set_process(false)
	ab.setup(ctx)
	sync()
	body.mover.place(p.pos)

## My row as the server would send it, and my stats from the same upgrades.
func sync() -> void:
	magic.run(0.1)
	var g: Dictionary = {}
	for m: Dictionary in magic.log:
		if m["t"] == "g":
			g = m
	ctx.G = g
	ctx.me = ctx.row(p.id)
	ctx.stats = p.stats
	ctx.player.mover.stats = p.stats

func learn(school: String, ups: Array = []) -> void:
	magic.learn(p, school, ups)
	magic.sim.touch_state(false)
	for i: int in 6:
		frame(0.05)

## One picture on the client; the sim steps along at its own 20 a second.
func frame(dt: float) -> void:
	now += dt
	step_t += dt
	ctx.time += dt
	ctx.player.mover.step(dt)
	while not _up.is_empty() and _up[0][0] <= now:
		magic.sim.message(p, _up.pop_front()[1])
	while step_t >= 0.05:
		step_t -= 0.05
		magic.sim.message(p, ctx.player.packet())
		magic.sim.step(0.05)
		for m: Dictionary in magic.read():
			_down.append([now + lag, m])
	while not _down.is_empty() and _down[0][0] <= now:
		var m: Dictionary = _down.pop_front()[1]
		if m["t"] == "g":
			ctx.G = m
			ctx.me = ctx.row(p.id)
		elif m["t"] == "e":
			log.append(m)
			ctx.emit(str(m["k"]), m)
	_views()
	ctx.player.rig.place_first(ctx.player.pos, ctx.player.yaw, ctx.player.pitch, 0.0)
	ab._process(dt)

func _views() -> void:
	for id: int in ctx.zombies.keys():
		if not magic.sim.zombies.has(id):
			ctx.zombies.erase(id)
	for z: Zom in magic.sim.zombies.values():
		var v: ZView = ctx.zombies.get(z.id)
		if v == null:
			v = ZView.new()
			v.id = z.id
			ctx.zombies[z.id] = v
		v.pos = z.pos
		v.state = z.state
		v.radius = z.radius
		v.height = z.height

func run(secs: float, fps: float = 60.0) -> void:
	for i: int in roundi(secs * fps):
		frame(1.0 / fps)

func key(action: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = on
	ab._unhandled_input(e)

## The key of the slot this spell is in.
func slot_key(spell: String) -> String:
	var i: int = p.spells.find(spell)
	return SpellInput.KEYS[i] if i >= 0 and i < 3 else ""

## These and nothing else, one per slot, "" = empty.
func carry(spells: Array) -> void:
	p.spells.assign(spells)
	while p.spells.size() < 2:
		p.spells.append("")
	magic.sim.refresh_stats(p)
	magic.sim.touch_state(false)
	for i: int in 6:
		frame(0.05)

func tap(action: String, fps: float = 60.0) -> void:
	key(action, true)
	frame(1.0 / fps)
	key(action, false)

func face(to: Vector3) -> void:
	var d: Vector3 = to - ab.eye()
	ctx.player.yaw = atan2(-d.x, -d.z)
	ctx.player.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func heard(k: String, a: String = "") -> Array:
	return log.filter(func(m: Dictionary) -> bool: return m["k"] == k and (a == "" or m.get("a") == a))

func _exit_tree() -> void:
	if ctx:
		ctx.dispose()
	if magic:
		magic.done()
