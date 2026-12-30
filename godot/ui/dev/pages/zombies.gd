extends "res://ui/dev/dev_page.gd"
## Every zombie type with its health, damage and speed in a chosen round.

const Calc := preload("res://ui/dev/dev_calc.gd")
const Viewer := preload("res://ui/dev/dev_viewer.gd")

var round_: int = 10
var players: int = 1
var diff_id: String = "normal"

func title() -> String:
	return "Zombies"

func list_width() -> float:
	return 560.0

func columns() -> Array:
	var num: int = HORIZONTAL_ALIGNMENT_RIGHT
	return [{"key": "name", "title": "Name"}, {"key": "hp", "title": "hp", "width": 90, "align": num, "tip": "Health in this round"},
		{"key": "dmg", "title": "damage", "width": 66, "align": num, "tip": "Per swing, after cruelty"}, {"key": "speed", "title": "m/s", "width": 50, "align": num},
		{"key": "reach", "title": "reach", "width": 50, "align": num}, {"key": "rate", "title": "swing s", "width": 62, "align": num}]

func numbers(id: String) -> Dictionary:
	var r: Dictionary = Data.row("zombies", id)
	var diff: Difficulty = Difficulty.make(diff_id)
	return {"hp": roundf(Calc.zombie_hp(diff, id, round_, players)), "dmg": roundf(float(r.get("dmg", 0)) * diff.zombie_dmg(round_)),
		"speed": snappedf(float(r.get("speed", 0)) * diff.zombie_speed(round_, id), 0.01)}

func rows() -> Array:
	var out: Array = []
	for id: String in Data.t("zombies"):
		var r: Dictionary = Data.row("zombies", id)
		var cells: Dictionary = {"name": str(r.get("name", id)), "reach": float(r.get("reach", 0)), "rate": float(r.get("rate", 0))}
		cells.merge(numbers(id))
		out.append({"id": id, "cells": cells, "icon": UiIcon.tex(str(r.get("icon", "zombie_" + id)))})
	return out

func toolbar() -> Control:
	var presets: Array[Dictionary] = Difficulty.presets()
	return UiD.card(UiD.col([
		UiD.row([UiD.slider("round", 1, Difficulty.ROUNDS, 1, round_, func(v: float) -> void:
			round_ = int(v)
			win.rebuild.call_deferred(), 200.0, "", true),
			UiD.pick(presets.map(func(p: Dictionary) -> String: return p["id"]), presets.map(func(p: Dictionary) -> String: return p["name"]), diff_id, func(v: String) -> void:
				diff_id = v
				win.rebuild.call_deferred())], 14),
		UiD.slider("players", 1, 8, 1, players, func(v: float) -> void:
			players = int(v)
			win.rebuild.call_deferred(), 120.0, "Only bosses and the pinata scale their health with players", true)], 4))

static func model_path(id: String) -> String:
	var chars: Dictionary = Data.t("assets").get("chars", {})
	for key: String in ["zombie_" + id, id, id + "1"]: # the boss has one per stage
		if chars.has(key) and ResourceLoader.exists(str(chars[key])):
			return str(chars[key])
	for dir: String in ["res://assets/models/chars/zombie_%s.glb", "res://assets/models/chars/%s.glb"]:
		if ResourceLoader.exists(dir % id):
			return dir % id
	return ""

func detail(id: String) -> Control:
	var r: Dictionary = Data.row("zombies", id)
	if r.is_empty():
		return null
	var box: VBoxContainer = UiD.col([UiD.title(str(r.get("name", id)), id, str(r.get("icon", "zombie_" + id)))], 8)
	box.add_child(UiD.para(UiData.fill(r)))
	var path: String = model_path(id)
	if path != "":
		var bodies: Array = [Viewer.make((load(path) as PackedScene).instantiate(), Vector2(0, 260))]
		for people: String in ["town", "pier"]: # the same class on the two older maps
			var own: String = model_path(id + "_" + people)
			if own != "":
				bodies.append(Viewer.make((load(own) as PackedScene).instantiate(), Vector2(0, 260)))
		for v: Control in bodies:
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(UiD.row(bodies))
	else:
		box.add_child(UiD.note("No model yet (data/assets.json, chars)."))
	var n: Dictionary = numbers(id)
	box.add_child(UiD.label("Round %d, %d %s" % [round_, players, "player" if players == 1 else "players"], "Big"))
	box.add_child(UiD.kv([["health", Ui.num(int(n["hp"])), Glossary.tip("hp")], ["damage", n["dmg"], "hp a swing takes"], ["speed m/s", n["speed"], "Before the random +-%d%% of each zombie" % roundi((float(r.get("speed_max", 1.0)) - 1.0) * 100.0)]], 3))
	var diff: Difficulty = Difficulty.make(diff_id)
	var rows_: Array = []
	for rr: int in [1, 5, 10, 15, 20, 25, 30, 40]:
		rows_.append([str(rr), Ui.num(roundi(Calc.zombie_hp(diff, id, rr, players))), str(roundi(float(r.get("dmg", 0)) * diff.zombie_dmg(rr))), str(snappedf(float(r.get("speed", 0)) * diff.zombie_speed(rr, id), 0.01))])
	box.add_child(UiD.table(["round", "health", "damage", "m/s"], rows_))
	box.add_child(UiD.label("Table fields", "Big"))
	box.add_child(UiD.raw(r, ["name", "desc", "icon"]))
	if in_game() and id != "boss":
		box.add_child(UiD.row([UiD.button("Spawn 1", func() -> void: dev("spawn", {"n": 1, "ty": id})), UiD.button("Spawn 20", func() -> void: dev("spawn", {"n": 20, "ty": id}))]))
	return box
