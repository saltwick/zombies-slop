extends TestCase
## A zombie that tore down a whole boarded window has to walk on from there. It used to count the tearing as "stuck" and was sent to another hole.

const Rig := preload("res://tests/ai_rig.gd")

func test_walks_on_after_a_boarded_window() -> void:
	for map: String in ["classic", "big"]:
		var r := Rig.new(map)
		var sp := r.sim.module("spawner") as SpawnerModule
		sp._build()
		for i: int in mini(4, sp._windows.size()):
			_window(r, sp, i, map)
		r.done()

func _window(r: Rig, sp: SpawnerModule, i: int, map: String) -> void:
	r.player().god = true
	var z: Zom = r.sim.add_zombie("walker", r.player().pos, 0.0)
	sp.place(z, sp._windows[i])
	var w: AiMap.Win = r.z.brain_of(z).win
	var way: Vector3 = w.inside - w.outside
	r.move(r.player(), w.inside + Vector3(way.x, 0, way.z).normalized() * 8.0)
	ok(r.until(14.0, func() -> bool: return z.win.is_empty()), "%s window %d: got in" % [map, i])
	var worst: float = 0.0
	for k: int in 30:
		var last: Vector3 = z.pos
		r.step()
		worst = maxf(worst, Vector2(z.pos.x - last.x, z.pos.z - last.z).length())
	ok(worst < 1.0 and z.win.is_empty(), "%s window %d: walks on, longest step %.1f m" % [map, i, worst])
	r.sim.kill_zombie(z) if r.sim.has_method("kill_zombie") else z.set("hp", 0.0)
