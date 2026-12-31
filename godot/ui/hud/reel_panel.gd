class_name ReelPanel
extends Control
## Opening the luggage: cards run past a fixed marker, slow down and stop. The host rolled the item before the first card moved, this only shows it.
## It never asks anything: the item waits in the case itself, F takes it there. Small and high up, so the fight below stays visible. Interface motion off = no running strip, a few cards one after the other instead.

const CARD := Vector2(148, 126)
const GAP := 8.0
const BAND := Vector2(772, 158)            # ends before the quest text on the left
const CALM := 190.0                     # wide enough for one card, motion off
const TOP := 112.0
const UNDER_BOSS := 156.0                # his bar hangs above it then
const REST := 0.35                      # seconds it stands still before the reveal
const FIRST := 3.0                      # card under the marker at the start
const EASE := 3.3                       # higher = longer crawl at the end
const STAY := 3.6
const STEPS := 8                        # cards shown when motion is off

var hud: Hud
var _t: float = 0.0
var _secs: float = 5.0
var _strip: Array = []
var _win: int = 0
var _refund: int = 0
var _stop: float = 0.0
var _pos: float = FIRST
var _card: int = -1
var _left: bool = false                 # nobody took it in time
var _top: float = TOP
var _size: Vector2 = BAND
var _band := Control.new()
var _mark := Control.new()

func start(h: Hud) -> void:
	hud = h
	Ui.full(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	for c: Control in [_band, _mark]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.set_anchors_preset(Control.PRESET_CENTER_TOP)
		c.offset_left = -BAND.x * 0.5
		c.offset_right = BAND.x * 0.5
		c.offset_top = TOP
		c.offset_bottom = TOP + BAND.y
		add_child(c)
	_band.clip_contents = true
	_band.draw.connect(_draw_band)
	_mark.draw.connect(_draw_mark)
	hud.ctx.on("case", _on_case)
	hud.ctx.on("unbox", func(e: Dictionary) -> void: _end(e, false))
	hud.ctx.on("case_got", _on_got)

## Gold for the two rare kinds, the tier's colour for guns.
static func tone(it: Array) -> Color:
	return Pal.tier(TierBadge.id_of(it[2])) if it[0] == "gun" else Pal.GOLD

static func _name(it: Array) -> String:
	return UiData.gun_name({"id": it[1], "tier": int(it[2])}) if it[0] == "gun" else UiData.name_of(kind_of(it), it[1])

static func kind_of(it: Array) -> String:
	return {"gun": "weapon", "knife": "knife", "gloves": "glove"}[it[0]]

static func picture(it: Array) -> Texture2D:
	return UiIcon.gun(it[1]) if it[0] == "gun" else UiIcon.tex("%s_%s" % [kind_of(it), it[1]])

func _on_case(e: Dictionary) -> void:
	if int(e.get("pid", -2)) != hud.ctx.my_id:
		return
	_strip = e["strip"]
	_win = int(e["win"])
	_stop = float(e["stop"])
	_secs = float(e["secs"])
	_t = float(e.get("gone", 0.0))
	_left = false
	_card = -1
	visible = true
	_step()

## The case says so. My own clock may be a little ahead or behind.
func _end(e: Dictionary, left: bool) -> void:
	if int(e.get("pid", -2)) != hud.ctx.my_id or _strip.is_empty():
		return
	if left or _t < _secs:
		_t = _secs
	_left = left
	visible = true

func _on_got(e: Dictionary) -> void:
	if int(e.get("pid", -2)) != hud.ctx.my_id:
		return
	if str(e["how"]) == "left":
		_end(e, true)
		_refund = int(e["refund"])
	elif visible: # it is in my hands: out of the way
		_t = maxf(_t, _secs + STAY - 0.4)

func tick(dt: float) -> void:
	if not visible:
		return
	_t += dt
	_top = TOP if hud.ctx.G.get("boss") == null else UNDER_BOSS
	_size.x = BAND.x if Ui.motion() else CALM
	for c: Control in [_band, _mark]:
		c.position = Vector2((size.x - _size.x) * 0.5, _top)
		c.size = _size
	_step()
	if _t > _secs + STAY:
		visible = false
	_band.visible = _t < _secs
	_mark.visible = _band.visible
	_band.queue_redraw()
	_mark.queue_redraw()
	queue_redraw()

func _step() -> void:
	var u: float = clampf(_t / (_secs - REST), 0.0, 1.0)
	var at: int
	if Ui.motion():
		_pos = lerpf(FIRST, float(_win) + _stop, 1.0 - pow(1.0 - u, EASE))
		at = roundi(_pos)
	else:
		at = _win - (STEPS - 1) + mini(STEPS - 1, int(u * STEPS))
		_pos = at
	if at != _card:
		if _card >= 0 and _t < _secs:
			Ui.sound("reel_tick")
		_card = at

func _draw_band() -> void:
	var ci: RID = _band.get_canvas_item()
	Sketch.fill(ci, Sketch.rect(Rect2(Vector2.ZERO, _size), 3, 4, 0), Color(Pal.NIGHT_DEEP, 0.9))
	var mid := Vector2(_size.x * 0.5, _size.y * 0.5)
	if not Ui.motion():
		_draw_card(ci, _strip[clampi(_card, 0, _strip.size() - 1)], mid, _card)
		return
	var most: int = int(_size.x / (CARD.x + GAP) * 0.5) + 2
	for i: int in range(maxi(0, _card - most), mini(_strip.size(), _card + most + 1)):
		_draw_card(ci, _strip[i], mid + Vector2((float(i) - _pos) * (CARD.x + GAP), 0), i)

func _draw_card(ci: RID, it: Array, mid: Vector2, seed_: int) -> void:
	var r := Rect2(mid - CARD * 0.5, CARD)
	var c: Color = tone(it)
	var gun: bool = it[0] == "gun"
	Sketch.shape(ci, Sketch.rect(r, seed_ % 7 + 1, 8, 2), Pal.PAPER_LIGHT if gun else Color("#ffe9a8"), 3.0, Vector2.ZERO)
	Sketch.fill(ci, Sketch.rect(Rect2(r.position + Vector2(3, CARD.y - 34), Vector2(CARD.x - 6, 31)), 2, 5, 0), c)
	_band.draw_texture_rect(picture(it), Rect2(mid.x - 44, r.position.y + 3, 88, 88), false)
	var s: String = _name(it)
	var fs: int = 17
	while fs > 11 and Sketch.width(UiTheme.bold, s, fs) > CARD.x - 14:
		fs -= 1
	Sketch.text(ci, UiTheme.bold, Vector2(mid.x, r.end.y - 13), s, fs, Pal.on(c), 0, 1)
	if gun: # the tier has its own shape, so the colour is not the only sign
		_band.draw_texture_rect(UiIcon.tex("tier_" + TierBadge.id_of(it[2])), Rect2(r.position + Vector2(5, 5), Vector2(26, 26)), false)
	else:
		Sketch.shape(ci, Sketch.star(r.position + Vector2(18, 18), 13, 6, 5, 2), Pal.GOLD, 2.5, Vector2.ZERO)

func _draw_mark() -> void:
	var ci: RID = _mark.get_canvas_item()
	var x: float = _size.x * 0.5
	Sketch.line(ci, Sketch.rect(Rect2(Vector2(1, 1), _size - Vector2(2, 2)), 3, 6, 1), Pal.INK, 5.0)
	_mark.draw_line(Vector2(x, 12), Vector2(x, _size.y - 12), Pal.INK, 6.0)
	_mark.draw_line(Vector2(x, 12), Vector2(x, _size.y - 12), Pal.RED, 2.5)
	for k: int in 2:
		var y: float = -4.0 if k == 0 else _size.y + 4.0
		var way: float = 1.0 if k == 0 else -1.0
		Sketch.shape(ci, PackedVector2Array([Vector2(x - 17, y), Vector2(x + 17, y), Vector2(x, y + 24 * way)]), Pal.RED, 3.5, Vector2.ZERO)

# ---- the result ----
func _draw() -> void:
	if _strip.is_empty():
		return
	var ci: RID = get_canvas_item()
	var mid := Vector2(size.x * 0.5, _top)
	if _t < _secs:
		modulate.a = 1.0
		return
	var it: Array = _strip[_win]
	var c: Color = tone(it)
	var t: float = _t - _secs
	modulate.a = clampf((STAY - t) * 2.5, 0.0, 1.0)
	var k: float = minf(1.0, t * 5.0) if Ui.motion() else 1.0
	var pop: float = 1.0 + 0.16 * sin(k * PI)
	# One flat card at the top: the thing itself hangs above the case and is the better picture.
	var r := Rect2(mid.x - 210, _top + 4, 480, 104)
	var m := Vector2(r.position.x - 6, r.get_center().y)
	var flash: float = clampf(1.0 - t * 2.2, 0.0, 1.0) * clampf(float(Settings.value("flashes")), 0.0, 1.0)
	if flash > 0.0:
		Sketch.fill(ci, Sketch.circle(mid + Vector2(0, 56), 190 + t * 260, 1, 0.0, 30), Color(c.lerp(Color.WHITE, 0.5), flash * 0.45))
	if k > 0.5:
		_card_text(ci, r, it)
	Sketch.shape(ci, Sketch.star(m, 96 * k * pop, 70 * k * pop, 14, 5, t * 0.2 if Ui.motion() else 0.0), c, 4.0, Vector2(5, 8))
	if k > 0.5:
		draw_texture_rect(picture(it), Rect2(m - Vector2(62, 66), Vector2(124, 124)), false)

func _card_text(ci: RID, r: Rect2, it: Array) -> void:
	var c: Color = tone(it)
	Sketch.shape(ci, Sketch.turned(Sketch.rect(r, 6, 10, 3), -0.008, r.get_center()), Pal.PAPER_LIGHT, 4.0, Vector2(5, 8))
	var kind: String = kind_of(it)
	var nm: String = _name(it)
	var x: float = r.position.x + 92
	Sketch.text(ci, UiTheme.display, Vector2(x, r.position.y + 43), nm, _fit(UiTheme.display, nm, 34, 246), Pal.INK)
	if it[0] == "gun":
		TierBadge.draw_at(self, Vector2(r.end.x - 138, r.position.y + 14), TierBadge.id_of(it[2]), 32, true)
	else: # a word, so the gold is not the only sign
		var tag := Rect2(r.end.x - 116, r.position.y + 15, 98, 30)
		Sketch.shape(ci, Sketch.rect(tag, 4, 6, 1), c, 3.0, Vector2.ZERO)
		Sketch.text(ci, UiTheme.bold, tag.position + Vector2(49, 22), Data.text("reel_" + str(it[0])), 18, Pal.on(c), 0, 1)
	var lines: PackedStringArray = _split(_note(it, kind))
	for i: int in lines.size():
		Sketch.text(ci, UiTheme.bold, Vector2(x, r.position.y + (76 if lines.size() == 1 else 69 + i * 21)), lines[i], _fit(UiTheme.bold, lines[i], 17, 374), Pal.INK)

func _note(it: Array, kind: String) -> String:
	return Data.text("reel_left", {"n": Ui.num(_refund)}) if _left else UiData.desc_of(kind, it[1])

func _fit(font: Font, s: String, px: int, wide: float) -> int:
	while px > 12 and Sketch.width(font, s, px) > wide:
		px -= 1
	return px

func _split(s: String) -> PackedStringArray:
	if s.length() < 46:
		return [s]
	var at: int = s.find(" ", int(s.length() * 0.5))
	return [s] if at < 0 else [s.left(at), s.substr(at + 1)]
