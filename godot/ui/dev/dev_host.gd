extends CanvasLayer
## The one dev panel, alive for the whole session so pages keep their state across games. Only the owner sees the panel. Everyone can send feedback.
## Opens with F2 or backquote (menu and game). F6 takes feedback (dev_feedback.gd). Other UI may call: get_tree().call_group("dev_panel", "toggle"),
## and hide_corner_button() once the main menu has its own entry.

const Window_ := preload("res://ui/dev/dev_window.gd")
const Theme_ := preload("res://ui/dev/dev_theme.gd")
const Log := preload("res://ui/dev/dev_log.gd")
const Feedback := preload("res://ui/dev/dev_feedback.gd")
const Self_path := "res://ui/dev/dev_host.gd"

signal opened(on: bool)

var ctx: Ctx
var log: RefCounted = Log.new()
var window: Control
var is_open: bool = false
var free_cam: bool = false
var outbox := preload("res://ui/dev/feedback_outbox.gd").new()
var noting: Control                   # the feedback screen while it is up
var corner_wanted: bool = Args.panel()

var _corner: Button
var _logging: bool = false
var _root: Control
var _said: Label
var _menu_was_open: bool = false       # the pause menu lay under the feedback screen
var _said_until: int = 0
var _mouse_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE

static func ensure(tree: SceneTree) -> Node:
	var have: Node = tree.root.get_node_or_null("DevHost")
	if have == null:
		have = (load(Self_path) as GDScript).new()
		have.name = "DevHost"
		if tree.root.is_node_ready():
			tree.root.add_child(have)
		else:
			tree.root.add_child.call_deferred(have)
	return have

func _init() -> void:
	layer = 96 # over the performance overlay, which would cover the header

func _ready() -> void:
	add_to_group("dev_panel")
	add_child(outbox)
	_root = Control.new()
	_root.theme = Theme_.get_theme()
	_root.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Ui.full(_root))
	_corner = Button.new()
	_corner.visible = false
	_corner.text = "DEV  (F2)"
	_corner.focus_mode = Control.FOCUS_NONE
	_corner.pressed.connect(open)
	_corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_corner.position = Vector2(10, 10)
	_root.add_child(_corner)
	_said = Ui.label("", "OnNight", 18)
	_said.add_theme_constant_override("outline_size", 8)
	_said.add_theme_color_override("font_outline_color", Pal.NIGHT_DEEP)
	_said.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_said.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_said.position.y = 90
	_said.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_said)

func hide_corner_button() -> void:
	corner_wanted = false

func attach(c: Ctx) -> void:
	ctx = c
	c.on("dev_result", _answer)
	c.on("g", _state)
	_state(c.G)
	_logging = false
	if Args.dev() or window != null:
		_log_on()
	if window:
		window.rebuild.call_deferred()

## Players who never open the panel do not pay for its log.
func _log_on() -> void:
	if not _logging and ctx != null:
		_logging = true
		log.attach(ctx)

func detach(c: Ctx) -> void:
	if ctx != c:
		return
	if _logging:
		log.detach()
	_logging = false
	App.hold("dev", false)
	ctx = null
	set_free_cam(false)
	Engine.time_scale = 1.0
	if window and is_inside_tree():
		window.rebuild.call_deferred()

func toggle() -> void:
	if is_open:
		close()
	else:
		open()

func open(page: String = "") -> void:
	if not is_inside_tree():
		return
	if not Args.panel():
		return
	_log_on()
	if not is_open:
		_menu_was_open = ctx != null and ctx.hud != null and bool(ctx.hud.get("pause_open"))
		is_open = true
		_mouse_before = Input.mouse_mode
		if window == null:
			window = Window_.new()
			window.host = self
			_root.add_child(Ui.full(window))
		window.visible = true
		window.rebuild()
		opened.emit(true)
	if page != "":
		window.show_page(page)
	_hold()

func close() -> void:
	if not is_open:
		return
	is_open = false
	App.hold("dev", false)
	window.visible = false
	window.leave()
	_let_go()
	if _menu_was_open and ctx != null:
		_hold()
	opened.emit(false)

func _let_go() -> void:
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus:
		focus.release_focus()
	if ctx != null and ctx.hud != null and ctx.hud.get("pause_open") != null:
		ctx.hud.set("pause_open", false)
	if ctx == null:
		Input.mouse_mode = _mouse_before

func _answer(e: Dictionary) -> void:
	if window:
		window.answer(e.text, e.ok)

func _state(g: Dictionary) -> void:
	var scale: float = float(g.get("dev", {}).get("slow", 1.0))
	if Engine.time_scale != scale:
		Engine.time_scale = scale

## The room stops the clock only when there are no other people.
func _hold() -> void:
	if is_open and ctx != null and ctx.playing():
		App.hold("dev", true)
	if ctx != null and ctx.hud != null and ctx.hud.get("pause_open") != null:
		ctx.hud.set("pause_open", true)
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or noting != null: # the feedback screen has its own keys
		return
	if k.keycode != KEY_F6 and not Args.panel():
		return
	if not is_open and not Args.dev() and _taken(k):
		return
	if k.keycode == KEY_F2 or k.physical_keycode == KEY_QUOTELEFT:
		toggle()
	elif k.keycode == KEY_ESCAPE and is_open:
		close()
	elif k.keycode == KEY_F6:
		take_feedback()
	elif k.keycode == KEY_F4 and ctx != null and not is_open:
		open("Inspect")
		window.page().inspect_aimed()
	else:
		return
	get_viewport().set_input_as_handled()

## A key the player gave to something in the game stays theirs.
func _taken(k: InputEventKey) -> bool:
	for a: StringName in InputMap.get_actions():
		if a != &"dev_panel" and not str(a).begins_with("ui_") and InputMap.event_is_action(k, a):
			return true
	return false

func _process(dt: float) -> void:
	_corner.visible = corner_wanted and not is_open and ctx == null and App.state == "menu"
	_said.visible = Time.get_ticks_msec() < _said_until and noting == null
	log.tick(dt)
	if noting != null:
		_hold()
	if is_open:
		_hold()
		window.tick(dt)
	if free_cam:
		_fly(dt)

# ---- feedback ----
## Takes the picture of what is on screen without the panel, then lets me draw and write on it.
func take_feedback() -> void:
	if noting != null or DisplayServer.get_name() == "headless":
		return
	if is_open:
		close()
		await RenderingServer.frame_post_draw
	else:
		_mouse_before = Input.mouse_mode
	_menu_was_open = ctx != null and ctx.hud != null and bool(ctx.hud.get("pause_open"))
	_said_until = 0
	_said.visible = false
	if noting != null:
		return
	noting = Feedback.new()
	noting.begin(self, await _picture())
	noting.closed.connect(_feedback_closed)
	_root.add_child(Ui.full(noting))
	_hold()

func _feedback_closed() -> void:
	if noting != null:
		noting.queue_free()
	noting = null
	_let_go()
	if _menu_was_open:
		_hold()

## Keep ordinary chat out of the picture, including the lobby and game over.
func _picture(redraw: bool = false) -> Image:
	var chats: Array[Node] = get_tree().get_nodes_in_group("chat_boxes").filter(func(c: Node) -> bool: return c.has_chat())
	chats.append_array(get_tree().get_nodes_in_group("online_private"))
	for chat: Node in chats:
		chat.modulate.a = 0.0
	if redraw or not chats.is_empty():
		await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	for chat: Node in chats:
		if is_instance_valid(chat):
			chat.modulate.a = 1.0
	return image

func chat_feedback(text: String) -> void:
	var note := Feedback.new()
	note.quick(self, await _picture(true), text)
	note.free()

func say(text: String) -> void:
	_said.text = text
	_said_until = Time.get_ticks_msec() + 4500

# ---- free camera ----
func set_free_cam(on: bool) -> void:
	free_cam = on
	if ctx != null and ctx.player != null:
		ctx.player.free_cam = on

## WASD along the view, space and C for up and down, shift is faster. The mouse still turns the player's yaw and pitch.
func _fly(dt: float) -> void:
	if ctx == null or ctx.player == null or is_open or noting != null:
		return
	var p: Player = ctx.player
	var cam: Camera3D = ctx.camera
	cam.rotation = Vector3(p.pitch, p.yaw, 0.0)
	var move := Vector3(Input.get_axis("move_left", "move_right"), 0.0, -Input.get_axis("move_back", "move_forward"))
	var up: float = float(Input.is_action_pressed("jump")) - float(Input.is_action_pressed("slide"))
	var speed: float = 24.0 if Input.is_action_pressed("sprint") else 9.0
	cam.position += (cam.basis * move + Vector3.UP * up) * speed * dt / maxf(0.05, Engine.time_scale)
