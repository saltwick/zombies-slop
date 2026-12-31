extends Control
## Layout: header with the search field, page list left, list in the middle, detail right. A page with full()
## takes middle and right. A search looks through every page at once.

const TestBar := preload("res://ui/dev/dev_bar.gd")
const Table := preload("res://ui/dev/dev_table.gd")
const UiD := preload("res://ui/dev/dev_ui.gd")
const Theme_ := preload("res://ui/dev/dev_theme.gd")
const PAGES: Array[String] = ["look", "feedback", "weapons", "gear", "perks", "glowups", "magic", "ground", "mods", "zombies", "loot", "maps", "difficulty",
	"cheats", "inspect", "sounds", "models", "text", "health"]

var host: CanvasLayer
var pages: Array = []
var current: int = 0
var query: String = ""

var _nav: VBoxContainer
var _body: HBoxContainer
var _mid: VBoxContainer
var _table: Table
var _detail: ScrollContainer
var _full: Control
var _search: LineEdit
var _status: Label
var shade := ColorRect.new()
var _answer: Label
var bar := TestBar.new()
var _nav_group := ButtonGroup.new()
var _hits: Dictionary = {}     # search row id -> [page index, item id]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for id: String in PAGES:
		var path: String = "res://ui/dev/pages/%s.gd" % id
		var script: GDScript = load(path) as GDScript if ResourceLoader.exists(path) else null
		if script == null or not script.can_instantiate():
			push_error("dev page does not load: " + id)
			continue
		var p: RefCounted = script.new()
		p.win = self
		p.page_id = id
		pages.append(p)
	shade.color = Color(Pal.NIGHT_DEEP, 0.90)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Ui.full(shade))
	_search = LineEdit.new()
	_search.placeholder_text = "Search everything: names, ids, keys   (Ctrl+F)"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.x = 460
	_search.text_changed.connect(func(t: String) -> void:
		query = t.strip_edges().to_lower()
		_show())
	_status = UiD.label("", "OnNight")
	_answer = UiD.label("", "OnNight", 17, Pal.GOLD)
	_answer.clip_text = true
	_answer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.win = self
	bar.build(playing())
	var head := UiD.row([UiD.label("Dev panel", "Heading", 24, Pal.PAPER), Ui.gap(18, 0), _search, Ui.gap(12, 0), _status, _answer, UiD.button("Feedback (F6)", host.take_feedback, "A picture of the game behind this panel, to draw on and send"), UiD.button("Close (F2)", func() -> void: host.close())], 10)
	_nav = UiD.col([], 3)
	_nav.custom_minimum_size.x = 132
	for i: int in pages.size():
		var b: Button = UiD.button(pages[i].title(), show_index.bind(i))
		b.theme_type_variation = "ChoiceButton"
		b.toggle_mode = true
		b.button_group = _nav_group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_nav.add_child(b)
	_mid = UiD.col([], 6)
	_detail = ScrollContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_full = MarginContainer.new()
	_full.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_full.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body = UiD.row([_nav, _mid, _detail, _full], 10)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var all := UiD.col([head, UiD.card(bar, "SunkPanel"), _body], 8)
	var pad: MarginContainer = Ui.pad(all, 12, 10, 12, 10)
	add_child(Ui.full(pad))
	_show()

func playing() -> bool:
	return host.ctx != null and host.ctx.playing() and not host.ctx.me.is_empty()

func action_button(label: String, fn: Callable, tip: String, always: bool = false) -> Button:
	var disabled: bool = not always and not playing()
	var b := UiD.button(label, fn, "Start a test game first" if disabled else tip, disabled)
	b.focus_mode = Control.FOCUS_ALL
	return b

func send(m: Dictionary) -> void:
	if m.cmd == "start_test":
		start_test(m.map, 1 if playing() else bar.number())
	elif playing():
		host.ctx.send(m)
	else:
		answer("Start a test game first", false)

func start_test(id: String, n: int) -> void:
	answer("Starting " + str(Data.map(id).get("name", id)))
	App.quick_play({"closed": true, "bots": 0, "map": id, "test_round": n})

func answer(message: String, success: bool = true) -> void:
	_answer.text = message
	_answer.tooltip_text = message
	_answer.add_theme_color_override("font_color", Pal.GOLD if success else Color("#ff997e"))

func page() -> RefCounted:
	return pages[current]

func page_index(title_or_id: String) -> int:
	for i: int in pages.size():
		if pages[i].title() == title_or_id or PAGES[i] == title_or_id:
			return i
	return -1

func show_page(title_or_id: String) -> void:
	var i: int = page_index(title_or_id)
	if i >= 0:
		show_index(i)

func show_index(i: int) -> void:
	if not pages.is_empty() and i != current:
		pages[current].leave()
	current = i
	query = ""
	if _search:
		_search.text = ""
		_show()

func select(id: String) -> void:
	page().selected = id
	_show()

## The page draws itself again, list and all.
func rebuild() -> void:
	if is_node_ready() and visible:
		_show()

## Only the detail side, after a toggle: keeps the list and its scroll.
func refresh_detail() -> void:
	if query != "" and _hits.has(_search_key):
		_look(_search_key)
		return
	var p: RefCounted = page()
	var at: int = _detail.scroll_vertical
	Ui.clear(_detail)
	var d: Control = p.detail(p.selected) if p.selected != "" else null
	if d:
		_fit(d)
		_detail.scroll_vertical = at
		_detail.set_deferred("scroll_vertical", at)

func leave() -> void:
	for p: RefCounted in pages:
		p.leave()

func _exit_tree() -> void:
	for p: RefCounted in pages:
		if p.has_method("shutdown"):
			p.shutdown()
		p.win = null # pages and window hold each other

func tick(dt: float) -> void:
	if bar.running != playing():
		bar.build(playing())
		_show()
	bar.sync()
	page().tick(dt)
	var c: Ctx = host.ctx
	_status.text = "round %d, %d zombies" % [int(c.G.get("round", 0)), c.zombies.size()] if c != null and c.playing() else "no game running"

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if visible and k != null and k.pressed and k.keycode == KEY_F and k.ctrl_pressed:
		_search.grab_focus()
		get_viewport().set_input_as_handled()

func _show() -> void:
	if pages.is_empty():
		return
	(_nav.get_child(current) as Button).button_pressed = true
	var preview: bool = query == "" and PAGES[current] == "look"
	shade.anchor_bottom = 0.0 if preview else 1.0
	shade.offset_bottom = 60 if preview else 0
	Ui.clear(_mid)
	Ui.clear(_detail)
	Ui.clear(_full)
	_table = null
	var p: RefCounted = page()
	var full: Control = null if query != "" else p.full()
	_full.visible = full != null
	_mid.visible = full == null
	_detail.visible = full == null
	if full != null:
		_full.add_child(full)
		return
	var table := Table.new()
	_table = table
	if query != "":
		_search_into(table)
		return
	var tools: Control = p.toolbar()
	if tools:
		_mid.add_child(tools)
	_mid.add_child(table)
	_mid.custom_minimum_size.x = p.list_width()
	var rows: Array = p.rows()
	if p.selected == "" or not rows.any(func(r: Dictionary) -> bool: return r["id"] == p.selected):
		p.selected = str(rows[0]["id"]) if not rows.is_empty() else ""
	for row: Dictionary in rows:
		row["actions"] = p.actions(row.id)
	table.fill(p.columns(), rows, p.selected)
	_mid.custom_minimum_size.x += table.action_width
	table.picked.connect(func(id: String) -> void:
		p.selected = id
		refresh_detail())
	table.pressed_button.connect(p.button_pressed)
	refresh_detail()

func _search_into(table: Table) -> void:
	_hits.clear()
	var out: Array = []
	var order: Array = [current]
	for i: int in pages.size():
		if i != current:
			order.append(i)
	for i: int in order:
		var found: int = 0
		for r: Dictionary in pages[i].rows():
			var hay: String = str(r["id"]).to_lower()
			for v: Variant in r["cells"].values():
				hay += " " + str(v).to_lower()
			if not hay.contains(query):
				continue
			var key: String = "%d:%s" % [i, r["id"]]
			_hits[key] = [i, r["id"]]
			out.append({"id": key, "actions": pages[i].actions(r.id), "cells": {"page": pages[i].title(), "name": r["cells"].get("name", r["id"]), "item": r["id"]}, "icon": r.get("icon")})
			found += 1
			if found >= 60 or out.size() >= 400:
				break
	_mid.add_child(UiD.note("%d matches. Click to look, then 'Open in page'." % out.size()))
	_mid.add_child(table)
	_mid.custom_minimum_size.x = 700
	table.fill([{"key": "name", "title": "Name"}, {"key": "page", "title": "Page", "width": 100}, {"key": "item", "title": "Id", "width": 170}], out)
	table.picked.connect(_look)
	if not out.is_empty():
		_look(out[0]["id"])

var _search_key: String = ""

func _look(key: String) -> void:
	_search_key = key
	var hit: Array = _hits[key]
	var p: RefCounted = pages[hit[0]]
	Ui.clear(_detail)
	var open: Button = UiD.button("Open in page: " + p.title(), func() -> void:
		var id: String = hit[1]
		show_index(hit[0])
		pages[current].selected = id
		_show())
	var d: Control = p.detail(hit[1])
	var box := UiD.col([UiD.row([open])], 8)
	if d:
		box.add_child(d)
	_fit(box)

func _fit(d: Control) -> void:
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card: PanelContainer = Ui.panel("", d)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(card)
