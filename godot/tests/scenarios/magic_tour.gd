extends Scenario
## Two spells, six altars, one wheel, with real keys: buy at an altar while running past, fill both slots, swap with E and Z, come back for nothing,
## cast from the wheel, and look at every altar of the map.
##   tools/run.sh --dev --scenario=magic_tour --map=resort [--only=shop,wheel,altars]
##   --only=load --bots=3 --uncapped: four casters in a crowd of 150, what a frame and a tick cost with and without the magic
## As a guest of somebody else's game: --scenario=magic_tour --to=localhost:8321

var keys := PlayKeys.new()
var tag: String = ""

func needs_game() -> bool:
	return not Args.has("to")

func options() -> Dictionary:
	return {"seed": 5}

func run(_c: Ctx) -> void:
	if Args.has("to"):
		App.join(Args.text("to"), {"name": "Guest", "color": 2})
		check(await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 60.0), "in the running game")
		ctx = App.ctx
		tag = "guest_"
	tag += str(ctx.G.get("map", Args.text("map", "classic"))) + "_"
	add_child(keys)
	ctx.player.auto = true
	dev("god")
	dev("power")
	dev("doors")
	dev("points", {"n": 60000})
	dev("forget")
	await wait(1.5)
	for part: String in Args.text("only", "shop,wheel,altars").split(","):
		await call("_" + part)
	keys.let_go()

func spells() -> Array:
	return ctx.me.get("spells", [])

func points() -> int:
	return int(ctx.me["points"])

func place(it: Dictionary, n: int) -> Vector3:
	return Spots.places(it, 2)[n]

## Runs up to spell n of an altar with the crowd behind me, presses a key once and says what I carry after it.
func visit(it: Dictionary, n: int, key: String, pic: String = "") -> bool:
	var goal: Vector3 = place(it, n)
	var f: Vector3 = it["facing"]
	await tp(it["pos"] + f * 4.5)
	look_at(goal)
	await wait(0.25)
	keys.put("move_forward", true)
	keys.put("sprint", true)
	var near: bool = await until(func() -> bool:
		look_at(goal)
		return str((ctx.interact.target as Dictionary).get("id", "")).begins_with(str(it["id"])), 3.0)
	if pic != "":
		await shot(tag + pic)
	var was: Array = spells().duplicate()
	if key != "interact": # reading which key does what; before that the key casts (data/stations.json key_after)
		await wait(0.3)
	await keys.tap(key)
	var got: bool = await until(func() -> bool: return spells() != was, 2.0)
	var v: float = Vector2(ctx.player.mover.vel.x, ctx.player.mover.vel.z).length()
	keys.put("move_forward", false)
	keys.put("sprint", false)
	print("[magic] %s spell %d, key %s: %s -> %s, still running at %.1f m/s, menu %s" % [it["id"], n, key, was, spells(), v, ctx.menu_open()])
	return near and got and not ctx.menu_open()

func _shop() -> void:
	dev("round", {"n": 8})
	dev("spawn", {"ty": "walker", "n": 25})
	await wait(1.0)
	var list: Array = ctx.grid.items_of("altar")
	var a: Dictionary = list[0]
	var b: Dictionary = list[1]
	var had: int = points()
	check(await visit(a, 0, "interact", "buy_first"), "first spell with F while running, %d points" % (had - points()))
	check(await visit(b, 1, "interact"), "second spell with F: %s" % [spells()])
	var first: String = spells()[0]
	check(await visit(a, 1, "cast", "swap_prompt"), "E puts the third one into slot 1: %s" % [spells()])
	check(await visit(b, 0, "cast2"), "Z puts the fourth one into slot 2: %s" % [spells()])
	had = points()
	check(await visit(a, 0, "cast"), "the first one again")
	check(spells()[0] == first and points() >= had, "and it was free (%d points)" % (had - points()))
	await wait(0.6)
	await shot(tag + "two_spells")

func _wheel() -> void:
	dev("spell", {"id": "fireball", "slot": 0})
	dev("spell", {"id": "frost_shot", "slot": 1})
	dev("give", {"w": "ak"})
	await wait(0.6)
	var cast: Array[String] = []
	var ear := func(e: Dictionary) -> void:
		if int(e.get("pid", -1)) == ctx.my_id:
			cast.append(str(e.get("spell")))
	ctx.on("cast", ear)
	var items: Array[Dictionary] = (ctx.spell_keys as SpellKeys).items()
	for want: String in ["fireball", "frost_shot"]:
		var at: int = -1
		for i: int in items.size():
			if items[i].values().has(want):
				at = i
		dev("rest")
		keys.put("wheel", true)
		await wait(0.3)
		keys.look(Vector2.from_angle(TAU * at / items.size() - PI / 2.0) * 90.0)
		await wait(0.2)
		await shot(tag + "wheel_" + want)
		keys.put("wheel", false)
		await wait(0.3)
		keys.put("fire", true)
		await wait(0.12)
		keys.put("fire", false)
		check(await until(func() -> bool: return cast.has(want), 2.0), "%s taken from place %d of %d of the wheel and cast with the left mouse" % [want, at, items.size()])
		await wait(0.8)

func _altars() -> void:
	dev("clear")
	dev("freeze", {"on": true})
	for it: Dictionary in ctx.grid.items_of("altar"):
		var far: float = 2.3 if absf(ctx.grid.ground_at(it["pos"] + it["facing"] * 2.3, 0.35, 0.4) - (it["pos"] as Vector3).y) < 0.3 else 1.4 # the one on the roof has a hole in front of it
		await tp(it["pos"] + it["facing"] * far)
		look_at(place(it, 1))
		await wait(0.5)
		check(str((ctx.interact.target as Dictionary).get("id", "")).begins_with(str(it["id"])), "%s can be reached and aimed at" % it["id"])
		await shot("%s%s_%s" % [tag, it["id"], it.get("school", "")])
	var schools: Dictionary = {}
	for it: Dictionary in ctx.grid.items_of("altar"):
		schools[it.get("school", "")] = true
	check(schools.size() == 6, "six altars, six schools: %s" % [schools.keys()])

func _load() -> void:
	dev("god") # off, and on again for everybody
	dev("god", {"all": true})
	dev("round", {"n": 12})
	dev("spawn", {"ty": "walker", "n": 150})
	await until(func() -> bool: return ctx.zombies.size() >= 100, 10.0)
	await _frames("no magic")
	for pair: Array in [["fireball", "frost_shot"], ["ice_wall", "toon_trouble"], ["chain_lightning", "smite"], ["halo", "firewall"]]:
		for i: int in 2:
			dev("spell", {"id": pair[i], "slot": i, "all": true})
		dev("spawn", {"ty": "walker", "n": maxi(0, 150 - ctx.zombies.size())})
		await wait(0.4)
		await _frames("%s + %s" % pair, pair)
	await shot(tag + "load")

func _frames(what: String, pair: Array = []) -> void:
	var ms: Array[float] = []
	var t: float = 0.0
	var next: float = 0.0
	var n: int = 0
	while t < 6.0:
		var from: int = Time.get_ticks_usec()
		await get_tree().process_frame
		var d: float = (Time.get_ticks_usec() - from) / 1000.0
		ms.append(d)
		t += d / 1000.0
		if not pair.is_empty() and t > next:
			next += 0.8
			n += 1
			ctx.player.yaw += 0.7
			dev("rest")
			ctx.abilities.book.cds.clear()
			ctx.player.mana = ctx.player.max_mana
			press("cast" if n % 2 == 0 else "cast2", 0.15)
	ms.sort()
	print("[magic] %-32s %3d zombies: %.1f ms a frame in the middle, %.1f at 95%%, %.1f at 99%%" % [what, ctx.zombies.size(), ms[ms.size() / 2], ms[int(ms.size() * 0.95)], ms[int(ms.size() * 0.99)]])
