extends CanvasLayer
## Only the front sheet owns focus. Triggers walk its tree in order, including buttons
## that have no natural neighbour in the direction of a D-pad press.

const Keyboard := preload("res://ui/kit/pad_keyboard.gd")
var ui: UiRoot
var keyboard: Keyboard
var _ring := Control.new()
var _dev: Node

func _ready() -> void:
	layer = 101
	_ring.z_index = 10
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	_dev = get_tree().get_first_node_in_group("dev_panel")

func active() -> bool:
	return ui.base != null or not ui.stack.is_empty() or (ui.ctx and ui.ctx.menu_open()) or (_dev and (_dev.noting or _dev.is_open))

func page() -> Control:
	if is_instance_valid(keyboard):
		return keyboard
	if _dev:
		if _dev.noting:
			return _dev.noting
		if _dev.is_open:
			return _dev.window
	var screen: UiScreen = ui.stack.back() if not ui.stack.is_empty() else ui.base
	if screen:
		for child: Node in screen.get_children():
			if child is AskBox or child.name == "OnlineDialog":
				return child
		if screen is MainMenu:
			if screen._alone.visible:
				return screen._alone
			if screen._join.visible:
				return screen._join
		return screen
	if ui.ctx and ui.ctx.hud is Hud:
		var h: Hud = ui.ctx.hud
		if h.chat.typing:
			return h.chat
		if h.shop.visible:
			return h.shop
	return null

func can_chat() -> bool:
	var p := page()
	return p is UiScreen and p.talk != null

func chat() -> void:
	_type((page() as UiScreen).talk.edit)

func _type(field: Control) -> void:
	keyboard = Keyboard.new()
	add_child(keyboard)
	keyboard.start(field)

func _process(dt: float) -> void:
	_ring.visible = Controls.using_pad and active()
	if not _ring.visible:
		return
	var p := page()
	if not p:
		_ring.hide()
		return
	if _dev and p == _dev.noting and p.get("canvas"):
		p.canvas.point(Controls.stick(true), dt)
	if p is ChatBox:
		_type(p.edit)
		return
	var c := _focus(p)
	if not c:
		_ring.hide()
		return
	var rect := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
	_ring.position = rect.position
	if _ring.size != rect.size:
		_ring.size = rect.size
		_ring.queue_redraw()

func _draw_ring() -> void:
	var rect := Rect2(Vector2.ZERO, _ring.size).grow(4)
	var edge := Sketch.rect(rect, 7, 9, 1.5)
	Sketch.line(_ring.get_canvas_item(), edge, Pal.INK, 8)
	Sketch.line(_ring.get_canvas_item(), edge, Pal.CYAN, 4)

func _valid(c: Control) -> bool:
	return c.is_visible_in_tree() and c.focus_mode == Control.FOCUS_ALL and not (c is BaseButton and c.disabled) and not c is ScrollBar

func _items(p: Control) -> Array[Control]:
	var items: Array[Control] = []
	for n: Control in p.find_children("*", "Control", true, false):
		if _valid(n):
			items.append(n)
	return items

func _focus(p: Control) -> Control:
	var c := get_viewport().gui_get_focus_owner()
	if c and p.is_ancestor_of(c) and _valid(c):
		return c
	if p is UiScreen and is_instance_valid(p.first) and _valid(p.first):
		c = p.first
	else:
		var list := _items(p)
		if list.is_empty():
			return null
		c = list[0]
	c.grab_focus()
	return c

func press(key: String) -> void:
	var p := page()
	if not p:
		return
	if key == "b" or (key == "menu" and not p is Keyboard):
		_back(p)
		return
	if _dev and p == _dev.noting and key == "rb" and p.get("canvas"):
		p.canvas.pen()
		return
	if p is SettingsScreen and key in ["lb", "rb"]:
		p.step_tab(1 if key == "rb" else -1)
		return
	if p is Keyboard and p.shortcut(key):
		return
	var c := _focus(p)
	if not c:
		return
	if key == "x" and p is SettingsScreen:
		for row: KeyRow in p._keys:
			if row.pad and row._slots.has(c):
				row.clear_slot(row._slots.find(c))
				return
	if key == "a":
		if c is LineEdit or c is TextEdit:
			_type(c)
		elif c is BaseButton:
			for on: bool in [true, false]:
				var e := InputEventAction.new()
				e.action = "ui_accept"
				e.pressed = on
				get_viewport().push_input(e, true)
		return
	if key in ["left", "right"] and c is HSlider:
		c.value += c.step * (1 if key == "right" else -1)
		return
	var list := _items(p)
	if key in ["up", "down"] and p is SettingsScreen and p._list.is_ancestor_of(c):
		var row: Node = c
		while row.get_parent() != p._list:
			row = row.get_parent()
		var d := 1 if key == "down" else -1
		var i := row.get_index() + d
		while i >= 0 and i < p._list.get_child_count():
			var options := _items(p._list.get_child(i))
			if not options.is_empty():
				if not row is KeyRow and p._list.get_child(i) is KeyRow:
					options[0].grab_focus()
					return
				var near := options[0]
				for option: Control in options:
					if absf(option.global_position.x - c.global_position.x) < absf(near.global_position.x - c.global_position.x):
						near = option
				near.grab_focus()
				return
			i += d
	if key in ["lt", "rt"]:
		list[wrapi(list.find(c) + (1 if key == "rt" else -1), 0, list.size())].grab_focus()
	elif key in ["left", "right", "up", "down"]:
		var dir: Vector2 = {"left":Vector2.LEFT, "right":Vector2.RIGHT, "up":Vector2.UP, "down":Vector2.DOWN}[key]
		var next := _nearest(c, list, dir)
		if next:
			next.grab_focus()

# Prefer the next row in a scrolling list even when it lies behind the fixed footer.
func _nearest(c: Control, list: Array[Control], dir: Vector2) -> Control:
	var best: Control
	var cost := INF
	var scroll := c.find_parent("PadScroll")
	var here := c.get_global_rect().get_center()
	for b: Control in list:
		var d := b.get_global_rect().get_center() - here
		var along := d.dot(dir)
		if along < 12.0:
			continue
		var across := absf(d.cross(dir))
		var score := along + 2.0 * across
		if scroll and not scroll.is_ancestor_of(b):
			score += 5000
		if score < cost:
			cost = score
			best = b
	return best

func _back(p: Control) -> void:
	if p is Keyboard:
		p.close(false)
	elif p is AskBox:
		p._close()
	elif p.name == "OnlineDialog":
		p.queue_free()
	elif p is ShopMenu:
		p.close()
	elif p is ChatBox:
		p.open(false)
	elif p is UiScreen:
		if p.can_close:
			p.back.emit()
		elif p is WaitScreen:
			p.app_call("leave")
		elif p is LobbyScreen or p is OverScreen:
			ui.app.leave()
	elif ui.base is MainMenu and ui.base.is_ancestor_of(p):
		p.hide()
		Ui.focus(ui.base.first)
	elif _dev:
		if _dev.noting:
			_dev.noting.close()
		elif _dev.is_open:
			_dev.close()
