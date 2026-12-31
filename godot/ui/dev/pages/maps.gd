extends "res://ui/dev/dev_page.gd"
## A map as the layout roll makes it: levels, layers, every variant group clickable, seeds, house rules, validator, items.

const Preview := preload("res://ui/dev/dev_map.gd")

var seed: int = 1
var fixed: Dictionary = {}      # group -> option, "rules" -> [ids]
var layers: Dictionary = {}
var level: int = 0
var show_items: bool = false
var _job: Thread
var _job_map: String = ""
var _results: Dictionary = {}   # map id -> validator report

func title() -> String:
	return "Maps"

func list_width() -> float:
	return 200.0

func rows() -> Array:
	var out: Array = []
	for id: String in MapLoader.ids():
		out.append({"id": id, "cells": {"name": str(Data.map(id).get("name", id))}, "icon": UiIcon.tex("door")})
	return out

var _for: String = ""

func detail(id: String) -> Control:
	var map: Dictionary = Data.map(id)
	if map.is_empty():
		return null
	if _for != id:
		_for = id
		fixed = {}
		level = 0
	var layout: Layout = Layout.roll(map, seed, fixed)
	var made: Array = Preview.render(layout.patched(), layers)
	var images: Array = made[0]
	var preview: MapPreview = made[1]
	level = clampi(level, 0, images.size() - 1)
	var img: Image = images[level]
	var scale_: float = minf(640.0 / img.get_width(), 640.0 / img.get_height())
	var pic := TextureRect.new()
	pic.texture = ImageTexture.create_from_image(img)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.custom_minimum_size = Vector2(img.get_width(), img.get_height()) * scale_
	pic.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var left: VBoxContainer = UiD.col([], 6)
	if images.size() > 1:
		left.add_child(UiD.choice(range(images.size()), level, func(v: int) -> void:
			level = v
			win.refresh_detail.call_deferred(), range(images.size()).map(func(l: int) -> String: return "level %d" % l)))
	left.add_child(pic)
	var toggles: HFlowContainer = UiD.flow([], 8)
	for l: String in Preview.LAYERS:
		toggles.add_child(UiD.toggle(l, layers.get(l, true), func(v: bool) -> void:
			layers[l] = v
			win.refresh_detail.call_deferred()))
	left.add_child(toggles)
	left.add_child(UiD.note("Letters: " + MapPreview.LEGEND + ".  Yellow window, red zombie spawn, green player spawn, orange door, cyan dots training loop, violet Blip only.", maxf(380.0, img.get_width() * scale_)))
	var right: VBoxContainer = UiD.col([], 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(UiD.title(str(map.get("name", id)), id))
	if map.has("desc"):
		right.add_child(UiD.note(str(map["desc"])))
	var seed_edit := SpinBox.new()
	seed_edit.min_value = 1
	seed_edit.max_value = 999999999
	seed_edit.value = seed
	seed_edit.value_changed.connect(func(v: float) -> void:
		seed = int(v)
		win.refresh_detail.call_deferred())
	right.add_child(UiD.row([UiD.label("seed"), seed_edit, UiD.button("Roll another", func() -> void:
		seed = randi() % 1000000 + 1
		fixed = {}
		win.refresh_detail.call_deferred()), UiD.button("Unpin all", func() -> void:
		fixed = {}
		win.refresh_detail.call_deferred(), "Let the seed decide again", fixed.is_empty())]))
	right.add_child(UiD.label("Variant groups (click an option to pin it)", "Big"))
	var live: bool = in_game() and str(ctx.G.get("map", "")) == id
	for g: Dictionary in map.get("variants", []):
		var ids: Array = g["options"].map(func(o: Dictionary) -> String: return o["id"])
		var names: Array = g["options"].map(func(o: Dictionary) -> String: return ("* " if fixed.get(g["id"], "") == o["id"] else "") + str(o.get("name", o["id"])))
		var head: HBoxContainer = UiD.row([UiD.label(str(g.get("name", g["id"])), "Strong")])
		if live:
			var pick: String = layout.picks[g["id"]]
			var current: bool = ctx.layout.picks.get(g["id"]) == pick
			head.add_child(UiD.button("In use" if current else "Restart with this option", func() -> void:
				dev("layout", {"group": g["id"], "option": pick}), "Starts a new run for everyone and resets all progress.", current))
		right.add_child(head)
		right.add_child(UiD.choice(ids, layout.picks.get(g["id"], ""), func(v: String) -> void:
			fixed[g["id"]] = v
			win.refresh_detail.call_deferred(), names))
		var say: String = str(Layout.option(map, g["id"], str(layout.picks.get(g["id"], ""))).get("say", ""))
		if say != "":
			right.add_child(UiD.note(say, 420))
	if (map.get("variants", []) as Array).is_empty():
		right.add_child(UiD.note("This map has no variant groups."))
	right.add_child(UiD.label("House rules", "Big"))
	var rules: HFlowContainer = UiD.flow([], 10)
	for r: String in Layout.rule_table():
		var row: Dictionary = Layout.rule_table()[r]
		rules.add_child(UiD.toggle(str(row.get("name", r)), layout.rules.has(r), func(v: bool) -> void:
			var now: Array = layout.rules.duplicate()
			if v:
				now.append(r)
			else:
				now.erase(r)
			fixed["rules"] = now
			win.refresh_detail.call_deferred(), str(row.get("desc", ""))))
	right.add_child(rules)
	right.add_child(UiD.label("Validator", "Big"))
	var busy: bool = _job != null
	right.add_child(UiD.row([UiD.button("Check the layouts", _validate.bind(id, 100), "A sample of layouts, a few seconds", busy), UiD.button("Check thoroughly", _validate.bind(id, MapValidator.SAMPLE), "The same as tools/maps/validate.sh", busy),
		UiD.label("working..." if busy else "", "Strong")]))
	if _results.has(id):
		right.add_child(UiD.card(_report(_results[id]), "SunkPanel"))
	var items: Dictionary = preview.grid.items
	right.add_child(UiD.row([UiD.label("Items (%d), doors %d, windows %d" % [items.size(), preview.grid.doors.size(), preview.grid.windows.size()], "Big"), UiD.button("hide" if show_items else "show", func() -> void:
		show_items = not show_items
		win.refresh_detail.call_deferred())]))
	if show_items:
		var rows_: Array = []
		for k: String in items:
			var it: Dictionary = items[k]
			rows_.append([k, str(it.get("kind", "")), str(it.get("room", "")), str(it.get("weapon", it.get("perk", it.get("school", it.get("crate", ""))))), str(snappedf(it["pos"].x, 0.1)) + ", " + str(snappedf(it["pos"].y, 0.1)) + ", " + str(snappedf(it["pos"].z, 0.1))])
		rows_.sort_custom(func(a: Array, b: Array) -> bool: return a[1] + a[0] < b[1] + b[0])
		right.add_child(UiD.table(["id", "kind", "room", "what", "x, y, z"], rows_))
	var out: HBoxContainer = UiD.row([left, right], 14)
	return out

func _report(r: Dictionary) -> Control:
	var box: VBoxContainer = UiD.col([UiD.label("%d of %d layouts, %d floor plans: %d errors, %d warnings" % [r["tried"], r["possible"], r["geometries"], r["errors"].size(), r["warnings"].size()], "Strong")], 2)
	for kind: String in ["errors", "warnings"]:
		var n: int = 0
		for line: String in r[kind]:
			n += 1
			if n > 25:
				box.add_child(UiD.note("... and %d more" % (r[kind].size() - 25)))
				break
			box.add_child(UiD.note("%s %s  (%dx)" % ["ERROR" if kind == "errors" else "warn", line, r[kind][line]["n"]], 420, str(r[kind][line]["picks"])))
	return box

func _validate(id: String, sample: int) -> void:
	if _job != null:
		return
	_job = Thread.new()
	_job_map = id
	var map: Dictionary = Data.map(id)
	Layout.rule_table() # read once here, not from two threads
	_job.start(func() -> Dictionary:
		var v := MapValidator.new()
		v.sample = sample
		return v.run(map))
	win.refresh_detail.call_deferred()

func tick(_dt: float) -> void:
	if _job != null and not _job.is_alive():
		_finish()
		win.refresh_detail()

func _finish() -> void:
	_results[_job_map] = _job.wait_to_finish()
	_job = null

func validating() -> bool:
	return _job != null

func shutdown() -> void:
	if _job != null:
		_finish()
