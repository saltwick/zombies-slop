class_name TierBadge
extends Control
## Weapon tier: its own shape (circle, triangle, diamond, pentagon, star, banana), its colour and, when there is room, its name.

var tier: String = "common"
var px: float = 30.0
var named: bool = true

static func make(id: String, size_px: float = 30.0, with_name: bool = true) -> TierBadge:
	var b := TierBadge.new()
	b.px = size_px
	b.named = with_name
	b.put(id)
	return b

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

static func id_of(v: Variant) -> String: # rows carry an index or an id
	return E.TIERS[clampi(int(v), 0, E.TIERS.size() - 1)] if v is int or v is float else str(v)

static func title(id: String) -> String:
	return str(Data.row("tiers", id).get("name", id.capitalize()))

func put(v: Variant) -> void:
	tier = id_of(v)
	var w: float = px
	if named:
		w += Sketch.width(UiTheme.display, title(tier), int(px * 0.72)) + px * 0.45
	custom_minimum_size = Vector2(w, px)
	queue_redraw()

func _draw() -> void:
	draw_at(self, Vector2.ZERO, tier, px, named)

static func draw_at(on: CanvasItem, at: Vector2, id: String, h: float, with_name: bool) -> void:
	var ci: RID = on.get_canvas_item()
	if with_name:
		var s: String = title(id)
		var fs: int = int(h * 0.72)
		var w: float = Sketch.width(UiTheme.display, s, fs)
		var r := Rect2(at + Vector2(h * 0.5, h * 0.09), Vector2(w + h * 0.85, h * 0.84))
		Sketch.shape(ci, Sketch.rect(r, 6, 6.0, 1.5), Pal.tier(id), 2.5, Vector2(2, 3))
		Sketch.text(ci, UiTheme.display, at + Vector2(h * 1.08, h * 0.5 + fs * 0.35), s, fs, Pal.INK if id != "epic" and id != "rare" else Pal.PAPER_LIGHT)
	on.draw_texture_rect(UiIcon.tex("tier_" + id), Rect2(at - Vector2(h, h) * 0.12, Vector2(h, h) * 1.24), false)
