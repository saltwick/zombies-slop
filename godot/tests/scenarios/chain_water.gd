extends "res://tests/scenario.gd"
## Chain Lightning into the Pump Room's water with nobody to aim at. --map=resort

func run(c: Ctx) -> void:
	var old: int = c.get_instance_id()
	App.net.send({"t": "dev", "cmd": "layout", "panel": true, "group": "cellar", "option": "flooded"})
	if not await until(func() -> bool: return App.state == "game" and App.ctx != null and App.ctx.get_instance_id() != old, 40.0):
		check(false, "restart with a flooded cellar")
		return
	c = App.ctx
	ctx = c
	await wait(1.0)
	for cmd: String in ["god", "doors", "power", "killall"]:
		dev(cmd)
	dev("calm", {"on": true})
	dev("spell", {"id": "chain_lightning", "slot": 0})
	await wait(1.0)
	await wait(4.0)
	await tp(Vector3(48.58, -4.0, 53.02))
	look_at(Vector3(54.0, -3.65, 51.5))
	await wait(1.0)
	await shot("chain_water_aim")
	check(c.abilities.schools.lightning._water().is_finite(), "there is water where I look")
	hold("cast", true)
	await wait(0.22)
	await shot("chain_water_bolt")
	await wait(0.8)
	await shot("chain_water_hold")
	hold("cast", false)
	await wait(0.3)
	await shot("chain_water_after")
	check(float(c.abilities.book.cds.get("chain_lightning", 0.0)) > 4.0, "it counted")
