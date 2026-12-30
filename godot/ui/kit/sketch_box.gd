class_name SketchBox
extends StyleBox
## The Sketch look as a StyleBox, so every stock control in the theme is cut from the same paper.

enum Cut { RECT, TORN, RIBBON, NONE }

@export var fill: Color = Pal.PAPER
@export var ink: float = 3.0
@export var ink_color: Color = Pal.INK
@export var edge: float = 0.0          ## width of the white sticker edge
@export var shadow: Vector2 = Vector2(3, 4)
@export var corner: float = 9.0
@export var wobble: float = 2.5
@export var tilt: float = 0.0          ## degrees, the paper only, not what lies on it
@export var seed: int = 1
@export var cut: Cut = Cut.RECT
@export var grow: float = 0.0
@export var underline: Color = Color.TRANSPARENT

static func make(p_fill: Color, opts: Dictionary = {}) -> SketchBox:
	var b := SketchBox.new()
	b.fill = p_fill
	var pad: Vector2 = opts.get("pad", Vector2(16, 10))
	for k: String in opts:
		if k != "pad":
			b.set(k, opts[k])
	b.content_margin_left = pad.x
	b.content_margin_right = pad.x
	b.content_margin_top = pad.y
	b.content_margin_bottom = pad.y
	return b

func points(r: Rect2) -> PackedVector2Array:
	var pts: PackedVector2Array
	match cut:
		Cut.TORN: pts = Sketch.torn(r, seed)
		Cut.RIBBON: pts = Sketch.ribbon(r, seed)
		_: pts = Sketch.rect(r, seed, corner, wobble)
	return Sketch.turned(pts, deg_to_rad(tilt), r.get_center()) if tilt != 0.0 else pts

func _draw(ci: RID, r: Rect2) -> void:
	if cut == Cut.NONE or r.size.x < 2.0 or r.size.y < 2.0:
		return
	Sketch.shape(ci, points(r.grow(grow)), fill, ink, shadow, edge, ink_color)
	if underline.a > 0.0:
		Sketch.line(ci, PackedVector2Array([Vector2(r.position.x + 8, r.end.y - 5), Vector2(r.end.x - 9, r.end.y - 6)]), underline, 4.0, false)

func _get_draw_rect(r: Rect2) -> Rect2:
	return r.grow(16.0 + edge + ink)
