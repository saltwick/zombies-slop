extends TestCase
const Pad := preload("res://tests/pad_events.gd")

class PadRoom extends MockApp:
	signal game_ready(c: Ctx)
	signal pause_changed(on: bool)
	var solo := false
	var paused := false
	var ctx: Ctx
	var actions: Array[String] = []
	func can_pause() -> bool: return solo
	func hold(_who: String, on: bool) -> void: paused = on and solo
	func _input(e: InputEvent) -> void:
		if e is InputEventAction:
			actions.append(str(e.action) + ("+" if e.pressed else "-"))

var old: Dictionary
var saved: Dictionary
var room: PadRoom
var ui: UiRoot

func _start() -> void:
	await tree.process_frame
	old = Settings.values
	saved = Settings._saved
	Settings.path = "user://pad-test-%s.json" % OS.get_process_id()
	var f := FileAccess.open(Settings.path, FileAccess.WRITE)
	f.store_string('{"keybinds":{"jump":["key:K"]},"sens":1.3}')
	f.close()
	Settings.read_file()
	room = PadRoom.new()
	room.state = "game"
	tree.root.add_child(room)
	ui = UiRoot.new()
	ui.app = room
	room.add_child(ui)

func _end() -> void:
	ui.controls._clear()
	Controls.using_pad = false
	Controls.device = -1
	room.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Settings.path = Settings.PATH
	Settings.values = old
	Settings._saved = saved
	Controls.install()

func test_old_file_saved_bindings_and_reset() -> void:
	await _start()
	eq(Controls.bindings("jump"), ["key:K"], "old custom key")
	eq(Controls.bindings("jump", true), ["a"], "pad gets its default")
	ok(Controls.rebind("jump", ["rt"], true).has("fire"), "trigger conflict")
	Controls.rebind("jump", ["rs"], true)
	Settings.put("pad_left", 0.23)
	Settings.read_file()
	eq(Controls.bindings("jump", true), ["rs"], "reload custom click")
	eq(Controls.bindings("jump"), ["key:K"], "still K")
	near(Settings.value("pad_left"), 0.23, 0.001, "reload setting")
	Pad.button(JOY_BUTTON_RIGHT_STICK, true)
	ok(Controls.down("jump"), "click presses jump")
	Pad.button(JOY_BUTTON_RIGHT_STICK, false)
	Controls.reset("", true)
	eq(Controls.bindings("jump", true), ["a"], "pad reset")
	eq(Controls.bindings("jump"), ["key:K"], "keyboard untouched")
	Controls.rebind("magic", ["rb"], true)
	eq(Controls.label("cast2"), "RB+LB", "swapping the modifier leaves the pair playable")
	eq(Controls.label("grenade"), "LB", "and leaves a free grenade button")
	_end()

func test_sticks_and_device_switch() -> void:
	await _start()
	Pad.axis(JOY_AXIS_LEFT_X, 0.08)
	eq(Controls.device, -1, "drift claims nothing")
	Pad.axis(JOY_AXIS_LEFT_X, 0.58)
	near(Controls.walk().x, 0.5, 0.001, "analogue walk")
	Pad.axis(JOY_AXIS_RIGHT_X, 0.57)
	near(Controls.stick(true).x, pow(0.5, 1.6), 0.001, "look curve")
	near(Controls.turn(true, false).x / Controls.turn(false, false).x, 0.55, 0.001, "aim speed")
	ok(Controls.turn(false, true).x < Controls.turn(false, false).x, "aim help")
	Settings.values.pad_help = false
	eq(Controls.turn(false, true), Controls.turn(false, false), "help off")
	Settings.values.pad_help = true
	Pad.axis(JOY_AXIS_LEFT_Y, 1.0, 1)
	near(Controls.walk().y, 0, 0.001, "second controller ignored")
	var mouse := InputEventMouseMotion.new()
	mouse.screen_relative = Vector2(2, 1)
	mouse.relative = mouse.screen_relative
	Input.parse_input_event(mouse)
	Input.flush_buffered_events()
	ok(Controls.using_pad, "small bump")
	mouse = mouse.duplicate()
	mouse.screen_relative = Vector2(23, 0)
	Input.parse_input_event(mouse)
	Input.flush_buffered_events()
	ok(not Controls.using_pad, "mouse takes over")
	eq(Controls.turn(false, true), Controls.turn(false, false), "no help after mouse")
	Pad.axis(JOY_AXIS_RIGHT_X, 0.02)
	ok(not Controls.using_pad, "drift leaves mouse prompts")
	Pad.axis(JOY_AXIS_RIGHT_Y, 0.65)
	ok(Controls.using_pad, "pad takes over")
	Settings.values.pad_swap = true
	near(Controls.stick(true).y, 0.0, 0.001, "look and walk swapped")
	_end()

func test_radial_and_layouts() -> void:
	var dir := Vector2(0.6, 0.8)
	near(Controls.radial(dir * 0.2, 0.2).length(), 0.0, 0.0001, "inside")
	near(Controls.radial(dir * 0.201, 0.2).length(), 0.00125, 0.0001, "no jump at edge")
	ok(Controls.radial(dir * 1.3, 0.2).is_equal_approx(dir), "diagonal stays round")
	eq(Controls.model("DualSense Wireless Controller"), "playstation", "Sony")
	eq(Controls.model("Nintendo Switch Pro Controller"), "nintendo", "Nintendo")
	eq(Controls.model("Steam Deck"), "deck", "Steam Deck")
	eq(Controls.model("Xbox Series X"), "xbox", "Xbox")

func test_tap_hold_chords_and_toggles() -> void:
	await _start()
	Pad.button(JOY_BUTTON_X, true)
	Pad.button(JOY_BUTTON_X, false)
	eq(room.actions, ["reload+", "reload-"] as Array[String], "tap")
	room.actions.clear()
	Pad.button(JOY_BUTTON_X, true)
	await tree.create_timer(0.3).timeout
	ok(Controls.down("interact"), "hold")
	Pad.button(JOY_BUTTON_X, false)
	eq(room.actions, ["interact+", "interact-"] as Array[String], "no reload")
	room.actions.clear()
	Pad.button(JOY_BUTTON_LEFT_SHOULDER, true)
	for v: float in [0.1, 0.4, 0.7, 1.0, 0.33]:
		Pad.axis(JOY_AXIS_TRIGGER_RIGHT, v)
	ok(Controls.down("cast") and not Controls.down("fire"), "immediate cast")
	Pad.button(JOY_BUTTON_LEFT_SHOULDER, false)
	Pad.axis(JOY_AXIS_TRIGGER_RIGHT, 0.05)
	eq(room.actions, ["cast+", "cast-"] as Array[String], "one release after modifier")
	for state: bool in [true, false]:
		Pad.button(JOY_BUTTON_LEFT_STICK, true)
		Pad.button(JOY_BUTTON_LEFT_STICK, false)
		eq(Controls.down("sprint"), state, "toggle")
	_end()

func test_disconnect() -> void:
	await _start()
	var hud := Hud.new()
	room.add_child(hud)
	room.ctx = MockCtx.make(hud)
	hud.setup(room.ctx)
	ui.ctx = room.ctx
	for solo: bool in [false, true]:
		room.solo = solo
		Pad.axis(JOY_AXIS_LEFT_X, 0.7)
		Pad.axis(JOY_AXIS_TRIGGER_RIGHT, 0.8)
		Input.joy_connection_changed.emit(0, false)
		ok(not Controls.down("fire") and Controls.walk() == Vector2.ZERO, "nothing stuck")
		eq(room.paused, solo, "pause only when alone")
		eq(Controls.device, -1, "other pad can join")
		if not solo:
			ok(not hud.part("HudPrompt")._toasts.is_empty(), "note for co-op")
	_end()

func test_all_default_buttons_and_pairs() -> void:
	await _start()
	# Exercise both edges through Godot, including both possible release orders.
	for action: String in Controls.PAD:
		if action in ["magic", "interact", "reload"] or action.begins_with("card"):
			continue
		var bind: String = Controls.PAD[action][0]
		var key := bind.trim_prefix("m+")
		var pair := key != bind
		if pair:
			Pad.button(JOY_BUTTON_LEFT_SHOULDER, true)
		for on: bool in [true, false]:
			if key in ["lt", "rt"]:
				Pad.axis(JOY_AXIS_TRIGGER_LEFT if key == "lt" else JOY_AXIS_TRIGGER_RIGHT, float(on))
			else:
				Pad.button(Controls.BUTTONS.find(key) as JoyButton, on)
			if on and action == "menu":
				ok(not ui.stack.is_empty() and ui.stack.back() is PauseMenu, "pause opens and clears held buttons")
			elif on:
				ok(Controls.down(action), "press " + action)
		if pair:
			Pad.button(JOY_BUTTON_LEFT_SHOULDER, false)
		if action == "sprint":
			Pad.button(JOY_BUTTON_LEFT_STICK, true)
			Pad.button(JOY_BUTTON_LEFT_STICK, false)
		ok(not Controls.down(action), "release " + action)
	_end()

func test_independent_buttons_and_alternate_binding() -> void:
	await _start()
	Controls.rebind("interact", ["misc"], true)
	Pad.button(JOY_BUTTON_X, true)
	ok(Controls.down("reload") and not Controls.down("interact"), "instant reload on separate buttons")
	Pad.button(JOY_BUTTON_X, false)
	Pad.button(JOY_BUTTON_MISC1, true)
	ok(Controls.down("interact"), "instant use")
	Pad.button(JOY_BUTTON_MISC1, false)
	Controls.rebind("fire", ["rt", "r4"], true)
	Pad.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	Pad.button(JOY_BUTTON_PADDLE1, true)
	Pad.axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	ok(Controls.down("fire"), "second binding still held")
	Pad.button(JOY_BUTTON_PADDLE1, false)
	ok(not Controls.down("fire"), "last release")
	Pad.button(JOY_BUTTON_LEFT_SHOULDER, true)
	Pad.axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	ok(Controls.down("ads"), "turn wall while magic is held")
	Pad.axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	Pad.button(JOY_BUTTON_LEFT_SHOULDER, false)
	_end()
