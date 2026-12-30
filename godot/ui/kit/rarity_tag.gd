class_name RarityTag
extends Control
## Mild, Spicy, Unhinged as a small label, with "x2" when it is stacked.

var rare: String = "mild"
var _s: String = ""

static func make(id: String, n: int = 1) -> RarityTag:
	var t := RarityTag.new()
	t.rare = id
	t._s = Data.text("rarity_" + id) + (" x%d" % n if n > 1 else "")
	t.custom_minimum_size = Vector2(Sketch.width(UiTheme.display, t._s, 17) + 18, 24)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = MOUSE_FILTER_IGNORE
	return t

func _draw() -> void:
	Sketch.shape(get_canvas_item(), Sketch.rect(Rect2(0, 1, size.x, 22), _s.length(), 5, 1), Pal.RARITY.get(rare, Pal.TEAL), 2.2, Vector2(1, 2))
	Sketch.text(get_canvas_item(), UiTheme.display, Vector2(size.x * 0.5, 18), _s, 17, Pal.INK, 0, 1)
