class_name HudPart
extends Control
## One piece of the HUD. tick() every frame, slow() ten times a second; draw only when something changed.

var hud: Hud
var ctx: Ctx

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func start(h: Hud) -> void:
	hud = h
	ctx = h.ctx
	setup()

func setup() -> void:
	pass

func tick(_dt: float) -> void:
	pass

func slow() -> void:
	pass

func me() -> Dictionary:
	return ctx.me

func anchor(preset: LayoutPreset, at: Vector2, sz: Vector2) -> void:
	set_anchors_preset(preset)
	var right: bool = anchor_left == 1.0
	var mid: bool = anchor_left == 0.5
	var low: bool = anchor_top == 1.0
	offset_left = -at.x - sz.x if right else (at.x - sz.x * 0.5 if mid else at.x)
	offset_right = offset_left + sz.x
	offset_top = -at.y - sz.y if low else (at.y - sz.y * 0.5 if anchor_top == 0.5 else at.y)
	offset_bottom = offset_top + sz.y

func ink_text(at: Vector2, s: String, px: int, c: Color = Pal.PAPER_LIGHT, align: int = 0, font: Font = null, edge: int = -1) -> float:
	return Sketch.text(get_canvas_item(), font if font else UiTheme.display, at, s, px, c, (maxi(6, int(px * 0.26)) if edge < 0 else edge), align)

func icon(id: String, c: Vector2, px: float, tint: Color = Color.WHITE) -> void:
	draw_texture_rect(UiIcon.tex(id), Rect2(c - Vector2(px, px) * 0.5, Vector2(px, px)), false, tint)
