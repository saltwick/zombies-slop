class_name HudScoreboard
extends HudPart
## Top left: the pool's flip-card scoreboard counts rounds. Below it how many are left and at most two lines of quest.

const FLIP := 0.34
var _shown: int = 0
var _next: int = 0
var _flip: float = 1.0
var _left_text: String = ""
var _q: PackedStringArray = ["", ""]
var _qi: Array = []

func setup() -> void:
	anchor(Control.PRESET_TOP_LEFT, Vector2(26, 20), Vector2(420, 300))

func tick(dt: float) -> void:
	if _flip < 1.0:
		_flip = minf(1.0, _flip + dt / FLIP) if Ui.motion() else 1.0
		if _flip >= 1.0:
			_shown = _next
		queue_redraw()

func slow() -> void:
	var g: Dictionary = ctx.G
	var n: int = int(g.get("round", 0))
	if n != _next:
		_shown = _next
		_next = n
		_flip = 0.0
	var inter: int = ceili(hud.left(g.get("inter", 0.0)))
	var s: String = Data.text("hud_next", {"n": inter}) if inter > 0 else Data.text("hud_left", {"n": int(g.get("left", 0))})
	if int((g.get("quest", {}) as Dictionary).get("step", 0)) == 5:
		s = ""
	var room: bool = not hud.shop.visible and not hud.glow.wants_cursor() # big panels need the space
	var q: PackedStringArray = quest_lines(ctx) if room else PackedStringArray(["", ""])
	var qi: Array = _quests() if room else []
	if s != _left_text or q != _q or qi != _qi:
		_left_text = s
		_q = q
		_qi = qi
		queue_redraw()

## Glow-up quests that are closest to done.
func _quests() -> Array:
	var out: Array = []
	for r: Dictionary in ctx.me.get("quests", []):
		if int(r.get("n", 0)) < int(r.get("need", 1)):
			out.append([str(r["id"]), int(r.get("n", 0)), int(r.get("need", 1))])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) / a[2] > float(b[1]) / b[2])
	return out.slice(0, 1)

## [hint, progress] of the map's main quest.
static func quest_lines(c: Ctx) -> PackedStringArray:
	var q: Dictionary = c.G.get("quest", {})
	var step: int = int(q.get("step", 0))
	var hints: Dictionary = Data.map(str(c.G.get("map", ""))).get("hints", {}) if _hints_of != str(c.G.get("map", "")) else _hints
	_hints_of = str(c.G.get("map", ""))
	_hints = hints
	var key: String = ["power", "runes", "souls", "dials", "portal", "boss", "done"][clampi(step, 0, 6)]
	if step == 0 and c.G.get("power", false):
		return ["", ""]
	var line: String = str(hints.get(key, "")) if hints.has(key) else Ui.tr_or("quest_hint_" + key, "")
	var more: String = ""
	match step:
		1: more = Data.text("quest_n_runes", {"n": int(q.get("placed", 0)), "held": int(q.get("held", 0))})
		3: more = clue_rooms(c, hints)
		4: more = str(hints.get("portalAt", ""))
		5: more = Data.text("quest_n_hearts" if c.G.get("boss") is Dictionary and int(c.G["boss"].get("hearts", 0)) > 0 else "quest_n_dodge")
		2: more = Data.text("quest_n_souls", {"n": int(q.get("souls", 0)), "max": int(q.get("soulsNeed", 0))})
	return [line, more]

## Where the four painted signs hang, in the order of the dials.
static func clue_rooms(c: Ctx, hints: Dictionary) -> String:
	var out: PackedStringArray = []
	for k: Dictionary in (c.grid.quest.get("clues", []) if c.grid else []):
		var room: String = str(k.get("room", ""))
		out.append("%d %s" % [out.size() + 1, (hints.get("clueRooms", {}) as Dictionary).get(room, (c.grid.rooms.get(room, {}) as Dictionary).get("name", room))])
	return ", ".join(out)
static var _hints: Dictionary = {}
static var _hints_of: String = ""

func _draw() -> void:
	var ci: RID = get_canvas_item()
	# board: two hooks, a teal plank, two cards
	var b := Rect2(0, 10, 158, 112)
	draw_line(Vector2(34, -24), Vector2(34, 16), Pal.INK, 5)
	draw_line(Vector2(124, -24), Vector2(124, 16), Pal.INK, 5)
	Sketch.shape(ci, Sketch.turned(Sketch.rect(b, 5, 9, 3), -0.018, b.get_center()), Color("#2a9c93"), 3.5, Vector2(4, 6))
	ink_text(Vector2(79, 35), Data.text("hud_round"), 22, Pal.PAPER_LIGHT, 1, null, 0)
	var a: String = "%02d" % _shown
	var c: String = "%02d" % _next
	for i: int in 2:
		var x: float = 15 + i * 66
		if _flip >= 1.0 or a[-2 + i] == c[-2 + i]:
			_card(ci, x, c.right(2)[i], 0.0, 1.0)
		else: # old card folds down over the new one
			_card(ci, x, c.right(2)[i], 0.0, 1.0)
			var k: float = cos(_flip * PI)
			_card(ci, x, a.right(2)[i] if k > 0 else c.right(2)[i], 0.0, absf(k), k < 0)
	if _left_text != "":
		icon("zombie", Vector2(18, 143), 38)
		ink_text(Vector2(42, 151), _left_text, 24)
	var y: float = 188
	for i: int in _qi.size():
		var r: Dictionary = UiData.row("glow", _qi[i][0])
		icon("glow_quest", Vector2(18, y - 7), 32)
		ink_text(Vector2(42, y), "%s  %d/%d" % [str(r.get("name", _qi[i][0])), _qi[i][1], _qi[i][2]], 21, Pal.PAPER_LIGHT, 0, null, 6)
		y += 32
	if _q[0] != "":
		icon("quest", Vector2(18, y - 5), 32)
		y = _para(ci, _q[0], y, 18, UiTheme.bold, Pal.PAPER_LIGHT)
	if _q[1] != "":
		_para(ci, _q[1], y, 20, UiTheme.display, Pal.GOLD)

## Wrapped text, returns where the next line goes.
func _para(ci: RID, s: String, y: float, px: int, font: Font, c: Color) -> float:
	var tp := TextParagraph.new()
	tp.width = 330
	tp.add_string(s, font, px)
	tp.draw_outline(ci, Vector2(42, y - 21), 7, Pal.INK)
	tp.draw(ci, Vector2(42, y - 21), c)
	return y + tp.get_size().y + 2

func _card(ci: RID, x: float, digit: String, _d: float, k: float, lower: bool = false) -> void:
	var h: float = 68.0 * k
	var r := Rect2(x, 44 + (68.0 if lower else 0.0) - (h if lower else 0.0) + (34 - 34 if lower else 0), 62, maxf(4.0, h))
	Sketch.shape(ci, Sketch.rect(r, int(x), 6, 1.5), Pal.PAPER_LIGHT, 3.0, Vector2(1, 3))
	draw_set_transform(r.get_center(), 0, Vector2(1, k))
	Sketch.text(ci, UiTheme.display, Vector2(0, 24), digit, 68, Pal.INK, 0, 1)
	draw_line(Vector2(-31, 0), Vector2(31, 0), Color(Pal.INK, 0.8), 2.5)
	draw_set_transform(Vector2.ZERO)
	for s: int in 2:
		draw_rect(Rect2(x - 2 + s * 59, 44 + 28, 7, 12), Pal.INK)
