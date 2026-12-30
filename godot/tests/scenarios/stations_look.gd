extends Scenario
## Altars, tutor, bench and Gun Wash as a player sees them: tools/run.sh --dev --scenario=stations_look --map=resort [--items=altar_a,tutor] [--dist=1.5,6] [--look=dark] [--own] [--crowd] [--tag=x]
## --own = I know a school and a few steps and have points; --poor = no points. --crowd = zombies between and behind. Pictures .shots/stations_look/<item>_<dist><tag>.png

func options() -> Dictionary:
	return {"map": "resort", "seed": 5}

func run(_c: Ctx) -> void:
	dev("god")
	dev("freeze", {"on": true})
	if not Args.has("off"):
		dev("power")
	dev("points", {"n": 0 if Args.has("poor") else 60000})
	await wait(3.0)
	if Args.has("own"):
		var b: Dictionary = ctx.grid.items["altar_b"]
		await tp(b["pos"] + b["facing"] * 1.5)
		for i: int in [0, 0, 0, 1]:
			ctx.send({"t": "use", "id": "altar_b", "spot": i})
			await wait(0.35)
	for id: String in Args.text("items", "altar_a,altar_b,altar_c,altar_d,tutor,bench0,pap").split(","):
		var it: Dictionary = ctx.grid.items.get(id, {})
		if it.is_empty():
			continue
		var f: Vector3 = it["facing"]
		for d: String in Args.text("dist", "1.5,6").split(","):
			var at: Vector3 = it["pos"] + f * minf(float(d), ctx.grid.ray(it["pos"] + Vector3.UP * 1.6 + f * 0.7, f, 12.0) + 0.3)
			at += Vector3(f.z, 0, -f.x) * float(Args.text("side", "0"))
			at.y = ctx.grid.floor_at(it["pos"] + Vector3.UP * 0.5)
			if Args.has("crowd"):
				for i: int in 14:
					dev("spawn", {"ty": "walker", "pos": it["pos"] + f * (1.6 + (i % 4) * 0.9) + Vector3(f.z, 0, -f.x) * (-2.4 + 0.42 * i)})
			await tp(at)
			look_at(it["pos"] + Vector3.UP * 1.45)
			await wait(0.8)
			await shot("%s_%s%s" % [id, d, Args.text("tag")])
