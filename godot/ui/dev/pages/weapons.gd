extends "res://ui/dev/dev_page.gd"

const Calc := preload("res://ui/dev/dev_calc.gd")
const Viewer := preload("res://ui/dev/dev_viewer.gd")

var tier: int = -1
var packed: bool = false
var mods: Array[String] = []
var perks: Array[String] = []
var glows: Array[String] = []
var round_: int = 10
var players: int = 1
var diff_id: String = "normal"
var show_glows: bool = false

var _out: VBoxContainer
var _for: String = ""

func title() -> String:
	return "Weapons"

func list_width() -> float:
	return 820.0

func columns() -> Array:
	var num: int = HORIZONTAL_ALIGNMENT_RIGHT
	var out: Array = [{"key": "name", "title": "Name", "width": 0}, {"key": "class", "title": "class", "width": 70}, {"key": "tier", "title": "native", "width": 76, "tip": Glossary.tip("native")}]
	for c: Array in [["dmg", "dmg", 62], ["head", "head", 42], ["rpm", "rpm", 44], ["burst_dps", "burst", 64], ["sustained_dps", "sust.", 60], ["mag", "mag", 38], ["reload", "reload", 50], ["range", "range", 46], ["pierce", "prc", 34]]:
		out.append({"key": c[0], "title": c[1], "width": c[2], "align": num})
	return out

func rows() -> Array:
	var out: Array = []
	for id: String in Data.t("weapons"):
		var d: Dictionary = Guns.def(id)
		var c: Dictionary = Calc.weapon(Guns.fresh(id))
		var tier_id: String = str(d.get("native", "common"))
		out.append({"id": id, "icon": UiIcon.tex(UiIcon.GUNS.get(id, "gun_rifle")), "color": Pal.tier(tier_id), "color_column": 2, "cells": {
			"name": str(d.get("name", id)), "class": str(d.get("class", "?")), "tier": tier_id, "dmg": float(d.get("dmg", 0)), "head": float(d.get("head", 1)),
			"rpm": float(d.get("rpm", 0)), "burst_dps": roundf(c["burst_dps"]), "sustained_dps": roundf(c["sustained_dps"]), "mag": float(d.get("mag", 0)),
			"reload": float(d.get("reload", 0)), "range": float(d.get("range", 0)), "pierce": float(d.get("pierce", 1)), "pack": str(d.get("pap_name", ""))}})
	return out

func instance(id: String) -> Dictionary:
	var w: Dictionary = Guns.fresh(id, tier)
	w["pap"] = packed
	var kind: String = str(Guns.def(id).get("kind", ""))
	w["mods"] = mods.filter(func(m: String) -> bool: return (Data.row("mods", m).get("kinds", []) as Array).has(kind))
	w["sig"] = packed and Guns.tier_of(w) >= E.TIERS.find("epic")
	return w

## A bound glow-up sticks to the class of the gun it was taken with, so here it sticks to the gun on show.
func _sources(id: String) -> Array[String]:
	var out: Array[String] = []
	for p: String in perks:
		out.append("perk:" + p)
	for g: String in glows:
		var bound: bool = Data.row("glowups", g).get("bind", "") == "held_class"
		out.append("glow:" + g + ("@" + str(Guns.def(id).get("class", "handgun")) if bound else ""))
	return out

func detail(id: String) -> Control:
	var d: Dictionary = Guns.def(id)
	if d.is_empty():
		return null
	if _for != id:
		_for = id
		tier = Guns.native_tier(id)
		packed = false
		mods.clear()
	var box: VBoxContainer = UiD.col([], 7)
	box.add_child(UiD.title(str(d.get("name", id)), id, UiIcon.GUNS.get(id, "gun_rifle"), [UiD.chip("native " + str(d.get("native", "?")), Pal.tier(str(d.get("native", "common")))), UiD.chip(str(d.get("kind", "?")), Pal.PAPER_DARK)]))
	box.add_child(UiD.note(UiData.fill(d)))
	box.add_child(Viewer.gun(id, instance(id), Vector2(0, 170)))
	var native: int = Guns.native_tier(id)
	var tier_label: Label = UiD.label(E.TIERS[maxi(tier, native)], "Strong")
	var controls: HFlowContainer = UiD.flow([
		win.action_button("Get", func() -> void:
			var w := instance(id)
			dev("give", {"w": id, "tier": w.tier, "pap": w.pap, "mods": w.mods}), "Get this tier, wash and mods"),
		UiD.slider("tier", native, E.TIERS.size() - 1, 1, maxi(tier, native), func(v: float) -> void:
			tier = int(v)
			tier_label.text = E.TIERS[tier]
			_numbers(id), 130.0, "Damage is relative to the native tier: data/tiers.json"),
		tier_label,
		UiD.toggle("Washed", packed, func(on: bool) -> void:
			packed = on
			win.refresh_detail(), "Through the Gun Wash")], 10)
	box.add_child(controls)
	var fits: HFlowContainer = UiD.flow([], 8)
	var kind: String = str(d.get("kind", ""))
	for m: String in Data.t("mods"):
		var row: Dictionary = Data.row("mods", m)
		if (row.get("kinds", []) as Array).has(kind):
			fits.add_child(UiD.toggle(str(row.get("name", m)), mods.has(m), _flip.bind(mods, m), UiData.fill(row)))
	box.add_child(UiD.label("Mod slots: %d" % int(Guns.tier_row(maxi(tier, native)).get("mod_slots", d.get("mods", 1))), "Big"))
	box.add_child(fits)
	var pf: HFlowContainer = UiD.flow([], 8)
	for p: String in Data.t("perks"):
		pf.add_child(UiD.toggle(str(Data.row("perks", p).get("name", p)), perks.has(p), _flip.bind(perks, p), UiData.desc_of("perk", p)))
	box.add_child(UiD.label("Perks", "Big"))
	box.add_child(pf)
	box.add_child(UiD.row([UiD.label("Glow-ups", "Big"), UiD.button("hide" if show_glows else "choose (%d on)" % glows.size(), func() -> void:
		show_glows = not show_glows
		win.refresh_detail())]))
	if show_glows:
		var gf: HFlowContainer = UiD.flow([], 8)
		for g: String in Data.t("glowups"):
			var row: Dictionary = Data.row("glowups", g)
			if not (row.get("effects", []) as Array).is_empty():
				gf.add_child(UiD.toggle(str(row.get("name", g)), glows.has(g), _flip.bind(glows, g), UiData.fill(row)))
		box.add_child(gf)
	_out = UiD.col([], 7)
	box.add_child(_out)
	_numbers(id)
	return box

func _flip(on: bool, list: Array, id: String) -> void:
	if on and not list.has(id):
		list.append(id)
	elif not on:
		list.erase(id)
	_numbers(_for)

## The live part: redrawn on every toggle and slider without rebuilding the controls.
func _numbers(id: String) -> void:
	if _out == null:
		return
	Ui.clear(_out)
	var w: Dictionary = instance(id)
	var c: Dictionary = Calc.weapon(w, _sources(id))
	var d: Dictionary = Guns.def(id)
	var base: Dictionary = Calc.weapon(Guns.fresh(id))
	_out.add_child(UiD.label("Live numbers: " + Guns.display_name(w), "Big"))
	var kv: Array = []
	for k: Array in [["dmg per bullet", "body", "damage"], ["dmg headshot", "head", "head_mult"], ["rpm", "rpm", "fire_rate"], ["burst dps", "burst_dps", "burst_dps"],
			["sustained dps", "sustained_dps", "sustained_dps"], ["magazine", "mag", "mag_size"], ["reserve", "reserve", "reserve"], ["reload s", "reload", "reload_time"],
			["pellets", "pellets", "pellets"], ["pierce", "pierce", "pierce"], ["spread rad", "spread", "spread"], ["range m", "range", "range"]]:
		var now: float = c[k[1]]
		var was: float = base[k[1]]
		var text: String = Glossary.num(now)
		if not is_equal_approx(now, was) and was != 0.0:
			text += "  (%s%d%%)" % ["+" if now > was else "", roundi((now / was - 1.0) * 100.0)]
		kv.append([k[0], text, Glossary.tip(k[2]) + "\nPercent is against the plain gun."])
	_out.add_child(UiD.kv(kv, 2))
	var kind: String = str(d.get("kind", ""))
	if kind != "hitscan":
		_out.add_child(UiD.note("Kind '%s': these numbers are one direct hit per trigger pull. Blasts, burns and special rules (%s) are not added." % [kind, _special(d)]))
	if d.get("instakill", false):
		_out.add_child(UiD.note("Kills what it hits (instakill)."))
	if w["pap"] and d.has("pap_name"):
		var sig: Dictionary = Data.row("signatures", id)
		var on: bool = w["sig"]
		_out.add_child(UiD.label("Signature: %s %s" % [sig.get("name", "none"), "(awake)" if on else "(sleeps until the gun is epic)"], "Big"))
		_out.add_child(UiD.note(UiData.fill(sig)))
	elif not Data.row("signatures", id).is_empty():
		var sig: Dictionary = Data.row("signatures", id)
		_out.add_child(UiD.note("Signature when packed: %s. %s" % [sig.get("name", ""), UiData.fill(sig)]))
	if not (c["hooks"] as Array).is_empty():
		_out.add_child(UiD.label("Hooks in play (not counted in dps)", "Big"))
		for h: Array in c["hooks"]:
			_out.add_child(UiD.note("%s: %s" % [h[0], Glossary.effect_text(h[1])], 0.0, Glossary.effect_tip(h[1])))
	_ttk(c)
	_out.add_child(UiD.label("Table fields", "Big"))
	_out.add_child(UiD.raw(d, ["name", "desc", "icon", "pap_name"]))

func _special(d: Dictionary) -> String:
	var out: PackedStringArray = []
	for k: String in ["radius", "chain", "burn", "charge", "toss", "wear", "fx", "seek", "lunge", "bossDmg", "cone"]:
		if d.has(k):
			out.append("%s %s" % [k, d[k]])
	return ", ".join(out) if not out.is_empty() else "see data/weapons.json"

func _ttk(c: Dictionary) -> void:
	_out.add_child(UiD.label("Time to kill", "Big"))
	var diff: Difficulty = Difficulty.make(diff_id)
	var names: Array = Difficulty.presets().map(func(p: Dictionary) -> String: return p["name"])
	var ids: Array = Difficulty.presets().map(func(p: Dictionary) -> String: return p["id"])
	_out.add_child(UiD.flow([
		UiD.slider("round", 1, Difficulty.ROUNDS, 1, round_, func(v: float) -> void:
			round_ = int(v)
			_numbers.call_deferred(_for), 160.0, "", true),
		UiD.slider("players", 1, 8, 1, players, func(v: float) -> void:
			players = int(v)
			_numbers.call_deferred(_for), 80.0, "", true),
		UiD.pick(ids, names, diff_id, func(v: String) -> void:
			diff_id = v
			_numbers.call_deferred(_for))], 14))
	var rows_: Array = []
	for ty: String in Data.t("zombies"):
		var hp: float = Calc.zombie_hp(diff, ty, round_, players)
		var body: Array = Calc.kill_time(hp, c["shot"], c["gap"], c["mag"], c["reload"])
		var head: Array = Calc.kill_time(hp, c["head"] * c["pellets"], c["gap"], c["mag"], c["reload"])
		rows_.append([str(Data.row("zombies", ty).get("name", ty)), Ui.num(roundi(hp)), str(body[0]), _secs(body[1]), str(head[0]), _secs(head[1])])
	_out.add_child(UiD.table(["zombie", "hp", "body shots", "time", "head shots", "time"], rows_, ["", "Health in this round (core/difficulty.gd x type)", "Trigger pulls, all pellets on the body", "Fire and reload time, first shot free", "All pellets on the head", ""]))

static func _secs(s: float) -> String:
	if not is_finite(s):
		return "never"
	return "%.2f s" % s if s < 100.0 else Ui.mmss(s)
