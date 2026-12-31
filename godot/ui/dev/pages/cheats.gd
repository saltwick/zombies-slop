extends "res://ui/dev/dev_page.gd"
## Less common tests. Everyday controls are in the bar and beside each item.

var weapon: String = "raygun"
var tier: int = 3
var zombie: String = "walker"
var count: int = 20
var knob: String = "ramp"
var knob_value: float = 1.0
var group: String = ""
var drink: String = "sea_legs"

func title() -> String:
	return "Cheats"

func rows() -> Array:
	var out: Array = []
	for s: Array in [["weapons", "Offer and next box result"], ["powers", "Glow-up offer and all perks"], ["zombies", "Spawn a group and boss stages"],
			["round", "Quest steps, bar and jackpot"], ["you", "Free camera and slow motion"], ["world", "Layout and difficulty knob"]]:
		out.append({"id": s[0], "cells": {"name": s[1]}})
	return out

func detail(_id: String) -> Control:
	return UiD.para("Open the Cheats page to use it.")

func send(cmd: String, opts: Dictionary = {}) -> void:
	dev(cmd, opts)

func _pick(table: String, selected_: String, fn: Callable) -> OptionButton:
	var ids: Array = Data.t(table).keys()
	return UiD.pick(ids, ids.map(func(k: String) -> String: return str(Data.row(table, k).get("name", k))), selected_, fn)

func _box_of(name: String, kids: Array) -> Control:
	var box: VBoxContainer = UiD.col([UiD.label(name, "Big")], 6)
	for k: Control in kids:
		box.add_child(k)
	var c: PanelContainer = UiD.card(box, "")
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

func full() -> Control:
	if not in_game():
		return UiD.col([UiD.label("Start a test game above to use these controls.", "OnNight")])
	var left: VBoxContainer = UiD.col([], 8)
	var middle: VBoxContainer = UiD.col([], 8)
	var right: VBoxContainer = UiD.col([], 8)
	for c: VBoxContainer in [left, middle, right]:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_weapons())
	left.add_child(_powers())
	middle.add_child(_zombies())
	middle.add_child(_rounds())
	right.add_child(_you())
	right.add_child(_world())
	var cols: HBoxContainer = UiD.row([left, middle, right], 10)
	return Ui.scroll(cols)

func _weapons() -> Control:
	var native: int = Guns.native_tier(weapon)
	var tiers: Array = range(native, E.TIERS.size())
	return _box_of("Weapon", [
		UiD.row([_pick("weapons", weapon, func(v: String) -> void:
			weapon = v
			win.rebuild.call_deferred())]),
		UiD.choice(tiers, maxi(tier, native), func(v: int) -> void: tier = v, tiers.map(func(i: int) -> String: return E.TIERS[i])),
		UiD.row([UiD.button("Offer it (full hands)", func() -> void: send("offer", {"w": weapon, "tier": maxi(tier, native)})),
			UiD.button("Next box result", func() -> void: send("box", {"w": weapon, "tier": maxi(tier, native)}), "The next Claw Machine roll you pay for shows this gun at this tier")]),
		UiD.row([UiD.label("held gun", "Note"), UiD.button("Tier up", func() -> void: send("tier", {"n": 1})), UiD.button("Random mod", func() -> void: send("mod")), UiD.button("+1 banana", func() -> void: send("banana")), UiD.button("Gun Wash", func() -> void: send("wash"))])])

func _powers() -> Control:
	return _box_of("Powers", [
		UiD.row([UiD.button("Ready again", func() -> void: send("rest"), "Full mana and no cooldowns, including Blip"),
			UiD.button("All perks", func() -> void: send("perk"))]),
		UiD.row([UiD.label("Toon Trouble next", "Note")] + ["anvil", "mallet", "fizzle"].map(func(what: String) -> Control: return UiD.button(what, func() -> void: send("spell", {"luck": what})))),
		UiD.row([UiD.label("glow-up offer", "Note")] + ["mild", "spicy", "unhinged"].map(func(r: String) -> Control: return UiD.button(r, func() -> void:
			send("glow", {"rarity": r})
			win.host.close.call_deferred()))),
		UiD.row([UiD.button("Forget glow-ups, perks and spells", func() -> void: send("forget"))])])

func _zombies() -> Control:
	return _box_of("Zombies", [
		UiD.row([_pick("zombies", zombie, func(v: String) -> void: zombie = v), UiD.slider("n", 1, 150, 1, count, func(v: float) -> void: count = int(v), 130.0)]),
		UiD.row([UiD.button("Spawn", func() -> void: send("spawn", {"n": count, "ty": zombie})),
			UiD.button("Dummy", func() -> void: send("dummy")), UiD.button("Pinata", func() -> void: send("llama"))]),
		UiD.label("Boss", "Note"),
		UiD.row([["start", 5], ["stage 1", 50], ["stage 2", 51], ["stage 3", 52]].map(func(b: Array) -> Control: return UiD.button(b[0], func() -> void: send("story", {"n": b[1]})))),
		UiD.row([["break hearts", 53], ["armour break", 54], ["kill boss", 6]].map(func(b: Array) -> Control: return UiD.button(b[0], func() -> void: send("story", {"n": b[1]})))),
		UiD.row([UiD.label("attack", "Note")] + ["wave", "sweep", "charge"].map(func(a: String) -> Control: return UiD.button(a, func() -> void: send("bossmove", {"w": a}))))])

func _rounds() -> Control:
	return _box_of("Quest and rewards", [
		UiD.row([UiD.label("quest step", "Note")] + [1, 2, 3, 4].map(func(n: int) -> Control: return UiD.button(str(n), func() -> void: send("story", {"n": n})))),
		UiD.row([UiD.button("Finish my glow-up quests", func() -> void: send("glow_quest"))]),
		UiD.row([_pick("drinks", drink, func(v: String) -> void: drink = v), UiD.button("Put it on the bar", func() -> void: send("drink", {"id": drink})), UiD.button("Next drink", func() -> void: send("drink"))]),
		UiD.row([UiD.button("Next pull is a jackpot", func() -> void: send("jackpot"), "The next pull of any slot machine wins, and none is out of order any more")]),
		UiD.row([UiD.button(Data.text("toys.gary_test"), func() -> void: send("card", {"l": ["monitor", "bunny", "gary"], "fresh": true})), UiD.button("Add a bot", func() -> void: send("bot", {"n": 1}))])])

func _you() -> Control:
	var overlay: CanvasLayer = perf_overlay()
	return _box_of("You and time", [
		UiD.toggle("free camera (close with F2, fly with WASD, space, C)", win.host.free_cam, func(v: bool) -> void:
			win.host.set_free_cam(v)
			if v:
				win.host.close.call_deferred()),
		UiD.label("Slow motion (sim and this screen)", "Note"),
		UiD.choice([1.0, 0.5, 0.25, 0.1], float(ctx.G.get("dev", {}).get("slow", 1.0)), func(v: float) -> void:
			send("slow", {"v": v}), ["normal", "1/2", "1/4", "1/10"]),
		UiD.toggle("performance overlay (F3)", overlay != null and overlay.visible, func(v: bool) -> void:
			if overlay != null:
				overlay.call("_toggle", v), "client/crowd/perf_overlay.gd")])

func perf_overlay() -> CanvasLayer:
	if ctx == null or ctx.crowd == null:
		return null
	for c: Node in ctx.crowd.get_children():
		if c is CanvasLayer and c.has_method("_toggle"):
			return c
	return null

func _world() -> Control:
	var kids: Array = []
	var diff: Difficulty = Difficulty.make(str(ctx.G.get("difficulty", "normal")))
	var knobs: Array = diff.describe()
	var paths: Array = knobs.map(func(k: Dictionary) -> String: return k["path"])
	var at: int = maxi(0, paths.find(knob))
	kids.append(UiD.label("Difficulty knob (this game only)", "Note"))
	kids.append(UiD.pick(paths, knobs.map(func(k: Dictionary) -> String: return k["label"]), knob, func(v: String) -> void:
		knob = v
		knob_value = knobs[paths.find(v)]["value"]
		win.rebuild.call_deferred()))
	kids.append(UiD.row([UiD.slider("value", knobs[at]["min"], knobs[at]["max"], knobs[at]["step"], knob_value, func(v: float) -> void: knob_value = v, 150.0, knobs[at]["desc"]),
		UiD.button("Set", func() -> void: send("diff", {"set": {knob: knob_value}}))]))
	var map: Dictionary = Data.map(str(ctx.G.get("map", "")))
	var groups: Array = map.get("variants", [])
	if not groups.is_empty() and ctx.layout != null:
		var ids: Array = groups.map(func(g: Dictionary) -> String: return g["id"])
		if not ids.has(group):
			group = str(ids[0])
		var g: Dictionary = groups[ids.find(group)]
		kids.append(UiD.label("Layout (the run restarts)", "Note"))
		kids.append(UiD.pick(ids, groups.map(func(x: Dictionary) -> String: return str(x.get("name", x["id"]))), group, func(v: String) -> void:
			group = v
			win.rebuild.call_deferred()))
		kids.append(UiD.choice(g["options"].map(func(o: Dictionary) -> String: return o["id"]), ctx.layout.picks.get(group, ""), func(v: String) -> void: send("layout", {"group": group, "option": v}),
			g["options"].map(func(o: Dictionary) -> String: return str(o.get("name", o["id"])))))
	return _box_of("World", kids)
