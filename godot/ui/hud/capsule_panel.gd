class_name CapsulePanel
extends Control
## Opening a crate: a gumball machine of capsules on the right rattles, drops one, the capsule cracks open. The strip the server sent only fills the dome (so the odds are visible), its win index is what drops out.

const RUMBLE := 0.52
const DROP := 0.7
var hud: Hud
var _t: float = -1.0
var _secs: float = 5.0
var _balls: Array[String] = []      # rarities in the dome
var _win: Array = ["knife", "bowie"]
var _rare: String = "grey"
var _dupe: bool = false
var _refund: int = 0
var _crate: String = "knife"
var _tick_n: int = 0
var _landed: bool = false

func start(h: Hud) -> void:
	hud = h
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	offset_left = -430
	offset_right = -50
	offset_top = -196
	offset_bottom = 304
	scale = Vector2(0.8, 0.8)
	pivot_offset = Vector2(380, 0)
	visible = false
	hud.ctx.on("case", _on_case)
	hud.ctx.on("unbox", _on_unbox)

static func rarity(it: Array) -> String:
	return str(UiData.row("knife" if str(it[0]).begins_with("kni") else "glove", str(it[1])).get("rarity", "grey"))

func _on_case(e: Dictionary) -> void:
	if int(e.get("pid", -2)) != hud.ctx.my_id:
		return
	var strip: Array = e.get("strip", [])
	_crate = str(e.get("crate", "knife"))
	_secs = float(Data.row("crates", _crate).get("rollTime", 5.0))
	_balls.clear()
	for i: int in mini(26, strip.size()):
		_balls.append(rarity(strip[i]))
	var w: int = int(e.get("win", 0))
	_win = strip[w] if w < strip.size() else ["knife", "bowie"]
	_rare = rarity(_win)
	_dupe = false
	_landed = false
	_t = 0.0
	visible = true

func _on_unbox(e: Dictionary) -> void:
	if int(e.get("pid", -2)) == hud.ctx.my_id:
		_win = e.get("item", _win)
		_rare = rarity(_win)
		_dupe = bool(e.get("dupe", false))
		_refund = int(e.get("refund", 0))
		_t = maxf(_t, _secs)

func tick(dt: float) -> void:
	if not visible:
		return
	_t += dt
	var k: float = _t / _secs
	if k < RUMBLE and int(_t * 9.0) != _tick_n:
		_tick_n = int(_t * 9.0)
		Ui.sound("capsule_rattle")
	if k >= DROP and not _landed:
		_landed = true
		Ui.sound("capsule_drop")
	if _t > _secs + 3.4:
		visible = false
	queue_redraw()

func _draw() -> void:
	var ci: RID = get_canvas_item()
	var k: float = _t / _secs
	var c := Vector2(size.x * 0.5, 190)
	var shake: float = 0.0
	if k < RUMBLE and Ui.motion():
		shake = sin(_t * 46.0) * 5.0 * (0.35 + k / RUMBLE)
	var out: float = clampf((_t - _secs - 2.9) * 2.5, 0.0, 1.0)
	modulate.a = 1.0 - out
	draw_set_transform(Vector2(shake, 0), shake * 0.004)
	# body
	var body := Rect2(c.x - 118, 296, 236, 176)
	Sketch.shape(ci, Sketch.rect(body, 4, 12, 3), Pal.RED, 4.5, Vector2(7, 10))
	Sketch.shape(ci, Sketch.rect(Rect2(c.x - 138, 462, 276, 30), 6, 7, 3), Pal.RED_DARK, 4.5, Vector2(6, 8))
	Sketch.shape(ci, Sketch.rect(Rect2(c.x - 134, 286, 268, 26), 5, 7, 3), Pal.RED_DARK, 4.0, Vector2(2, 4))
	Sketch.shape(ci, Sketch.rect(Rect2(c.x - 42, 396, 84, 62), 9, 12, 2), Pal.NIGHT_DEEP, 4.0, Vector2.ZERO)
	# dome with capsules
	Sketch.shape(ci, Sketch.circle(c, 136, 5, 0.02, 34), Color("#bfeaf2"), 4.5, Vector2(6, 9))
	var n: int = _balls.size()
	for i: int in n:
		var ring: int = 0 if i < 9 else (1 if i < 17 else 2)
		var in_ring: int = i - [0, 9, 17][ring]
		var hop: float = absf(sin(_t * 13.0 + i * 1.7)) * 16.0 * (1.0 - smoothstep(RUMBLE - 0.1, RUMBLE, k)) if Ui.motion() else 0.0
		var p := Vector2(c.x - [104, 90, 74][ring] + in_ring * [26, 25.7, 24.6][ring], c.y + 84 - ring * 40 - hop - (12 if in_ring % 2 else 0) + absf(in_ring - 4) * -5.0)
		_capsule(ci, p, 19, _balls[i], i * 0.9)
	Sketch.shape(ci, Sketch.turned(Sketch.rect(Rect2(c.x - 92, c.y - 98, 26, 74), 2, 12, 2), 0.5, Vector2(c.x - 80, c.y - 62)), Color(1, 1, 1, 0.55), 0.0, Vector2.ZERO)
	Sketch.shape(ci, Sketch.rect(Rect2(c.x - 58, c.y - 158, 116, 28), 8, 8, 2), Pal.GOLD, 4.0, Vector2(2, 3))
	# crank
	var turn: float = floorf(k / RUMBLE * 6.0) * 0.8 if k < RUMBLE else 4.8
	Sketch.shape(ci, Sketch.circle(Vector2(c.x, 352), 32, 3, 0.03), Pal.GOLD, 4.0, Vector2(2, 4))
	Sketch.shape(ci, Sketch.turned(Sketch.rect(Rect2(c.x - 34, 344, 68, 16), 3, 6, 1), turn, Vector2(c.x, 352)), Pal.PAPER_LIGHT, 3.5, Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
	ink_title(ci, Vector2(c.x, 22), UiData.name_of("crates", _crate))
	# the one that comes out
	if k >= RUMBLE and k < 1.0:
		var f: float = clampf((k - RUMBLE) / (DROP - RUMBLE), 0.0, 1.0)
		var p2 := Vector2(c.x, lerpf(400.0, 452.0, f * f))
		if k > DROP: # hops while it makes up its mind
			p2.y -= absf(sin((k - DROP) * 34.0)) * 26.0 * (1.0 - (k - DROP) / (1.0 - DROP))
		_capsule(ci, p2, 30, _rare, sin(_t * 9.0) * 0.4)
	elif k >= 1.0:
		_reveal(ci, c, minf(1.0, (_t - _secs) * 4.5))

func _capsule(ci: RID, p: Vector2, r: float, rare: String, turn: float) -> void:
	var tone: Color = Pal.LOOT.get(rare, Pal.GREY)
	Sketch.shape(ci, Sketch.circle(p, r, int(r) + 2, 0.03, 18), Pal.PAPER_LIGHT, r * 0.12, Vector2.ZERO, 0.0, Pal.INK, false)
	var half := PackedVector2Array()
	for i: int in 11:
		half.append(p + Vector2.from_angle(turn + PI * i / 10.0) * (r - 1.0))
	Sketch.fill(ci, half, tone)
	draw_line(p + Vector2.from_angle(turn) * r, p - Vector2.from_angle(turn) * r, Pal.INK, r * 0.14, true)

func _reveal(ci: RID, c: Vector2, k: float) -> void:
	var e: float = 1.0 + 0.35 * sin(k * PI)
	var tone: Color = Pal.LOOT.get(_rare, Pal.GREY)
	var m := Vector2(c.x, 300)
	Sketch.shape(ci, Sketch.star(m, 172 * k * e, 116 * k * e, 14, 5, _t * 0.25 if Ui.motion() else 0.0), tone, 4.0, Vector2(6, 9))
	if k < 0.4:
		return
	var is_knife: bool = str(_win[0]).begins_with("kni")
	var kind: String = "knife" if is_knife else "glove"
	draw_texture_rect(UiIcon.tex("knife" if is_knife else "gloves"), Rect2(m - Vector2(78, 108), Vector2(156, 156)), false)
	var nm: String = UiData.name_of(kind, str(_win[1]))
	var fs: int = 38
	while fs > 20 and Sketch.width(UiTheme.display, nm, fs) > 300:
		fs -= 2
	var r := Rect2(c.x - 178, 350, 356, 118)
	Sketch.shape(ci, Sketch.turned(Sketch.rect(r, 6, 10, 3), -0.015, r.get_center()), Pal.PAPER_LIGHT, 4.0, Vector2(5, 8))
	Sketch.text(ci, UiTheme.display, Vector2(c.x, 392), nm, fs, Pal.INK, 0, 1)
	var pips: int = Pal.LOOT.keys().find(_rare) + 1
	for i: int in 5:
		Sketch.shape(ci, Sketch.star(Vector2(c.x - 48 + i * 24, 412), 11, 5, 5, i), tone if i < pips else Pal.PAPER_DARK, 2.5, Vector2.ZERO)
	var note: String = Data.text("capsule_dupe", {"n": Ui.num(_refund)}) if _dupe else UiData.desc_of(kind, str(_win[1]))
	fs = 18
	while fs > 13 and Sketch.width(UiTheme.bold, note, fs) > 336:
		fs -= 1
	Sketch.text(ci, UiTheme.bold, Vector2(c.x, 450), note, fs, Pal.INK, 0, 1)

func ink_title(ci: RID, at: Vector2, s: String) -> void:
	Sketch.text(ci, UiTheme.display, at, s, 32, Pal.PAPER_LIGHT, 9, 1)
