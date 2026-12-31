class_name UiScreen
extends Control
## A full page. UiRoot stacks them: open() shows, Esc or `back` closes the top one. Set `first` so keyboard and pad start somewhere useful.

signal back

var app: Node            # the App API, or ui/mock/mock_app.gd
var ui: Node             # UiRoot, null in the gallery
var first: Control
var can_close: bool = true
var talk: ChatBox
var leave: Control          # controller: B goes here first, so one press never ends a game for everybody

func _init() -> void:
	Ui.full(self)
	theme = UiTheme.get_theme()
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func open(p_app: Node, p_ui: Node = null) -> UiScreen:
	app = p_app
	ui = p_ui
	return self

func _ready() -> void:
	build()
	if first:
		Ui.focus(first)

func build() -> void:
	pass

func _unhandled_input(event: InputEvent) -> void:
	if talk and is_visible_in_tree() and event.is_action_pressed("chat") and not event.is_echo():
		get_viewport().set_input_as_handled()
		talk.open(true)
		return
	if can_close and visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Ui.sound("ui_back")
		back.emit()

## The server talks while no HUD is there to show it: chat and toasts end up as chat lines.
func hear(e: Dictionary, chat: ChatBox) -> void:
	var pid: int = int(e.get("pid", 0))
	match str(e.get("k", "")):
		"chat":
			for p: Dictionary in lobby().get("players", []):
				if int(p["id"]) == pid:
					chat.line(str(p["name"]), Pal.player(int(p.get("color", 0))), str(e.get("m", "")))
		"toast" when pid == 0 or pid == int(lobby().get("me", -1)):
			chat.line("", Pal.GOLD, str(e["msg"]) if e.has("msg") else Data.text(str(e.get("key", "")), e.get("vars", {})))

## Dims whatever is behind with torn night paper instead of a flat black film.
func dim(alpha: float = 0.72) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(Pal.NIGHT_DEEP, alpha)
	Ui.full(c)
	add_child(c)
	return c

func app_call(method: String, args: Array = []) -> void:
	if app and app.has_method(method):
		app.callv(method, args)
	else:
		push_warning("App cannot do: " + method)

func lobby() -> Dictionary:
	var l: Variant = app.get("lobby") if app else null
	return l if l is Dictionary else {}

## The door to the developer panel (F2), only for the owner. With an entry in the menus its own corner button can go.
func dev_button() -> StickerButton:
	get_tree().call_group.call_deferred("dev_panel", "hide_corner_button")
	var b: StickerButton = StickerButton.make(Data.text("dev_panel_button", {"key": KeyCap.label_for("dev_panel")}), func() -> void: get_tree().call_group("dev_panel", "toggle"), "Night", "hammer", 0.8)
	b.name = "dev"
	return b

func feedback_button() -> StickerButton:
	var b := StickerButton.make("", func() -> void: get_tree().call_group("dev_panel", "take_feedback"), "Teal", "copy", 0.5)
	Settings.prompts_changed.connect(_feedback_text.bind(b))
	_feedback_text(b)
	return b

func _feedback_text(b: Button) -> void:
	b.text = Data.text("pad_feedback" if Controls.using_pad else "feedback_button")
