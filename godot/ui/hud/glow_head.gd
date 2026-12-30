class_name GlowHead
extends Control
## The shared rarity shout above the cards: rattles through the three, then lands. The bar under it is the time left.

const ORDER: Array[String] = ["mild", "spicy", "unhinged"]
var rarity: String = "mild"
var _roll: float = 0.0
var _pop: float = 0.0
var _left: float = 1.0
var _n: int = 0
var _show: String = "mild"

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func put(r: String, roll: float) -> void:
	rarity = r
	_roll = roll
	_show = r if roll <= 0.0 else "mild"
	_pop = 0.0
	queue_redraw()

func tick(dt: float, left: float, secs: float) -> void:
	if _roll > 0.0:
		_roll -= dt
		var want: String = rarity if _roll <= 0.0 else ORDER[int(_roll * 14.0) % 3]
		if want != _show:
			_show = want
			Ui.sound("ui_tick")
		if _roll <= 0.0:
			_pop = 1.0
			Ui.sound("rarity_" + rarity)
	_pop = maxf(0.0, _pop - dt * 2.4)
	_left = left / maxf(secs, 0.1)
	_n = ceili(left)
	queue_redraw()

func _draw() -> void:
	var ci: RID = get_canvas_item()
	var tone: Color = Pal.RARITY.get(_show, Pal.TEAL)
	var c := Vector2(size.x * 0.5, 50)
	var s: String = Data.text("rarity_" + _show)
	var fs: int = 76
	var w: float = Sketch.width(UiTheme.display, s, fs)
	var k: float = 1.0 + _pop * 0.22
	draw_set_transform(c, -0.025, Vector2(k, k))
	var r := Rect2(-w * 0.5 - 60, -46, w + 120, 90)
	Sketch.shape(ci, Sketch.ribbon(r, 5, 26), tone, 4.5, Vector2(5, 8))
	# pips say the rarity without colour
	for side: int in [-1, 1]:
		for i: int in ORDER.find(_show) + 1:
			Sketch.shape(ci, Sketch.star(Vector2(side * (w * 0.5 + 24), -20 + i * 20 + (2 - ORDER.find(_show)) * 10), 10, 5, 5, i), Pal.PAPER_LIGHT, 2.5, Vector2.ZERO)
	Sketch.text(ci, UiTheme.display, Vector2(0, 26), s, fs, Pal.PAPER_LIGHT, 14, 1)
	draw_set_transform(Vector2.ZERO)
	var bar := Rect2(size.x * 0.5 - 190, 108, 380, 15)
	Sketch.shape(ci, Sketch.rect(bar, 3, 6, 1), Pal.NIGHT, 3.0, Vector2(2, 3))
	if _left > 0.02:
		Sketch.fill(ci, Sketch.rect(Rect2(bar.position + Vector2(3, 3), Vector2((bar.size.x - 6) * clampf(_left, 0, 1), 9)), 4, 4, 0), Pal.GOLD if _n > 5 else Pal.RED)
	Sketch.text(ci, UiTheme.display, Vector2(bar.end.x + 34, 126), str(_n), 34, Pal.PAPER_LIGHT, 9, 1)
	Sketch.text(ci, UiTheme.display, Vector2(bar.position.x - 14, 124), Data.text("glow_pick"), 24, Pal.PAPER_LIGHT, 8, 2)
