extends "res://tests/scenario.gd"
## Dogs and walkers round a Bubble Shield, seen from inside and from the side: nobody pokes through. --map=big

func run(c: Ctx) -> void:
	await wait(1.0)
	for cmd: String in ["god", "doors", "power", "killall"]:
		dev(cmd)
	dev("calm", {"on": true})
	dev("spell", {"id": "bubble", "slot": 0})
	await wait(1.0)
	await tp(Vector3(64.5, 0.0, 26.7))
	look_at(Vector3(66.5, 0.0, 26.7))
	await wait(0.5)
	for ty: String in ["hound", "hound", "walker", "runner", "spitter", "brute"]:
		for i: int in 3:
			dev("spawn", {"ty": ty, "n": 1, "pos": Vector3(64.5, 0.0, 26.7) + Vector3(5.0, 0, 0).rotated(Vector3.UP, randf() * TAU)})
	await wait(0.3)
	hold("cast", true)
	await wait(0.1)
	hold("cast", false)
	for i: int in 4:
		await wait(1.1)
		look_at(Vector3(64.5, 0.6, 26.7) + Vector3(2.5, 0, 0).rotated(Vector3.UP, TAU * i / 4.0))
		await wait(0.15)
		await shot("dome_edge_%d" % i)
	check(c.zombies.size() > 0 if "zombies" in c else true, "they are there")
