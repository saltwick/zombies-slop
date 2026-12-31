extends RefCounted
## Raw events from one virtual controller. Only Godot delivers them to the game.
static func button(index: JoyButton, on: bool, id: int = 0) -> void:
	var e := InputEventJoypadButton.new()
	e.device = id
	e.button_index = index
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()

static func axis(index: JoyAxis, value: float, id: int = 0) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = id
	e.axis = index
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()
