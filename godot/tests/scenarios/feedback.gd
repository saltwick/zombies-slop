extends Scenario
## Takes a feedback note the way a person does: F6, draw with the mouse, type, Enter. tools/feedback_check.sh runs it against a small local server.
## The server's answer decides what the message says; --mark=box|arrow|circle|pen.

const Feedback := preload("res://ui/dev/dev_feedback.gd")

func options() -> Dictionary:
	return {"map": Args.text("map", "resort"), "seed": 5}

func run(_c: Ctx) -> void:
	await wait(2.0)
	var host: CanvasLayer = get_tree().root.get_node("DevHost")
	tp(Vector3(43, 0.0, 36.5))
	look_at(Vector3(33, 4.6, 24))
	await wait(0.5)
	var before: int = Feedback.notes().size()
	var stood: Vector3 = ctx.player.pos
	_start_clock()
	key(KEY_F6)
	check(await until(func() -> bool: return host.noting != null, 3.0), "F6 opens it")
	await RenderingServer.frame_post_draw
	_stop_clock("F6")
	print("[scenario] resolution ", host.noting.shot.get_size())
	await wait(0.4)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the mouse is free")
	check(App.paused, "alone: the time stands still")
	var pic: Control = host.noting.canvas
	var r := Rect2(pic.global_position + pic.area().position, pic.area().size)
	for t: Array in [["circle", Vector2(0.42, 0.40), Vector2(0.58, 0.60)], ["arrow", Vector2(0.75, 0.80), Vector2(0.60, 0.58)]]:
		pic.tool = t[0]
		await drag(r.position + r.size * t[1], r.position + r.size * t[2])
	check(pic.marks.size() == 2, "two marks drawn, got %d" % pic.marks.size())
	host.noting.words.grab_focus()
	for ch: String in "this railing is looking weird":
		var k := InputEventKey.new()
		k.unicode = ch.unicode_at(0)
		k.keycode = OS.find_keycode_from_string(ch.to_upper()) if ch != " " else KEY_SPACE
		k.physical_keycode = k.keycode
		k.pressed = true
		Input.parse_input_event(k)
		await frames(1)
		k = k.duplicate()
		k.pressed = false
		Input.parse_input_event(k)
	await wait(0.2)
	check(host.noting.words.text == "this railing is looking weird", "typed: " + host.noting.words.text)
	check(ctx.player.pos.distance_to(stood) < 0.05, "typing does not walk")
	await shot("screen")
	await frames(3)
	_start_clock()
	key(KEY_ENTER)
	Input.flush_buffered_events()
	check(host.noting == null, "Enter closes it in the input frame")
	await RenderingServer.frame_post_draw
	_stop_clock("Enter")
	check(await until(func() -> bool: return host._said.text != "" and host.outbox._jobs.is_empty(), 15.0), "the worker finished")
	await shot("after")
	check(Feedback.notes().size() == before + 1, "one more note")
	var n: Dictionary = Feedback.notes()[0]
	check(bool(n["sent"]) == Args.has("arrives"), "sent: %s, message: %s" % [n["sent"], host._said.text])
	check(str(n["marks"][0]["behind"].get("room", "")) != "", "knows what is behind the circle: %s" % n["marks"][0]["behind"])
	check(not App.paused, "the time runs again")
	check(not ctx.hud.pause_open, "back in the game")
	print("[scenario] note ", n["path"])
	host.open("feedback")
	await wait(0.3)
	host.window.select(n["path"])
	await wait(0.3)
	await shot("page")
	host.window.select("new")
	await wait(0.3)
	await shot("page_connect")
	host.open("look")
	await wait(0.5)
	await shot("page_look")
	host.close()

func key(code: Key) -> void:
	for down: bool in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = down
		Input.parse_input_event(k)

func drag(a: Vector2, b: Vector2) -> void:
	var xf: Transform2D = get_viewport().get_screen_transform()
	for i: int in 8:
		var e: InputEventMouse = InputEventMouseMotion.new() if i in range(1, 7) else InputEventMouseButton.new()
		e.position = xf * a.lerp(b, clampf((i - 1) / 5.0, 0.0, 1.0))
		e.global_position = e.position
		if e is InputEventMouseButton:
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = i == 0
		else:
			e.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(e)
		await frames(2)

var _start: int
var _last: int
var _worst: int
var _draws: int

func _start_clock() -> void:
	_start = Time.get_ticks_usec()
	_last = _start
	_worst = 0
	_draws = 0
	RenderingServer.frame_post_draw.connect(_frame)

func _frame() -> void:
	var now: int = Time.get_ticks_usec()
	_worst = maxi(_worst, now - _last)
	_last = now
	_draws += 1

func _stop_clock(label: String) -> void:
	RenderingServer.frame_post_draw.disconnect(_frame)
	print("[scenario] %s to drawn %.2f ms, longest %.2f ms, %d draws" % [label, (_last - _start) / 1000.0, _worst / 1000.0, _draws])
