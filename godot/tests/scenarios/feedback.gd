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
	key(KEY_F6)
	check(await until(func() -> bool: return host.noting != null, 3.0), "F6 opens it")
	await wait(0.4)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the mouse is free")
	check(bool((ctx.G.get("dev", {}) as Dictionary).get("freeze", false)), "alone: the zombies stand still")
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
	key(KEY_ENTER)
	check(await until(func() -> bool: return host.noting == null, 6.0), "Enter closes it")
	await wait(0.8)
	await shot("after")
	check(Feedback.notes().size() == before + 1, "one more note")
	var n: Dictionary = Feedback.notes()[0]
	check(bool(n["sent"]) == Args.has("arrives"), "sent: %s, message: %s" % [n["sent"], host._said.text])
	check(str(n["marks"][0]["behind"].get("room", "")) != "", "knows what is behind the circle: %s" % n["marks"][0]["behind"])
	check(not bool((ctx.G.get("dev", {}) as Dictionary).get("freeze", false)), "the zombies move again")
	check(not ctx.hud.pause_open, "back in the game")
	print("[scenario] note ", n["dir"])
	host.open("feedback")
	await wait(0.3)
	host.window.select(n["dir"])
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
