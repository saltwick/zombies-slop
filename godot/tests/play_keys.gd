class_name PlayKeys
extends Node
## The autopilot's fingers: real key and mouse events through the player's own bindings, never a call into a game module.

var down: Dictionary[String, bool] = {}
var presses: Dictionary[String, int] = {}
var _again_t: float = 0.0

func _event(action: String, on: bool) -> InputEvent:
	var list: Array = Controls.bindings(action)
	var e: InputEvent = Controls._event(str(list[0])) if not list.is_empty() else null
	if e is InputEventMouseButton:
		e.pressed = on
		e.position = Vector2(get_window().size) * 0.5
		e.global_position = e.position
	elif e is InputEventKey:
		e.pressed = on
		e.keycode = e.physical_keycode # as a keyboard with a US layout sends it
	return e

func put(action: String, on: bool) -> void:
	if down.get(action, false) == on:
		return
	down[action] = on
	if on:
		presses[action] = presses.get(action, 0) + 1
	var e: InputEvent = _event(action, on)
	if e:
		Input.parse_input_event(e)

func tap(action: String, secs: float = 0.06) -> void:
	put(action, true)
	await get_tree().create_timer(secs).timeout
	put(action, false)

func let_go() -> void:
	for a: String in down.keys():
		put(a, false)

## The window losing the focus lets every key go, a person would press again.
func _process(dt: float) -> void:
	_again_t += dt
	if _again_t < 0.25:
		return
	_again_t = 0.0
	for a: String in down:
		if down[a] and not Input.is_action_pressed(a):
			down[a] = false
			put(a, true)

func look(d: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = Vector2(get_window().size) * 0.5
	e.global_position = e.position
	e.relative = d
	e.screen_relative = d
	Input.parse_input_event(e)

## Left click in the middle of a control, where a person would point.
func click(c: Control) -> void:
	var at: Vector2 = c.get_viewport().get_final_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	Input.parse_input_event(m)
	await get_tree().process_frame
	await get_tree().process_frame
	for on: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if on else 0 as MouseButtonMask
		e.pressed = on
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await get_tree().create_timer(0.07).timeout
