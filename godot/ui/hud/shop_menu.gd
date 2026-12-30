class_name ShopMenu
extends Control
## The full page of the Tinker Bench and the tutor and the planner, only for the quiet (Rules.quiet): holding F there opens it (client/interact.gd). In a round one press on a spot buys.
## Closes with F, Esc, any walking key, when the machine is out of reach, and by itself when the round starts.
## Messages: {t: bench, id, what: "tier"|"mod"|"look", i} and {t: learn, id, up}. The bench tells with event `bench {gun, mods, ...}` what lies on the table.

const REACH := 5.0
var hud: Hud
var kind: String = ""
var item: Dictionary = {}
var page: Control                     # BenchPage, BlipPage or Planner
var _box: CenterContainer
var _sig: String = ""
var _at: Vector3 = Vector3.INF
var _opened: float = 0.0

func start(h: Hud) -> void:
	hud = h
	Ui.full(self)
	visible = false
	mouse_filter = MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color(Pal.NIGHT_DEEP, 0.45)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(Ui.full(veil))
	_box = CenterContainer.new()
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(Ui.full(_box))
	_box.offset_bottom = -20
	_box.offset_right = -300 # my wristband stays readable next to it
	hud.ctx.on("bench", func(e: Dictionary) -> void:
		if visible and page is BenchPage and int(e.get("pid", hud.ctx.my_id)) == hud.ctx.my_id:
			_keep_focus(func() -> void: (page as BenchPage).put_table(str(e.get("gun", "")), e.get("mods", []))))

## Stations with more to say than their spots. Altars have none: what they sell stands there.
static func has_page(p_kind: String) -> bool:
	return p_kind in ["bench", "tutor", "plan"]

func open(p_kind: String, p_item: Dictionary = {}) -> void:
	if not has_page(p_kind) or not Rules.quiet(hud.ctx.G):
		return
	kind = p_kind
	item = p_item
	_opened = hud.ctx.time
	_at = hud.ctx.player.pos if hud.ctx.player else Vector3.INF
	Ui.clear(_box)
	page = BenchPage.new() if kind == "bench" else (Planner.new() if kind == "plan" else BlipPage.new())
	page.set("shop", self)
	_box.add_child(page)
	_sig = ""
	visible = true
	slow()
	_first_focus()
	Ui.sound("ui_open")

## A page taller than the screen shrinks until it fits.
func _fit() -> void:
	for i: int in 3: # wrapped texts settle in the second one, the tiles around them in the third
		await get_tree().process_frame
	if page and is_instance_valid(page):
		var k: float = clampf((size.y - 48.0) / maxf(1.0, page.get_combined_minimum_size().y), 0.5, 1.0)
		_box.pivot_offset = Vector2(_box.size.x * 0.5, 0.0) # a page that is too tall makes the box taller than the screen, downwards
		_box.scale = Vector2.ONE * k
		_box.position.y = 14.0 if k < 1.0 else 0.0

func _first_focus() -> void:
	var b: Variant = page.get("first")
	if b is Control and is_instance_valid(b):
		Ui.focus(b)

func close() -> void:
	if visible:
		visible = false
		Ui.clear(_box)
		page = null
		Ui.sound("ui_back")

func money() -> int:
	return int(hud.ctx.me.get("points", 0))

func price(base: float) -> int: # the tutor; the bench has its own sums in core/progress.gd
	return AbilityRules.price(base, hud.ctx.G, hud.ctx.me)

func send(m: Dictionary) -> void:
	m["id"] = str(item.get("id", ""))
	hud.ctx.send(m)

func tick(_dt: float) -> void:
	if visible and (hud.ctx.me.get("down", false) or hud.ctx.me.get("dead", false) or not hud.playing() or not Rules.quiet(hud.ctx.G)):
		close()

func slow() -> void:
	if not visible:
		return
	if kind != "plan" and hud.ctx.player and _at != Vector3.INF and hud.ctx.player.pos.distance_to(_at) > REACH:
		close()
		return
	var m: Dictionary = hud.ctx.me
	var sig: String = str([m.get("points"), m.get("weapons"), m.get("schools"), m.get("bananas"), m.get("cur"), m.get("plan"), m.get("free_ups"), m.get("free_spells")])
	if sig != _sig and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): # rebuilding between press and release would eat the click
		_sig = sig
		_keep_focus(func() -> void: page.call("refresh"))

## Rebuilding must not take the keyboard away from the button it was on.
func _keep_focus(build: Callable) -> void:
	_fit()
	var had: Control = get_viewport().gui_get_focus_owner()
	var name_: String = str(had.name) if had and is_ancestor_of(had) else ""
	build.call()
	if name_ != "":
		var again: Node = page.find_child(name_, true, false)
		if again is Control:
			Ui.focus(again as Control)

func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo() or hud.ctx.time - _opened < 0.15:
		return
	for a: String in ["interact", "menu", "move_forward", "move_back", "move_left", "move_right", "jump"]:
		if event.is_action_pressed(a) and not (a == "jump" and get_viewport().gui_get_focus_owner() != null):
			close()
			if a in ["interact", "menu"]:
				get_viewport().set_input_as_handled()
			return
