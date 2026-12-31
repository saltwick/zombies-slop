class_name Hud
extends CanvasLayer
## The in-game interface. Contract for the other modules (as ctx.hud):
##   toast(text, color)  set_prompt(p)  deny_prompt()  set_progress(share, label)  hitmarker(head, kill)  announce(big, small, color, secs)  caption(text, color)
##   is_menu_open()   true: keyboard and mouse belong to a menu or the chat
##   wants_cursor()   true: the glow-up cards want the pointer, but walking goes on. client/player.gd may free the mouse for it; the keys 1 2 3 work either way
##   open_shop(kind, item)  close_shop()   bench, altar, tutor, plan; only opens in the quiet (Rules.quiet)

var ctx: Ctx
var root: Control            # scaled with the "ui_scale" setting
var parts: Dictionary[String, HudPart] = {}
var chat: ChatBox
var tab: TabScreen
var glow: GlowPicker
var shop: ShopMenu
var reel: ReelPanel
var pause_open: bool = false  # set by UiRoot
var events: HudEvents
var _slow: float = 0.0
var _g_at: float = 0.0

func setup(c: Ctx) -> void:
	ctx = c
	ctx.hud = self
	layer = 5
	root = Control.new()
	root.theme = UiTheme.get_theme()
	root.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for s: GDScript in [HudEdge, HudAim, HudMarkers, HudScoreboard, HudPlace, HudBands, HudVitals, HudSpells, HudGun, HudFeed, HudLabels, HudBoss, HudPrompt, HudBanner, HudDown, HudWheel]: # bottom to top
		var p: HudPart = s.new()
		p.name = s.get_global_name()
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(p)
		p.start(self)
		parts[p.name] = p
	chat = ChatBox.make(true)
	chat.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	chat.offset_left = 26
	chat.offset_right = 446
	chat.offset_top = -286
	chat.offset_bottom = -26
	chat.sent.connect(func(t: String) -> void: ctx.send({"t": "chat", "m": t}))
	root.add_child(chat)
	reel = ReelPanel.new()
	glow = GlowPicker.new()
	shop = ShopMenu.new()
	tab = TabScreen.new()
	for n: Control in [reel, glow, shop, tab]:
		root.add_child(n)
		n.call("start", self)
	events = HudEvents.new(self)
	ctx.on("g", func(_g: Dictionary) -> void: _g_at = ctx.time)
	_fit()
	get_viewport().size_changed.connect(_fit)
	Settings.changed.connect(_on_setting)
	Settings.prompts_changed.connect(_prompts)

func _on_setting(k: String) -> void:
	if k == "ui_scale":
		_fit()

func _prompts() -> void:
	for p: HudPart in parts.values():
		p.queue_redraw()
	for card: Card in glow._cards:
		card.queue_redraw()
	tab._sig = []
	shop._sig = ""

func _fit() -> void:
	if not is_inside_tree():
		return
	var s: float = clampf(float(Settings.value("ui_scale")) if Settings.value("ui_scale") != null else 1.0, 0.7, 1.5)
	root.scale = Vector2(s, s)
	root.size = get_viewport().get_visible_rect().size / s

func part(name_: String) -> HudPart:
	return parts.get(name_)

## Countdowns in G tick on between two messages.
func left(v: Variant) -> float:
	return maxf(0.0, (float(v) if v != null else 0.0) - (ctx.time - _g_at))

func playing() -> bool:
	return ctx.playing() and not ctx.me.is_empty()

func _process(dt: float) -> void:
	if ctx == null:
		return
	root.visible = playing()
	if not root.visible:
		return
	for p: HudPart in parts.values():
		p.visible = not tab.visible # Tab says all of it, larger
		p.tick(dt)
	chat.visible = not tab.visible
	parts["HudBands"].z_index = 3 if shop.visible else 0 # my money stays bright next to the prices
	for n: Variant in [glow, shop, tab, reel]:
		n.tick(dt)
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.1
		for p: HudPart in parts.values():
			p.slow()
		glow.slow()
		shop.slow()

func _unhandled_input(event: InputEvent) -> void:
	if ctx == null or not playing() or pause_open or event.is_echo():
		return
	if chat.typing:
		return
	if event.is_action_pressed("chat"):
		chat.open(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("score"):
		tab.show_tab(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_released("score"):
		tab.show_tab(false)
	elif tab.visible and event.is_action_pressed("interact") and Rules.quiet(ctx.G):
		tab.show_tab(false)
		open_shop("plan")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu") and shop.visible:
		close_shop()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("help") and bool(ctx.me.get("down", false)):
		events.call_for_help()

# ---- contract ----
func toast(text: String, color: Color = Pal.PAPER) -> void:
	(part("HudPrompt") as HudPrompt).toast(text, color)

func set_prompt(p: Variant) -> void:
	(part("HudPrompt") as HudPrompt).put(p if p is Dictionary else {})

func deny_prompt() -> void:
	(part("HudPrompt") as HudPrompt).deny()

func set_progress(share: float, label: String = "") -> void:
	(part("HudAim") as HudAim).progress(share, label)

func hitmarker(head: bool, kill: bool = false) -> void:
	(part("HudAim") as HudAim).hit(head, kill)

func announce(big: String, small: String = "", color: Color = Pal.PAPER, secs: float = 2.8) -> void:
	(part("HudBanner") as HudBanner).push(big, small, color, secs)

func caption(text: String, color: Color = Pal.GOLD) -> void:
	(part("HudBanner") as HudBanner).comic(text, color)

func feed(bits: Array) -> void:
	(part("HudFeed") as HudFeed).push(bits)

func is_menu_open() -> bool:
	return pause_open or (chat != null and chat.typing) or (shop != null and shop.visible)

func wants_cursor() -> bool:
	return glow.wants_cursor()

func open_shop(kind: String, item: Dictionary = {}) -> void:
	shop.open(kind, item)

func close_shop() -> void:
	shop.close()
