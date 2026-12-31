extends Tree
## A sortable list: click a column title. Columns: {key, title, width, align, tip}. Rows: {id, cells: {key: value},
## icon, tip, button}. Emits picked(id) and pressed_button(id).

signal picked(id: String)
signal pressed_button(id: String)

const Glossary := preload("res://ui/dev/dev_glossary.gd")

var _cols: Array = []
var _rows: Array = []
var _sort: String = ""
var _down: bool = false
var _selected: String = ""

func _init() -> void:
	hide_root = true
	select_mode = Tree.SELECT_ROW
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	column_title_clicked.connect(_on_title)
	item_selected.connect(_on_pick)
	button_clicked.connect(func(item: TreeItem, _c: int, _i: int, _b: int) -> void: pressed_button.emit(str(item.get_metadata(0))))

func fill(cols: Array, rows: Array, selected: String = "") -> void:
	action_width = 0
	for r: Dictionary in rows:
		var width: int = 0
		for b: Button in r.get("actions", []):
			width += ceili(UiTheme.bold.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 28
		action_width = maxi(action_width, width + 8) if width > 0 else action_width
	if action_width > 0:
		cols = cols + [{"key": "actions", "title": "Test", "width": action_width}]
	_cols = cols
	_rows = rows
	_selected = selected
	columns = cols.size()
	column_titles_visible = cols.size() > 1
	for i: int in cols.size():
		var c: Dictionary = cols[i]
		set_column_title(i, str(c.get("title", c["key"])))
		set_column_title_tooltip_text(i, str(c.get("tip", Glossary.tip(c["key"]))))
		set_column_title_alignment(i, int(c.get("align", HORIZONTAL_ALIGNMENT_LEFT)))
		var w: int = int(c.get("width", 0))
		set_column_expand(i, w == 0)
		set_column_custom_minimum_width(i, w)
		set_column_clip_content(i, true)
	_build()

func _build() -> void:
	for box: HBoxContainer in _buttons.values():
		for b: Node in box.get_children():
			box.remove_child(b)
		box.free()
	_buttons.clear()
	_scroll = Vector2.INF
	clear()
	var root: TreeItem = create_item()
	var rows: Array = _rows.duplicate()
	if _sort != "":
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var x: Variant = a["cells"].get(_sort, "")
			var y: Variant = b["cells"].get(_sort, "")
			var less: bool
			if (x is float or x is int) and (y is float or y is int):
				less = x < y
				if x == y:
					return str(a["id"]) < str(b["id"])
			else:
				less = str(x).naturalnocasecmp_to(str(y)) < 0
				if str(x) == str(y):
					return str(a["id"]) < str(b["id"])
			return less != _down)
	for r: Dictionary in rows:
		var it: TreeItem = create_item(root)
		it.set_metadata(0, r["id"])
		if action_width > 0:
			it.set_custom_minimum_height(37)
		if not r.get("actions", []).is_empty():
			var box: HBoxContainer = Ui.row(r.actions, 4)
			box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_clip.add_child(box)
			_buttons[it] = box
		for i: int in _cols.size():
			var key: String = _cols[i]["key"]
			var v: Variant = r["cells"].get(key, "")
			it.set_text(i, Glossary.num(v) if v is float else str(v))
			it.set_text_alignment(i, int(_cols[i].get("align", HORIZONTAL_ALIGNMENT_LEFT)))
			it.set_tooltip_text(i, str(r.get("tip", "%s: %s" % [_cols[i].get("title", key), it.get_text(i)])))
		if r.has("icon") and r["icon"] != null:
			it.set_icon(0, r["icon"])
			it.set_icon_max_width(0, 18)
		if r.has("color"):
			it.set_custom_bg_color(int(r.get("color_column", 0)), Color(r["color"], 0.55))
		if r.has("button"):
			it.add_button(_cols.size() - 1, r["button"])
		if str(r["id"]) == _selected:
			it.select(0)
			scroll_to_item.call_deferred(it)

func sort_by(key: String, down: bool = false) -> void:
	_sort = key
	_down = down
	_build()

func _on_title(column: int, _button: int) -> void:
	var key: String = _cols[column]["key"]
	if key == "actions":
		return
	_down = not _down if _sort == key else false
	_sort = key
	for i: int in _cols.size():
		set_column_title(i, str(_cols[i].get("title", _cols[i]["key"])) + (("  v" if _down else "  ^") if i == column else ""))
	_build()

func _on_pick() -> void:
	var it: TreeItem = get_selected()
	if it != null and str(it.get_metadata(0)) != _selected:
		_selected = str(it.get_metadata(0))
		picked.emit(_selected)

## Tree's built-in buttons only take icons. Keep labelled controls in the last column,
## clipped below the column titles. Only a scroll or resize changes their positions.
var _clip: Control
var _buttons: Dictionary[TreeItem, HBoxContainer] = {}
var _scroll: Vector2 = Vector2.INF
var _area: Vector2
var action_width: int = 0

func _place_actions() -> void:
	if _buttons.is_empty() or not is_visible_in_tree():
		return
	if _scroll == get_scroll() and _area == size:
		return
	_scroll = get_scroll()
	_area = size
	var top: float = get_item_area_rect(get_root().get_first_child(), columns - 1).position.y + _scroll.y
	_clip.position = Vector2(0, top)
	_clip.size = Vector2(size.x, maxf(0, size.y - top - 4))
	for item: TreeItem in _buttons:
		var rect := get_item_area_rect(item, columns - 1)
		var box: HBoxContainer = _buttons[item]
		box.position = rect.position - _clip.position + Vector2(9, 2)
		box.visible = box.position.y < _clip.size.y and box.position.y > -rect.size.y

func _process(_dt: float) -> void:
	_place_actions()
