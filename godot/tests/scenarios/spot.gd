extends Scenario
## A picture from given places, to look at one thing in the real game: tools/run.sh --dev --scenario=spot --map=resort --at="41,1.65,54>41,2,38;30,1.6,20>30,1,10"
## --note=DIR stands where a feedback note (.feedback/...) was taken instead. --look=dark, --off (no power) as usual. Pictures: .shots/spot/<n><tag>.png

func options() -> Dictionary:
	return {"map": str(_note().get("map", Args.text("map", "resort"))), "seed": int(Args.text("seed", "5"))}

func _note() -> Dictionary:
	var path: String = Args.text("note").path_join("note.json")
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if Args.has("note") else null
	return d if d is Dictionary else {}

func run(_c: Ctx) -> void:
	dev("god")
	dev("freeze", {"on": true})
	var n: Dictionary = _note()
	if not Args.has("off") and bool(n.get("power", true)):
		dev("power")
	if Args.has("doors"): # all open
		dev("doors")
	await wait(2.4)
	ctx.hud.visible = false
	ctx.weapons.set_process(false)
	ctx.weapons.view.visible = false
	ctx.weapons.view.set_process(false)
	ctx.player.free_cam = true
	var spots: Array = []
	if n.has("eye"):
		spots.append([_v(n["eye"]), _v(n["eye"]) + _v(n["dir"])])
	for s: String in Args.text("at").split(";", false):
		var ends: PackedStringArray = s.split(">")
		spots.append([_v(ends[0].split(",")), _v(ends[1].split(","))])
	if Args.has("urns"): # each hidden urn from the freest side
		for q: Dictionary in ctx.grid.quest.get("ducks", []):
			var best := Vector3.ZERO
			var far: float = 0.0
			for k: int in 16:
				var way := Vector3(cos(k * TAU / 16.0), 0.35, sin(k * TAU / 16.0)).normalized()
				var free: float = minf(3.2, ctx.grid.ray(q["pos"] + Vector3(0, 0.15, 0), way, 4.0) - 0.3)
				if free > far:
					far = free
					best = q["pos"] + way * free
			spots.append([best, q["pos"]])
			print("[scenario] ", q["id"], " ", q["pos"], " floor ", ctx.grid.floor_at(q["pos"]))
	for id: String in Args.text("items").split(",", false): # --items=goose,power: from in front, at head height
		var it: Dictionary = ctx.grid.items[id]
		var side: Vector3 = (it["facing"] as Vector3).cross(Vector3.UP) * 0.8
		spots.append([it["pos"] + it["facing"] * 2.4 + side + Vector3.UP * 1.7, it["pos"] + Vector3.UP * 1.2])
	for i: int in spots.size():
		ctx.camera.look_at_from_position(spots[i][0], spots[i][1])
		await wait(0.6)
		await shot("%d%s" % [i, Args.text("tag")])
	check(shots == spots.size(), "%d pictures" % shots)

func _v(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))
