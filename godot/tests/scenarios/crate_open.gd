extends Scenario
## The luggage case in the real game: finds it, opens it three times (gun, knife, gloves), takes what is in it, then every knife in the hand: held, swung both ways, stabbed, inspected and drawn, each move stopped at its best moment.
## tools/run.sh --dev --scenario=crate_open --map=resort [--spot=laundry] [--only=where|open|knives] [--calm]   Pictures: .shots/crate_open/<map>_<spot>_*.png
## --spot picks one of the places in the map's `luggage` group, --calm turns interface motion off.

const OPENED := {"gun": ["case", "minigun", 3], "knife": ["knife", "falchion", 0], "gloves": ["gloves", "bloodhound", 0]}

var _tag: String = ""

func options() -> Dictionary:
	var map: String = Args.text("map", "resort")
	var seed_: int = 1
	var spot: String = Args.text("spot")
	while spot != "" and seed_ < 400 and Layout.roll(Data.map(map), seed_).picks.get("luggage") != spot:
		seed_ += 1
	return {"map": map, "seed": seed_}

func run(_c: Ctx) -> void:
	_tag = "%s_%s_" % [Args.text("map", "resort"), str(ctx.layout.picks.get("luggage", "?"))]
	dev("god")
	dev("freeze", {"on": true})
	dev("points", {"n": 30000})
	if Args.has("calm"):
		Settings.values["ui_motion"] = false # not put(): that would save it into the settings of whoever owns this machine
		_tag += "calm_"
	await wait(2.0)
	var it: Dictionary = {}
	for row: Dictionary in ctx.grid.items.values():
		if row["kind"] == "case":
			it = row
	check(not it.is_empty(), "one case on the map")
	var only: String = Args.text("only")
	if only in ["", "where"]:
		await _where(it)
	if only in ["", "open"]:
		for kind: String in OPENED:
			await _open(it, kind)
	if only in ["", "knives"]:
		await _knives()

func _state(it: Dictionary) -> String:
	return str(ctx.G["cases"][it["id"]]["s"])

func _where(it: Dictionary) -> void:
	ctx.hud.visible = false
	var f: Vector3 = it["facing"]
	var side := Vector3(f.z, 0, -f.x)
	var at: Vector3 = it["pos"] + Vector3.UP * 0.35
	var eye: Vector3 = it["pos"] + Vector3.UP * 1.6 + f * 0.3 # above the lid: the case blocks its own line of sight
	for v: Array in [["near", f * 1.7 + side * 0.8], ["far", f * 7.0 + side * 3.0], ["far2", f * 7.0 - side * 3.0]]:
		var way: Vector3 = v[1]
		var free: float = clampf(ctx.grid.ray(eye, way.normalized(), way.length() + 0.4) - 0.4, 0.3, way.length())
		await camera(eye + way.normalized() * free, at, 75.0)
		await wait(0.6)
		await shot(_tag + v[0])
	await camera(Vector3.INF)
	ctx.hud.visible = true

func _open(it: Dictionary, kind: String) -> void:
	var tag: String = _tag + kind + "_"
	var what: Array = OPENED[kind]
	dev(what[0], {"w": what[1], "tier": what[2], "next": true})
	await tp(it["stand"] + (it["facing"] as Vector3) * 0.7)
	look_at(it["pos"] + Vector3.UP * 0.6)
	await wait(0.5)
	check(ctx.interact.target.get("prompt", {}).get("key") == "prompt_case", "%s: the prompt offers to open it" % kind)
	if kind == "gun":
		await shot(tag + "0_prompt")
	await press("interact")
	check(await until(func() -> bool: return _state(it) == "spin", 1.0), "%s: opens" % kind)
	await wait(1.0)
	await shot(tag + "1_spin")
	var before: Vector3 = ctx.player.pos
	await press("move_right", 0.4)
	check(ctx.player.pos.distance_to(before) > 0.5, "%s: I can walk while it runs" % kind)
	await tp(it["stand"] + (it["facing"] as Vector3) * 0.7)
	await wait(2.4)
	await shot(tag + "2_slow")
	check(await until(func() -> bool: return _state(it) == "wait", 3.0), "%s: stops" % kind)
	await wait(0.7)
	await shot(tag + "3_reveal")
	await wait(1.0)
	await shot(tag + "4_take")
	if kind != "gun": # from across the room it carries its name
		await tp(it["stand"] + (it["facing"] as Vector3) * 3.6)
		look_at(it["pos"] + Vector3.UP * 0.9)
		await wait(0.4)
		await shot(tag + "4_far")
		await tp(it["stand"] + (it["facing"] as Vector3) * 0.7)
		look_at(it["pos"] + Vector3.UP * 0.6)
		await wait(0.4)
	if Args.has("no"):
		await press("cast2")
		check(await until(func() -> bool: return _state(it) == "idle", 1.0), "%s: turned down" % kind)
		await wait(0.6)
		await shot(tag + "5_no")
		return
	await press("interact")
	check(await until(func() -> bool: return _state(it) == "idle", 1.0), "%s: taken" % kind)
	var mine: bool = Rules.slot_of(ctx.me["weapons"], what[1]) >= 0 if kind == "gun" else ctx.me[what[0]] == what[1]
	check(mine, "%s: %s is mine" % [kind, what[1]])
	await wait(1.2)
	await shot(tag + "5_after")

const POSES := [["held", "idle", 0.0, 0], ["slash", "slash", 0.3, 0], ["back", "slash", 0.33, 1], ["stab", "stab", 0.33, 0], ["look1", "inspect", 0.0, 0], ["look2", "inspect", 0.0, 0], ["draw", "draw", 0.4, 0]]
const LOOKS := {"bowie": [0.42, 0.68], "falchion": [0.36, 0.8], "m9": [0.3, 0.86], "butterfly": [0.3, 0.55], "karambit": [0.45, 0.86]}

func _knives() -> void:
	await tp(ctx.grid.spawns["players"][0], 0.0)
	ctx.hud.visible = false
	var view: KnifeView = ctx.weapons.knife.view
	for id: String in LOOKS:
		dev("knife", {"w": id})
		await wait(0.3)
		if not ctx.weapons.knife_out:
			await press("slot4")
		await wait(1.0)
		for p: Array in POSES:
			var at: float = LOOKS[id][int(str(p[0]).right(1)) - 1] if p[1] == "inspect" else float(p[2])
			view.freeze(id, p[1], at, p[3])
			await shot("%s_knife_%s_%s" % [Args.text("map", "resort"), id, p[0]])
	ctx.hud.visible = true
