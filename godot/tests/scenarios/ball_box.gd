extends "res://tests/scenario.gd"
## Ball Lightning between big ones, frame by frame: no edge of a card may show. --map=big

func run(c: Ctx) -> void:
	await wait(1.0)
	for cmd: String in ["god", "doors", "power", "killall"]:
		dev(cmd)
	dev("calm", {"on": true})
	dev("spell", {"id": "chain_lightning", "slot": 0})
	dev("glow", {"id": "chain_ball"})
	await wait(4.5)
	await tp(Vector3(80.0, 0.0, 62.75))
	look_at(Vector3(79.8, 1.5, 70.0))
	for i: int in 3:
		dev("spawn", {"ty": "brute", "n": 1, "pos": Vector3(79.0 + i * 0.8, 0.0, 68.0 + i * 0.7), "hp": 100000})
	await wait(1.4)
	hold("cast", true)
	await wait(0.25)
	hold("cast", false)
	print("glow ", c.me.get("glow"))
	for i: int in 24:
		await wait(0.02)
		await shot("ball_box_%02d" % i)
	check(shots == 24, "all pictures")
