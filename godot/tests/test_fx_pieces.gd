extends TestCase
## The shared pieces of all effects (client/fx): they stay inside their pools, they clean up, and they keep to the settings for flashes and quality.

const Fx := preload("res://client/fx/fx.gd")

class Ear extends RefCounted:
	var heard: Dictionary = {}
	var time: float = 0.0
	var my_id: int = 1
	var world = null
	var grid = null
	var camera = null
	var player = null
	var players: Dictionary = {}
	var zombies: Dictionary = {}
	var abilities = null
	var fx = null
	func on(what: String, do: Callable) -> void:
		if not heard.has(what):
			heard[what] = []
		heard[what].append(do)
	func emit(what: String, e: Dictionary) -> void:
		for c: Callable in heard.get(what, []):
			c.call(e)

var ear: Ear
var fx: Node3D
var _kept: Dictionary = {}

func _start(flashes: float = 1.0) -> void:
	await tree.process_frame
	_kept = {"flashes": Settings.value("flashes"), "graphics": Settings.value("graphics")}
	Settings.put("flashes", flashes)
	ear = Ear.new()
	fx = Fx.new()
	tree.root.add_child(fx)
	fx.setup(ear)
	fx.set_process(false)

func _done() -> void:
	fx.queue_free()
	for key: String in _kept:
		Settings.put(key, _kept[key])
	await tree.process_frame

func _run(secs: float, step: float = 0.05) -> void:
	for i: int in ceili(secs / step):
		fx._process(step)

func _new_pools() -> Array:
	return [fx.bolts.pool, fx.bolts.lines] + fx.blasts.all

func test_a_mad_minute_stays_inside_the_pools() -> void:
	await _start()
	var nodes: int = _count(fx)
	for i: int in 60:
		var p := Vector3(i * 3.0, 1.0, 0.0)
		fx.explosion(p, 4.0)
		fx.lightning(p + Vector3.UP * 8.0, p, Color.YELLOW, {"hit": true})
		fx.hoop(p, Vector3(3, 0, 0), 2.0, Color.YELLOW)
		fx.shockwave(p, 5.0)
		fx.implode(p, 4.0)
		fx.cloud(p)
		fx.rubble(p)
		fx.tracer(p, p + Vector3.ONE)
		fx._process(0.3)
	for pool: RefCounted in _new_pools():
		ok(pool.used <= pool.mesh.instance_count, "never more than the pool holds")
		ok(pool.mesh.visible_instance_count == pool.used, "only what lives is drawn")
	eq(_count(fx), nodes, "no effect adds a node")
	_run(9.0, 0.5)
	for pool: RefCounted in _new_pools():
		ok(not pool.node.visible, "an empty pool is not drawn at all")
	for l: Variant in fx.blasts.lamps:
		ok(not l.node.visible, "no lamp stays on")
	await _done()

func _count(n: Node) -> int:
	var all: int = 1
	for c: Node in n.get_children():
		all += _count(c)
	return all

func test_never_more_than_three_flashes_a_second() -> void:
	await _start()
	var lights: int = 0
	var glares: int = 0
	for i: int in 200: # four seconds, one of each every frame
		if fx.blasts.light(fx._now, Vector3.ZERO, Color.WHITE, 8.0):
			lights += 1
		if fx.blasts.glare(fx._now, Color.WHITE, 0.5):
			glares += 1
		fx._process(0.02)
	ok(lights <= 12 and lights >= 8, "%d lights in four seconds" % lights)
	ok(glares <= 12 and glares >= 8, "%d glares in four seconds" % glares)
	await _done()

func test_grenades_share_one_flash_budget() -> void:
	await _start()
	for i: int in 3:
		fx.explosion(Vector3(i * 2, 1, 0), 5.0)
		fx._process(0.12)
	eq(fx.blasts.flashes_.cursor, 0, "first burst has expired and the next two were suppressed")
	fx.explosion(Vector3(6, 1, 0), 5.0)
	eq(fx.blasts.flashes_.cursor, 2, "another star after the interval")
	await _done()

func test_no_flashes_means_no_flashes() -> void:
	await _start(0.0)
	fx.glare(Color.WHITE, 1.0)
	fx.explosion(Vector3.UP, 5.0)
	fx.lightning(Vector3.UP * 9.0, Vector3.UP, Color.YELLOW, {"hit": true})
	eq(fx.blasts.flashes_.used, 0, "no star or glare submitted")
	ok(not fx.blasts._glare.visible, "the picture never lights up")
	for l: Variant in fx.blasts.lamps:
		ok(not l.node.visible, "no lamp goes off")
	ok(fx.blasts.puffs.used > 0 and fx.bolts.pool.used > 0, "the fire and the bolt are still there")
	eq(float(fx.bolts.pool.material.get_shader_parameter("flashes")), 0.0, "the bolt knows it must not strike again and again")
	await _done()

func test_low_quality_makes_less_of_it() -> void:
	await _start()
	fx._budget = 1.0
	fx.explosion(Vector3.UP, 4.0)
	var high: int = fx.blasts.puffs.used + fx.blasts.streaks.used + fx.blasts.chunks.used
	_run(12.0, 0.5)
	fx._budget = 0.35
	fx.explosion(Vector3(20, 1, 0), 4.0)
	var low: int = fx.blasts.puffs.used + fx.blasts.streaks.used + fx.blasts.chunks.used
	ok(low * 2 < high, "low %d, high %d" % [low, high])
	ok(fx.blasts.puffs.used >= 4, "but still an explosion")
	await _done()

func test_every_weapon_goes_off_in_its_own_colour() -> void:
	await _start()
	ear.emit("boom", {"pos": Vector3.UP, "w": "raygun", "r": 3.0})
	var c: Color = fx.blasts.lamps[0].node.light_color
	ok(c.g > c.r * 2.0, "green like in the browser game")
	_run(1.0)
	ear.emit("boom", {"pos": Vector3(9, 1, 0), "w": "grenade", "r": 5.0})
	ok(fx.blasts.puffs.used > 0, "a grenade too")
	await _done()

func test_missing_parts_of_the_game_do_no_harm() -> void: # the llama's stage, the tests and the tools have no map, no player, no zombies
	await _start()
	ear.emit("powerup", {"kind": "nuke", "by": 5})
	ear.emit("powerup", {"kind": "double", "by": 1})
	ear.emit("respawn", {"pid": 3, "pos": Vector3.ZERO})
	ear.emit("tp", {"pid": 3, "pos": Vector3.ZERO})
	ear.emit("zdie", {"how": "nuke", "pos": Vector3.ZERO})
	ear.emit("poweron", {})
	_run(1.0)
	ok(true, "nothing broke")
	await _done()
