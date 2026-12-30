extends "res://ui/dev/dev_page.gd"
## Buttons for every dev command. They go to the sim as {t: "dev", cmd, ...}.

var weapon: String = "raygun"
var tier: int = 3
var packed: bool = false
var mods: Array[String] = []
var spell: String = "fireball"
var upgrade: String = ""
var glow: String = ""
var perk: String = "jug"
var zombie: String = "walker"
var count: int = 20
var jump: int = 10
var knob: String = "ramp"
var knob_value: float = 1.0
var knife: String = "karambit"
var group: String = ""
var drop: String = ""
var drink: String = "sea_legs"
var slow: float = 1.0
var god: bool = false
var frozen: bool = false
var last: String = ""

func title() -> String:
	return "Cheats"

## For the search field: every section, so "freeze" finds this page.
func rows() -> Array:
	var out: Array = []
	for s: Array in [["weapons", "Give weapon with tier and mods"], ["powers", "Give a spell, a glow-up or a perk"], ["zombies", "Spawn, kill all, freeze AI, boss stage"],
			["round", "Jump to round, quest step, offers, box result, the bar's drink, slot machine jackpot"], ["you", "God, points, free camera, slow motion"], ["world", "Power, doors, layout option, difficulty knob"]]:
		out.append({"id": s[0], "cells": {"name": s[1]}})
	return out

func detail(_id: String) -> Control:
	return UiD.para("Open the Cheats page to use it.")

func send(cmd: String, opts: Dictionary = {}) -> void:
	dev(cmd, opts)
	last = "sent: %s %s" % [cmd, "" if opts.is_empty() else str(opts).left(90)]
	win.rebuild.call_deferred()

func _ids(table: String, sorted: bool = false) -> Array:
	var out: Array = Data.t(table).keys().filter(func(k: String) -> bool: return Data.t(table)[k] is Dictionary)
	if sorted:
		out.sort()
	return out

func _pick(table: String, selected_: String, fn: Callable) -> OptionButton:
	var ids: Array = _ids(table)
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
		return UiD.col([UiD.label("Cheats need a running game.", "Heading", 24, Pal.PAPER), UiD.label("Start one (or join your own host), then open the panel with F2.", "OnNight")], 8)
	if not is_instance_valid(win):
		return null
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
	return UiD.col([UiD.label(last if last != "" else "The host's game takes these. Guests are refused unless the host runs with --dev.", "OnNight"), Ui.scroll(cols)], 6)

func _weapons() -> Control:
	var d: Dictionary = Guns.def(weapon)
	var native: int = Guns.native_tier(weapon)
	var chips: HFlowContainer = UiD.flow([], 6)
	for m: String in Data.t("mods"):
		if (Data.row("mods", m).get("kinds", []) as Array).has(str(d.get("kind", ""))):
			chips.add_child(UiD.toggle(str(Data.row("mods", m).get("name", m)), mods.has(m), func(on: bool) -> void:
				if on:
					mods.append(m)
				else:
					mods.erase(m), UiData.desc_of("mod", m)))
	var tiers: Array = range(native, E.TIERS.size())
	return _box_of("Weapon", [
		UiD.row([_pick("weapons", weapon, func(v: String) -> void:
			weapon = v
			win.rebuild.call_deferred()), UiD.toggle("packed", packed, func(v: bool) -> void: packed = v)]),
		UiD.choice(tiers, maxi(tier, native), func(v: int) -> void: tier = v, tiers.map(func(i: int) -> String: return E.TIERS[i])),
		chips,
		UiD.row([UiD.button("Give it", func() -> void: send("give", {"w": weapon, "tier": maxi(tier, native), "pap": packed, "mods": mods.duplicate()}))]),
		UiD.row([UiD.button("Offer it (full hands)", func() -> void: send("offer", {"w": weapon, "tier": maxi(tier, native)})),
			UiD.button("Next box result", func() -> void: send("box", {"w": weapon, "tier": maxi(tier, native)}), "The next mystery box roll you pay for shows this gun at this tier")]),
		UiD.row([UiD.label("held gun", "Note"), UiD.button("Tier up", func() -> void: send("tier", {"n": 1})), UiD.button("Random mod", func() -> void: send("mod")), UiD.button("+1 golden banana", func() -> void: send("banana")), UiD.button("Gun Wash", func() -> void: send("wash"))])])

func _powers() -> Control:
	var ups: Dictionary = Data.t("blip").get("tree", {})
	var up_ids: Array = ups.keys()
	if not up_ids.has(upgrade):
		upgrade = str(up_ids[0]) if not up_ids.is_empty() else ""
	if glow == "":
		glow = str(_ids("glowups")[0])
	return _box_of("Spells, glow-ups, perks", [
		UiD.row([UiD.pick(AbilityRules.all_spells(true), AbilityRules.all_spells(true).map(func(id: String) -> String: return UiData.name_of("spells", id) + (" (old)" if Data.row("spells", id).get("off", false) else "")), spell, func(v: String) -> void: spell = v),
			UiD.button("On key 1", func() -> void: send("spell", {"id": spell, "slot": 0})), UiD.button("On key 2", func() -> void: send("spell", {"id": spell, "slot": 1})), UiD.button("Ready again", func() -> void: send("rest"), "Full mana, no cooldowns")]),
		UiD.row([UiD.label("Toon Trouble next", "Note")] + ["anvil", "mallet", "fizzle"].map(func(what: String) -> Control: return UiD.button(what, func() -> void: send("spell", {"luck": what})))),
		UiD.row([UiD.label("Blip", "Note"), UiD.pick(up_ids, up_ids.map(func(u: String) -> String: return str(ups[u].get("name", u))), upgrade, func(v: String) -> void: upgrade = v),
			UiD.button("Learn upgrade", func() -> void: send("learn", {"school": "blip", "up": upgrade}))]),
		UiD.row([_pick("glowups", glow, func(v: String) -> void: glow = v), UiD.button("Give glow-up", func() -> void: send("glow", {"id": glow}))]),
		UiD.row([_pick("perks", perk, func(v: String) -> void: perk = v), UiD.button("Give perk", func() -> void: send("perk", {"id": perk})), UiD.button("All perks", func() -> void: send("perk"))]),
		UiD.row([UiD.label("glow-up offer", "Note")] + ["mild", "spicy", "unhinged"].map(func(r: String) -> Control: return UiD.button(r, func() -> void:
			send("glow", {"rarity": r})
			win.host.close.call_deferred()))),
		UiD.row([UiD.button("Forget glow-ups, perks and spells", func() -> void: send("forget"))])])

func _zombies() -> Control:
	return _box_of("Zombies", [
		UiD.row([_pick("zombies", zombie, func(v: String) -> void: zombie = v), UiD.slider("n", 1, 150, 1, count, func(v: float) -> void: count = int(v), 130.0)]),
		UiD.row([UiD.button("Spawn", func() -> void: send("spawn", {"n": count, "ty": zombie})), UiD.button("Kill all", func() -> void: send("killall")),
			UiD.button("Dummy", func() -> void: send("dummy")), UiD.button("Pinata", func() -> void: send("llama"))]),
		UiD.toggle("freeze the AI (nobody moves or bites)", frozen, func(v: bool) -> void:
			frozen = v
			send("freeze", {"on": v})),
		UiD.label("Boss", "Note"),
		UiD.row([["start", 5], ["stage 1", 50], ["stage 2", 51], ["stage 3", 52]].map(func(b: Array) -> Control: return UiD.button(b[0], func() -> void: send("story", {"n": b[1]})))),
		UiD.row([["break hearts", 53], ["armour break", 54], ["kill boss", 6]].map(func(b: Array) -> Control: return UiD.button(b[0], func() -> void: send("story", {"n": b[1]})))),
		UiD.row([UiD.label("attack", "Note")] + ["wave", "sweep", "charge"].map(func(a: String) -> Control: return UiD.button(a, func() -> void: send("bossmove", {"w": a}))))])

func _rounds() -> Control:
	var powerups: Array = _ids("powerups")
	if drop == "":
		drop = str(powerups[0])
	return _box_of("Round, quest, drops", [
		UiD.row([UiD.slider("round", 1, 100, 1, jump, func(v: float) -> void: jump = int(v), 170.0), UiD.button("Jump", func() -> void: send("round", {"n": jump}))]),
		UiD.row([UiD.label("quest step", "Note")] + [1, 2, 3, 4].map(func(n: int) -> Control: return UiD.button(str(n), func() -> void: send("story", {"n": n})))),
		UiD.row([UiD.button("Finish my glow-up quests", func() -> void: send("glow_quest"))]),
		UiD.row([_pick("powerups", drop, func(v: String) -> void: drop = v), UiD.button("Drop", func() -> void: send("drop", {"kind": drop}))]),
		UiD.row([_pick("drinks", drink, func(v: String) -> void: drink = v), UiD.button("Put it on the bar", func() -> void: send("drink", {"id": drink})), UiD.button("Next drink", func() -> void: send("drink"))]),
		UiD.row([UiD.button("Next pull is a jackpot", func() -> void: send("jackpot"), "The next pull of any slot machine wins, and none is out of order any more")]),
		UiD.row([UiD.button(Data.text("toys.gary_test"), func() -> void: send("card", {"l": ["monitor", "bunny", "gary"], "fresh": true})), UiD.button("Gum", func() -> void: send("gum", {"n": 1})), UiD.button("Add a bot", func() -> void: send("bot", {"n": 1}))])])

func _you() -> Control:
	var overlay: CanvasLayer = perf_overlay()
	return _box_of("You and time", [
		UiD.row([UiD.button("+50,000 points", func() -> void: send("points", {"n": 50000})), UiD.button("Kill me not (god)" if not god else "god is ON", func() -> void:
			god = not god
			send("god"))]),
		UiD.toggle("free camera (close with F2, fly with WASD, space, C)", win.host.free_cam, func(v: bool) -> void:
			win.host.set_free_cam(v)
			if v:
				win.host.close.call_deferred()),
		UiD.label("Slow motion (sim and this screen)", "Note"),
		UiD.choice([1.0, 0.5, 0.25, 0.1], slow, func(v: float) -> void:
			slow = v
			Engine.time_scale = v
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
	var kids: Array = [UiD.row([UiD.button("Power on", func() -> void: send("power")), UiD.button("Open all doors", func() -> void: send("doors")),
		UiD.button("Knife", func() -> void: send("knife", {"w": knife})), _pick("knives", knife, func(v: String) -> void: knife = v)])]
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
