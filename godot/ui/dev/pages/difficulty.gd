extends "res://ui/dev/dev_page.gd"
## Every curve drawn, two presets against each other, explained in words, with a knob editor that redraws at once.

const Chart := preload("res://ui/dev/dev_chart.gd")
const COLORS: Array = [Color("#1f55b5"), Color("#c2440f"), Color("#7a7290")]

var preset_a: String = "normal"
var preset_b: String = "overtime"
var players: int = 1
var round_: int = 10
var curve: String = ""          # "" = every curve at once
var message: String = ""

var _edit: Dictionary = {}      # preset id -> Difficulty with my edits
var _charts: Dictionary = {}    # curve -> chart
var _explain: Label
var _now: Label
var _knobs: VBoxContainer

func title() -> String:
	return "Difficulty"

## For the search field: every curve.
func rows() -> Array:
	var out: Array = []
	for p: Dictionary in Difficulty.presets():
		out.append({"id": "preset:" + str(p.id), "cells": {"name": p.name}})
	var meta: Dictionary = edited(preset_a).meta.get("curves", {})
	for n: String in Difficulty.NAMES:
		out.append({"id": n, "cells": {"name": str(meta.get(_key(n), {}).get("label", n.capitalize())), "key": n}})
	return out

func detail(id: String) -> Control:
	if id.begins_with("preset:"):
		return UiD.heading(_name(id.get_slice(":", 1)))
	return UiD.col([UiD.heading(_label(id)), _make_chart(id, false, Vector2(600, 320)), UiD.para(edited(preset_a).explain(id), 600)])

static func _key(n: String) -> String:
	return {"zombie_speed": "walker_speed", "walker_share": "runner_share"}.get(n, n)

func _label(n: String) -> String:
	var meta: Dictionary = edited(preset_a).meta.get("curves", {})
	if n == "walker_share":
		return "Walker share"
	return str(meta.get(_key(n), {}).get("label", n.capitalize()))

func edited(id: String) -> Difficulty:
	if not _edit.has(id):
		_edit[id] = Difficulty.make(id)
	return _edit[id]

## Knobs that differ from the file: {path: value}.
func changes(id: String) -> Dictionary:
	var saved: Dictionary = {}
	for k: Dictionary in Difficulty.make(id).describe():
		saved[k["path"]] = k["value"]
	var out: Dictionary = {}
	for k: Dictionary in edited(id).describe():
		if not saved.has(k["path"]) or not is_equal_approx(saved[k["path"]], k["value"]):
			out[k["path"]] = k["value"]
	return out

static func can_save() -> bool:
	return not OS.has_feature("template") and FileAccess.file_exists("res://project.godot")

func full() -> Control:
	_charts.clear()
	var presets: Array[Dictionary] = Difficulty.presets()
	var ids: Array = presets.map(func(p: Dictionary) -> String: return p["id"])
	var names: Array = presets.map(func(p: Dictionary) -> String: return p["name"])
	var top: HFlowContainer = UiD.flow([
		UiD.label("preset", "OnNight"), UiD.pick(ids, names, preset_a, func(v: String) -> void:
			preset_a = v
			win.rebuild.call_deferred()),
		UiD.label("against", "OnNight"), UiD.pick([""] + ids, ["nothing"] + names, preset_b, func(v: String) -> void:
			preset_b = v
			win.rebuild.call_deferred())], 8)
	for p: Dictionary in presets:
		top.add_child(win.action_button("Use " + str(p.name), dev.bind("diff", {"preset": p.id}), "Use this preset in the current game"))
	var sliders: HBoxContainer = UiD.row([
		UiD.card(UiD.slider("players", 1, 8, 1, players, func(v: float) -> void:
			players = int(v)
			_redraw(), 130.0)),
		UiD.card(UiD.slider("round", 1, Difficulty.ROUNDS, 1, round_, func(v: float) -> void:
			round_ = int(v)
			_redraw(), 260.0))], 10)
	var list: HFlowContainer = UiD.choice([""] + Difficulty.NAMES, curve, func(v: String) -> void:
		curve = v
		win.rebuild.call_deferred(), ["all curves"] + Difficulty.NAMES.map(_label))
	var middle: VBoxContainer = UiD.col([], 8)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if curve == "":
		var g: GridContainer = Ui.grid(4, 6)
		for n: String in Difficulty.NAMES:
			var c: Chart = _make_chart(n, true, Vector2(200, 122))
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			c.clicked.connect(func() -> void:
				curve = n
				win.rebuild.call_deferred())
			g.add_child(c)
		var legend: PanelContainer = UiD.card(UiD.row([UiD.label("solid: " + _name(preset_a), "Strong", 14, COLORS[0]), UiD.label("dashed: " + (_name(preset_b) if preset_b != "" else "-"), "Strong", 14, COLORS[1]),
			UiD.label("numbers at the chosen round; click a chart to enlarge and edit it", "Note")], 18))
		middle.add_child(legend)
		middle.add_child(Ui.scroll(g))
	else:
		var c: Chart = _make_chart(curve, false, Vector2(560, 400))
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		middle.add_child(c)
		_now = UiD.label("", "Strong")
		_explain = UiD.para("")
		var words: VBoxContainer = UiD.col([_now, _explain], 6)
		middle.add_child(Ui.scroll(UiD.card(words)))
		_say()
	_knobs = UiD.col([], 2)
	var side: VBoxContainer = UiD.col([UiD.card(_actions(), "SlipPanel"), UiD.card(Ui.scroll(_knobs), "")], 6)
	side.custom_minimum_size.x = 430
	side.get_child(1).size_flags_vertical = Control.SIZE_EXPAND_FILL
	_fill_knobs()
	var body: HBoxContainer = UiD.row([middle, side], 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return UiD.col([top, sliders, list, body], 8)

func _name(id: String) -> String:
	for p: Dictionary in Difficulty.presets():
		if p["id"] == id:
			return p["name"]
	return id

func _series(n: String) -> Array:
	var out: Array = [{"name": _name(preset_a), "values": edited(preset_a).curve(n, players), "color": COLORS[0]}]
	if preset_b != "" and preset_b != preset_a:
		out.append({"name": _name(preset_b), "values": edited(preset_b).curve(n, players), "color": COLORS[1], "dash": true})
	if not changes(preset_a).is_empty():
		out.append({"name": "saved file", "values": Difficulty.make(preset_a).curve(n, players), "color": COLORS[2], "dash": true})
	return out

func _make_chart(n: String, small: bool, min_size: Vector2) -> Chart:
	var c := Chart.new()
	c.small = small
	c.custom_minimum_size = min_size
	c.put(_series(n), _unit(n), _label(n), round_)
	_charts[n] = c
	return c

func _unit(n: String) -> String:
	return str(edited(preset_a).meta.get("curves", {}).get(_key(n), {}).get("unit", ""))

func _redraw() -> void:
	for n: String in _charts:
		if is_instance_valid(_charts[n]):
			(_charts[n] as Chart).put(_series(n), _unit(n), _label(n), round_)
	_say()

func _say() -> void:
	if curve == "" or not is_instance_valid(_explain):
		return
	var d: Difficulty = edited(preset_a)
	_now.text = "Round %d, %d player%s (effective round %s): %s %s" % [round_, players, "" if players == 1 else "s", Glossary.num(d.effective(round_)),
		Chart.short(d.curve(curve, players)[round_ - 1]), _unit(curve)]
	_explain.text = d.explain(curve)

func _actions() -> Control:
	var note: Label = UiD.note(message if message != "" else ("%d unsaved changes to %s" % [changes(preset_a).size(), _name(preset_a)]), 400)
	return UiD.col([
		UiD.flow([
			UiD.button("Save to data/difficulty.json", func() -> void:
				var err: int = edited(preset_a).save()
				message = "Saved." if err == OK else "Could not write: %s" % error_string(err)
				_edit.clear()
				win.rebuild.call_deferred(), "Only when running from the project folder", not can_save()),
			UiD.button("Reset", func() -> void:
				_edit.erase(preset_a)
				message = ""
				win.rebuild.call_deferred(), "Back to what the file says"),
			win.action_button("Use edited preset", func() -> void:
				dev("diff", {"preset": preset_a, "set": changes(preset_a)}), "Apply these changes to the current game")]),
		note], 4)

## The editor is generated from describe(): masters always, then the knobs of the curve on screen.
func _fill_knobs() -> void:
	Ui.clear(_knobs)
	var d: Difficulty = edited(preset_a)
	var group: String = _key(curve) if curve != "" else ""
	var last: String = ""
	for k: Dictionary in d.describe():
		var g: String = k["group"]
		if g != "master" and curve != "" and g != group:
			continue
		if g != last:
			last = g
			_knobs.add_child(UiD.label("Master knobs" if g == "master" else _group_name(d, g), "Big"))
		var text: String = str(k["label"])
		if g != "master":
			text = text.get_slice(": ", 1) if text.contains(": ") else text
		var row: HBoxContainer = UiD.slider(text, k["min"], k["max"], k["step"], k["value"], func(v: float) -> void:
			d.set_knob(k["path"], v)
			message = ""
			_redraw(), 120.0, "%s\n%s\nunit: %s   path: %s" % [k["label"], k["desc"], k["unit"], k["path"]])
		var head: Label = row.get_child(0)
		head.custom_minimum_size.x = 210
		head.clip_text = true
		head.add_theme_font_size_override("font_size", 13)
		_knobs.add_child(row)

func _group_name(d: Difficulty, g: String) -> String:
	for kind: String in ["curves", "cadence"]:
		if d.meta.get(kind, {}).has(g):
			return str(d.meta[kind][g].get("label", g))
	return g.capitalize()
