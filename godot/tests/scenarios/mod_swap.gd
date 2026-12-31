extends "res://tests/scenario.gd"
## A full gun at Paul's bench: the prompt in a round, then the page. Which mod goes is the player's choice.

func run(c: Ctx) -> void:
	await wait(1.0)
	for cmd: String in ["god", "doors", "power", "killall"]:
		dev(cmd)
	dev("calm", {"on": true})
	dev("points", {"n": 20000})
	var mods: Array = Data.t("mods").keys().filter(func(id: String) -> bool: return not id.begins_with("_"))
	dev("give", {"w": "m60", "tier": 3, "mods": mods.slice(0, 3)})
	await wait(1.0)
	print("gun ", c.me["weapons"][c.me["cur"]])
	var spot: Dictionary = {}
	for it: Dictionary in c.grid.items.values():
		if it.get("kind") == "bench":
			spot = it
			break
	var face: Vector3 = spot["facing"]
	await tp(spot["pos"] + face * 1.7)
	await wait(3.0)
	var at: Vector3 = Spots.places(spot, 4)[3]
	look_at(Vector3(at.x, 1.35, at.z))
	await wait(1.6) # the banner of the power goes, and a key counts only after a look
	check((c.interact.target.get("prompt", {}) as Dictionary).has("mods"), "a mod to swap under the crosshair")
	await shot("swap_prompt")
	var before: Array = (c.me["weapons"][c.me["cur"]]["mods"] as Array).duplicate()
	var want: String = c.interact.target["offer"]["id"]
	await press("cast", 0.1)
	await wait(0.8)
	var after: Array = c.me["weapons"][c.me["cur"]]["mods"]
	print(before, " -> ", after)
	check(after == [before[0], want, before[2]] or (after.has(want) and not after.has(before[1])), "E swaps the second one")
	await shot("swap_after")
	hold("interact", true)
	await wait(1.4)
	hold("interact", false)
	await wait(0.6)
	await shot("swap_page")
	var page := c.hud.shop.page as BenchPage
	check(page != null and not page.table.is_empty(), "the page shows mods for a full gun too")
	await press("card1")
	await wait(0.6)
	print(after, " -> ", c.me["weapons"][c.me["cur"]]["mods"])
	await shot("swap_page_after")
