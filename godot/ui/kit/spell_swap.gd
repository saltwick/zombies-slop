class_name SpellSwap
extends VBoxContainer
## Which spell lies on which key. With two places a click on either swaps them, with three one is picked first. In the Esc menu and in the planner.

var ctx: Ctx
var first: Control
var _picked: int = -1
var _sig: Array = []

static func make(c: Ctx) -> SpellSwap:
	var s := SpellSwap.new()
	s.ctx = c
	s.add_theme_constant_override("separation", 10)
	s._build()
	return s

## Is there anything to swap?
static func useful(c: Ctx) -> bool:
	var list: Array = c.me.get("spells", []) if c else []
	return list.size() > 1 and list.any(func(id: Variant) -> bool: return str(id) != "")

func _process(_dt: float) -> void:
	if ctx and _now() != _sig:
		_build()

func _now() -> Array:
	return (ctx.me.get("spells", []) as Array).duplicate()

func _build() -> void:
	_sig = _now()
	var had: int = first.get_index() if first and first.has_focus() else -1
	Ui.clear(self)
	first = null
	if _picked >= _sig.size():
		_picked = -1
	for i: int in _sig.size():
		var id: String = str(_sig[i])
		var b: StickerButton = StickerButton.make(UiData.name_of("spells", id) if id != "" else Data.text("tab_slot_empty"), _pick.bind(i), "Choice", str(Data.row("spells", id).get("icon", id)) if id != "" else "")
		b.name = "slot%d" % i
		b.toggle_mode = true
		b.button_pressed = i == _picked
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 21)
		b.custom_minimum_size.y = 54
		Ui.wide(b)
		if first == null:
			first = b
		add_child(Ui.row([KeyCap.make(SpellInput.KEYS[mini(i, SpellInput.KEYS.size() - 1)], 42), b], 12))
	add_child(Ui.para(Data.text("swap_two" if _sig.size() == 2 else "swap_more"), 0, "Note", 17))
	if had >= 0:
		Ui.focus(first)

func _pick(i: int) -> void:
	var with: int = 1 - i if _sig.size() == 2 else _picked
	if with < 0 or with == i:
		_picked = -1 if with == i else i
		_build.call_deferred()
		return
	_picked = -1
	# the host moves a spell, so the one that is sent first may not be the empty place
	ctx.send({"t": "order", "spells": true, "a": i if str(_sig[i]) != "" else with, "b": with if str(_sig[i]) != "" else i})
	_build.call_deferred()
