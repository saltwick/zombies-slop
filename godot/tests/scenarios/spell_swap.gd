extends Scenario
## The Esc menu alone: a click swaps the keys of two spells while the time stands still, a third place asks for two clicks. Then the swapped key casts.

func options() -> Dictionary:
	return {"map": "classic", "seed": 5, "round": 3}

func run(c: Ctx) -> void:
	dev("god")
	dev("calm", {"on": true})
	await wait(1.0)
	dev("spell", {"id": "fireball", "slot": 0})
	dev("spell", {"id": "thunder", "slot": 1})
	await until(func() -> bool: return c.abilities.carries("fireball") and c.abilities.carries("thunder"), 3.0)
	await wait(0.6)
	var ui: Node = App.ui
	ui.push("pause")
	await wait(0.6)
	check(App.paused, "the time stands still")
	await shot("before")
	var swap: SpellSwap = ui.find_children("*", "SpellSwap", true, false)[0]
	swap.first.pressed.emit()
	check(await until(func() -> bool: return c.me["spells"].slice(0, 2) == ["thunder", "fireball"], 2.0), "swapped: %s" % [c.me["spells"]])
	await wait(0.3)
	await shot("after")
	ui.call("pop")
	await wait(0.6)
	var heard: Array = []
	c.on("cast", func(e: Dictionary) -> void: heard.append(e.get("spell")))
	await press("cast", 0.08)
	await wait(0.6)
	check(heard == ["thunder"], "the first key casts the other one: %s" % [heard])
	await shot("hud")
	dev("glow", {"id": "triple_major"})
	await until(func() -> bool: return (c.me["spells"] as Array).size() == 3, 3.0)
	await wait(0.5)
	ui.push("pause")
	await wait(0.5)
	swap = ui.find_children("*", "SpellSwap", true, false)[-1]
	swap.find_child("slot0", true, false).pressed.emit()
	await wait(0.2)
	await shot("three")
	swap.find_child("slot2", true, false).pressed.emit()
	check(await until(func() -> bool: return c.me["spells"] == ["", "fireball", "thunder"], 2.0), "to the empty place: %s" % [c.me["spells"]])
	ui.call("pop")
	await wait(0.3)
	hold("score", true)
	await wait(0.6)
	await shot("tab")
	hold("score", false)
