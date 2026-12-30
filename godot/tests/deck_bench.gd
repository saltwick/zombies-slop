extends Node
## Reproducible range comparison. Run with godot --headless --path . res://tests/deck_bench.tscn.
const Deck := preload("res://sim/deck.gd")
const Kit := preload("res://tests/toys_kit.gd")
const SAMPLES := 16

func _ready() -> void:
	for size: int in [16, 4]:
		_compare(size)
	get_tree().quit()

func _compare(size: int) -> void:
	for wave: int in [10, 20, 30]:
		for weapon: String in ["cards", "m60"]:
			var kills: float = 0
			var spent: float = 0
			for i: int in SAMPLES:
				var result: Vector2 = _range(wave, weapon, 234 + i, size)
				kills += result.x
				spent += result.y
			print("Crowd %d round %d %s, %d runs, %.2f kills, %.2f unplayed" % [size, wave, weapon, SAMPLES, kills / SAMPLES, spent / SAMPLES])

func _range(wave: int, weapon: String, sample: int, size: int) -> Vector2:
	var k := Kit.make(wave)
	var sim: Sim = k.sim
	sim.add_module(load("res://sim/combat.gd").new(), "combat")
	sim.hold_rounds = true
	var p: SimPlayer = k.player()
	sim.rng.seed = sample
	var w: Dictionary = k.arm(p, weapon, weapon == "m60")
	if weapon == "m60":
		w.tier = 3
		sim.refresh_stats(p)
	var aim := RandomNumberGenerator.new()
	aim.seed = sample
	var d: Deck = sim.module("cards").deck_for(p)
	var next: float = 0
	var bullets: int = 0
	p.pitch = -0.25
	for tick: int in 1000:
		sim.ticks += 1
		if tick % 20 == 0:
			for i: int in size - sim.zombies.size():
				k.zombie(p.pos + Vector3(aim.randf_range(-2.5, 2.5), 0, -aim.randf_range(4, 10)), "walker", k.hp())
			sim.rehash()
		if weapon == "cards":
			if tick % 16 == 0 and d.owner == p:
				d.bot_play(p)
		elif sim.now + 0.0001 >= next:
			next += 60.0 / float(Guns.def("m60").rpm)
			bullets += 1
			sim.message(p, {"t": "fire", "w": weapon, "o": p.pos + Vector3.UP * 1.5, "d": [Vector3.FORWARD]})
			var ids: Array = sim.zombies.keys()
			if not ids.is_empty() and aim.randf() < 0.9:
				var hits: Array = [[ids[0], aim.randf() < 0.5]]
				if ids.size() >= 2 and aim.randf() < 0.5:
					hits.append([ids[1], false])
				sim.message(p, {"t": "hit", "w": weapon, "h": hits})
			if bullets % Guns.mag(w) == 0:
				next += float(Guns.def(weapon).reload)
		k.run(0.05)
	var unplayed: int = 0
	if weapon == "cards":
		unplayed = 40 - d.pages
		for e: Dictionary in k.of("card"):
			if e.left >= 0:
				unplayed -= 1
	var result := Vector2(p.kills, unplayed)
	k.done()
	return result
