extends Scenario
## Shoots every page of the dev panel over a running game, uses its cheats and checks they arrived.
## tools/run.sh --dev --scenario=dev_tour --port=8231 --res=1920x1080

const Host := preload("res://ui/dev/dev_host.gd")

var host: CanvasLayer

func options() -> Dictionary:
	return {"seed": 7}

func page(id: String) -> RefCounted:
	host.window.show_page(id)
	return host.window.page()

func look(id: String, shot_name: String = "", settle: float = 0.25) -> void:
	await wait(settle)
	await frames(2)
	await shot(shot_name if shot_name != "" else id)

func pick(id: String, item: String) -> void:
	page(id)
	host.window.select(item)

func run(_ctx: Ctx) -> void:
	host = Host.ensure(get_tree())
	await frames(3)
	check(host.ctx == ctx, "the panel knows the game")
	host.open()
	await frames(2)
	check(host.is_open and ctx.hud != null, "it opens over the game")

	# cheats first, so the live pages have something to show
	var cheats: RefCounted = page("cheats")
	cheats.send("give", {"w": "raygun", "tier": 4, "pap": true, "mods": []})
	cheats.send("perk", {"id": "jug"})
	cheats.send("learn", {"school": "fire"})
	cheats.send("glow", {"id": "heavy_handed"})
	cheats.send("story", {"n": 2})
	check(await until(func() -> bool: return int(ctx.G.get("quest", {}).get("step", 0)) == 2, 4.0), "quest step reaches the story module")
	cheats.send("points", {"n": 50000})
	cheats.send("god")
	cheats.send("round", {"n": 12})
	cheats.send("spawn", {"n": 14, "ty": "walker"})
	check(await until(func() -> bool: return ctx.zombies.size() >= 10, 8.0), "zombies spawned")
	cheats.send("freeze", {"on": true})
	await wait(0.6)
	check(ctx.me.get("perks", []).has("jug"), "perk arrived")
	check(ctx.me.get("weapons", []).any(func(w: Dictionary) -> bool: return w["id"] == "raygun" and w["pap"]), "weapon arrived")
	check(ctx.G.get("dev", {}).get("freeze", false), "AI frozen")
	await look("cheats")

	pick("weapons", "raygun")
	var weapons: RefCounted = host.window.page()
	weapons.packed = true
	weapons.tier = 4
	host.window.refresh_detail()
	await look("weapons", "", 0.6)
	var detail: ScrollContainer = host.window._detail
	detail.scroll_vertical = 700
	await look("weapons", "weapons_2")
	detail.scroll_vertical = 0

	for id: String in ["gear", "perks", "glowups", "magic", "ground", "mods", "zombies", "loot"]:
		page(id)
		await look(id, "", 0.5)

	page("maps")
	await look("maps", "", 0.6)
	var maps: RefCounted = host.window.page()
	var map: Dictionary = Data.map(maps.selected)
	var groups: Array = map.get("variants", [])
	if not groups.is_empty():
		maps.fixed[groups[0]["id"]] = groups[0]["options"][-1]["id"]
		host.window.refresh_detail()
	maps._validate(maps.selected, 12)
	check(await until(func() -> bool: return not maps.validating(), 60.0), "the validator finishes")
	await look("maps", "maps_variant", 0.5)
	maps.show_items = true
	host.window.refresh_detail()
	await frames(2)
	host.window._detail.scroll_vertical = 4000
	await look("maps", "maps_items")

	page("difficulty")
	await look("difficulty", "", 0.5)
	var difficulty: RefCounted = host.window.page()
	difficulty.curve = str(Difficulty.NAMES[0])
	host.window.rebuild()
	await look("difficulty", "difficulty_curve", 0.5)

	page("inspect")
	var inspect: RefCounted = host.window.page()
	var id: int = ctx.zombies.keys()[0]
	inspect.inspect("zombie", id)
	check(await until(func() -> bool: return not inspect.copy.is_empty(), 4.0), "a zombie can be inspected")
	await look("inspect")
	inspect.view = "effects"
	host.window.rebuild()
	await look("inspect", "inspect_effects")
	inspect.view = "messages"
	host.window.rebuild()
	await look("inspect", "inspect_messages", 1.5)

	page("sounds")
	var sounds: RefCounted = host.window.page()
	await look("sounds")
	check(sounds.play(sounds.selected), "a sound plays")
	sounds.stop()
	pick("models", "chars:zombie_walker")
	await look("models", "", 0.8)
	page("text")
	await look("text")
	page("health")
	await look("health", "", 0.6)

	host.window._search.text = "fire"
	host.window._search.text_changed.emit("fire")
	await look("health", "search", 0.6)
	host.window.show_page("cheats")

	# the panel closes and hands the game back
	cheats.send("freeze", {"on": false})
	await wait(0.3)
	host.close()
	await wait(0.3)
	check(not host.is_open, "closed")
	await shot("closed")

	App.leave()
	await wait(1.0)
	await shot("menu_corner")
	host.open("weapons")
	await look("weapons", "menu_weapons", 0.8)
	host.open("cheats")
	await look("cheats", "menu_cheats")
	host.close()
