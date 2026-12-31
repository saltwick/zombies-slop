extends "res://tests/scenario.gd"
## Every knife's show-off, frozen at many moments, to see where it runs through the hand. --only=bowie --n=12

func run(c: Ctx) -> void:
	await wait(1.0)
	dev("god")
	dev("calm", {"on": true})
	await press("slot4")
	await wait(1.0)
	var v: KnifeView = c.weapons.knife.view
	v.set_process(false)
	var n: int = int(Args.text("n", "12"))
	var from: float = float(Args.text("from", "0"))
	var to: float = float(Args.text("to", "1"))
	for id: String in Args.text("only", "bowie,huntsman,m9,falchion,gut,flip,butterfly,karambit,gold").split(","):
		for i: int in n:
			var k: float = lerpf(from, to, (i + 0.5) / n)
			c.me["knife"] = id
			v.freeze(id, "inspect", k)
			await frames(1)
			for q: int in 12: # the hand turns slowly to where it belongs
				v.freeze(id, "inspect", k)
				await frames(1)
			await shot("%s_%02d" % [id, i])
