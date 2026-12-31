class_name UiRoot
extends CanvasLayer
## The one UI node that lives as long as the program. App loads it, it shows the screen that belongs to App.state and stacks pages (settings, how to, credits, pause) on top.
## Pages: push("settings"), pop(). Everything goes through App; no screen talks to the network.

const PAGES := {"settings": "res://ui/screens/settings_screen.gd", "how": "res://ui/screens/how_screen.gd", "credits": "res://ui/screens/credits_screen.gd", "pause": "res://ui/screens/pause_menu.gd"}
const BACKDROP := "res://world/view/menu_backdrop.gd" # optional live picture behind the menu: a Control that fills itself

var nav := preload("res://ui/pad_nav.gd").new()
var controls := Controls.new()
var in_game: bool = false
var app: Node
var base: UiScreen                 # the screen of App.state, null while playing
var stack: Array[UiScreen] = []
var ctx: Ctx
var last_seed: int = 0             # survives a return to the lobby without keeping the screen script alive
var _music: Node
var _error: String = ""

func _ready() -> void:
	layer = 20 # above HUD and vignettes
	if app == null:
		app = get_node_or_null("/root/App")
	Controls.install()
	nav.ui = self
	add_child(nav)
	controls.ui = self
	add_child(controls)
	if ResourceLoader.exists("res://client/audio.gd") and DisplayServer.get_name() != "headless":
		_music = (load("res://client/audio.gd") as GDScript).new()
		add_child(_music)
		_music.call("setup_menu") # steps aside by itself while a game runs its own mixer
	app.connect("state_changed", show_state)
	app.connect("join_failed", func(why: String) -> void:
		if str(app.get("last_why")) == "kicked":
			why = Data.text("kick_reason_none")
		if not base is MainMenu: # the menu shows it by itself
			_error = why)
	app.connect("game_ready", _on_game)
	app.connect("pause_changed", func(on: bool) -> void:
		if _music: # the game's own mixer stands still too, the buttons should still click
			_music.call("speak_for_ui", on))
	show_state(str(app.get("state")))

func lost_pad() -> void:
	if not ctx or not is_instance_valid(ctx.hud) or app.state != "game":
		return
	if app.can_pause():
		if stack.is_empty():
			push("pause")
	else:
		ctx.hud.toast(Data.text("pad_lost"))

func _on_game(c: Ctx) -> void:
	ctx = c

func show_state(s: String) -> void:
	controls.cancel()
	if s in ["menu", "lobby", "connecting"]:
		ctx = null
	while not stack.is_empty():
		pop()
	if base:
		base.queue_free()
		base = null
	in_game = s in ["game", "reconnecting"]
	match s:
		"menu": base = MainMenu.new()
		"lobby": base = LobbyScreen.new()
		"connecting": base = WaitScreen.new()
		"reconnecting":
			base = WaitScreen.new()
			(base as WaitScreen).again = true
		"over":
			var result: Dictionary = app.lobby.get("result", {})
			base = OverScreen.new().put(result, result.get("won", false))
	if base:
		add_child(base.open(app, self))
		if s == "menu":
			_live(base)
			if _error != "":
				(base as MainMenu).fail(_error)
				_error = ""
	_tell_hud()

func _live(m: UiScreen) -> void:
	if ResourceLoader.exists(BACKDROP) and m.has_method("set_live"):
		m.call("set_live", (load(BACKDROP) as GDScript).new())

func push(page: String) -> void:
	controls.cancel()
	var s: UiScreen = (load(PAGES[page]) as GDScript).new()
	var under: UiScreen = stack.back() if not stack.is_empty() else base
	if under:
		under.visible = _keeps(under)
		under.process_mode = Node.PROCESS_MODE_DISABLED
	stack.append(s)
	s.back.connect(pop)
	add_child(s.open(app, self))
	_tell_hud()

## The main menu's picture stays behind a page, its buttons do not.
func _keeps(s: UiScreen) -> bool:
	if s is MainMenu:
		(s as MainMenu).only_picture(true)
		return true
	return false

func pop() -> void:
	if stack.is_empty():
		return
	stack.pop_back().queue_free()
	var under: UiScreen = stack.back() if not stack.is_empty() else base
	if under:
		under.visible = true
		under.process_mode = Node.PROCESS_MODE_INHERIT
		if under is MainMenu:
			(under as MainMenu).only_picture(false)
		if under.first and is_instance_valid(under.first):
			Ui.focus(under.first)
	_tell_hud()

func _tell_hud() -> void:
	app.call("hold", "menu", str(app.get("state")) == "game" and not stack.is_empty())
	if ctx and is_instance_valid(ctx.hud) and ctx.hud is Hud:
		(ctx.hud as Hud).pause_open = not stack.is_empty() or (base != null)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu") and str(app.get("state")) == "game" and stack.is_empty():
		if ctx and is_instance_valid(ctx.hud) and (ctx.hud as Hud).is_menu_open():
			return # the chat or a shop closes first
		push("pause")
		get_viewport().set_input_as_handled()
