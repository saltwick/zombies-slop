extends "res://tests/scenario.gd"
## The four dials of the quest: numbers over them, one sign each, a turn changes the sign. --map=big

func run(c: Ctx) -> void:
	await wait(1.0)
	for cmd: String in ["god", "doors", "power", "killall"]:
		dev(cmd)
	dev("calm", {"on": true})
	await wait(5.0)
	var d: Dictionary = c.grid.items["dial1"]
	await tp(d["pos"] + (d["facing"] as Vector3) * 3.4 + Vector3(1.0, 0, 0))
	look_at(d["pos"] + Vector3(1.0, 0.9, 0))
	await wait(0.5)
	await shot("dials_before")
	for step: int in 3:
		dev("story", {"n": 1})
		await wait(0.3)
	print("step ", c.G["quest"]["step"], " ", c.G["quest"]["dials"])
	c.send({"t": "use", "id": "dial1"})
	await wait(1.0)
	print("dials ", c.G["quest"]["dials"])
	await shot("dials_after")
