class_name StickerButton
extends Button
## Every button in the game. Sits a little crooked, straightens and grows when you point at it or focus it, thumps when pressed.

var rest_tilt: float = 0.0
var _tw: Tween
var _lift: float = 0.0

## kind: "" Go Big Danger Teal Night Choice
static func make(text: String, action: Callable = Callable(), kind: String = "", icon_id: String = "", tilt: float = 0.0) -> StickerButton:
	var b := StickerButton.new()
	b.text = text
	b.theme_type_variation = kind + "Button" if kind != "" else ""
	if icon_id != "":
		b.icon = UiIcon.tex(icon_id)
	b.rest_tilt = tilt
	if action.is_valid():
		b.pressed.connect(action)
	return b

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	offset_transform_enabled = true
	offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	mouse_entered.connect(_hot)
	mouse_exited.connect(_cold)
	focus_entered.connect(_hot)
	focus_exited.connect(_cold)
	button_down.connect(_down)
	button_up.connect(_hot)

func _ready() -> void:
	offset_transform_rotation = deg_to_rad(rest_tilt)

func _hot() -> void:
	if disabled:
		return
	if not button_pressed or toggle_mode:
		Ui.sound("ui_hover")
	_go(Vector2(1.045, 1.045), -rest_tilt * 0.6 - 0.6, 0.16)

func _cold() -> void:
	if has_focus() or is_hovered():
		return
	_go(Vector2.ONE, rest_tilt, 0.14)

func _down() -> void:
	Ui.sound("ui_click")
	_go(Vector2(0.96, 0.94), rest_tilt, 0.05)

func _go(s: Vector2, degrees: float, secs: float) -> void:
	if _tw:
		_tw.kill()
	if not Ui.motion() or not is_inside_tree():
		offset_transform_rotation = deg_to_rad(rest_tilt)
		return
	_tw = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.tween_property(self, "offset_transform_scale", s, secs)
	_tw.tween_property(self, "offset_transform_rotation", deg_to_rad(degrees), secs)
