class_name HudVitals
extends HudPart
## Bottom centre, the glance spot: health, five mana drops, Blip on the left. The spells on the right: hud_spells.gd. Timed effects queue up above.

const TIMED: Array[String] = ["insta", "double", "zoomies", "time", "firesale", "gum"]
var _hp: Meter
var _mana: float = -1.0
var _meters := Vector2i(-1, -1)
var _free := false
var _extra := false
var _timed: Array = []
var _full: Dictionary = {}

func setup() -> void:
	anchor(Control.PRESET_CENTER_BOTTOM, Vector2(0, 14), Vector2(700, 190))
	_hp = Meter.make(Color("#ff6f7d"), Vector2(330, 28), "hp", true)
	_hp.position = Vector2(190, 118)
	_hp.size = Vector2(330, 28)
	add_child(_hp)

func tick(_dt: float) -> void:
	var m: Dictionary = ctx.me
	var hp: float = float(m.get("hp", 0))
	var top: float = maxf(1.0, float(m.get("maxHp", 100)))
	_hp.put(hp / top, str(int(hp)))
	_hp.paint(Pal.RED if hp / top < 0.35 else Color("#ff6f7d"))
	var mana: float = float(ctx.player.mana) / maxf(1.0, float(ctx.player.max_mana)) if ctx.player else 1.0
	var meters := Vector2i(roundi(mana * 100), roundi(cooldown("blip") * 100))
	var free_cast := no_cost()
	var extra: bool = ctx.abilities is SpellCasting and (ctx.abilities.blip.can_return() or ctx.abilities.book.spares(ctx.stats, "blip") > 0)
	if meters != _meters or free_cast != _free or extra != _extra:
		_extra = extra
		_meters = meters
		_free = free_cast
		_mana = mana
		queue_redraw()

func no_cost() -> bool:
	return hud.left((ctx.G.get("fx", {}) as Dictionary).get("zoomies", 0.0)) > 0.0

## Seconds left. ctx.abilities.cds = {spell: seconds}
func cooldown(id: String) -> float:
	var cds: Variant = ctx.abilities.get("cds") if ctx.abilities else null
	return float((cds as Dictionary).get(id, 0.0)) if cds is Dictionary else 0.0

func slow() -> void:
	var out: Array = []
	var fx: Dictionary = ctx.G.get("fx", {})
	for id: String in TIMED:
		var s: float = hud.left(ctx.me.get("gum", 0.0) if id == "gum" else fx.get(id, fx.get("firesale", 0.0) if id == "firesale" else 0.0))
		if s > 0.05:
			_full[id] = maxf(s, float(_full.get(id, 0.0)))
			out.append([id, ceili(s), snappedf(s / float(_full[id]), 0.01)])
		else:
			_full.erase(id)
	for d: Array in ctx.me.get("drinks", []): # what I had at the bar; -1 = until the round ends
		var whole: float = float(Data.row("drinks", str(d[0])).get("secs", 0.0))
		if float(d[1]) < 0.0:
			out.append([str(d[0]), -1, 1.0, "drinks"])
		elif hud.left(d[1]) > 0.05:
			out.append([str(d[0]), ceili(hud.left(d[1])), snappedf(hud.left(d[1]) / maxf(whole, 1.0), 0.01), "drinks"])
	if out != _timed:
		_timed = out
		queue_redraw()

func _draw() -> void:
	var ci: RID = get_canvas_item()
	var f: bool = no_cost()
	# mana: five drops, each a fifth
	for i: int in 5:
		var c := Vector2(212 + i * 62, 164)
		var k: float = clampf(_mana * 5.0 - i, 0.0, 1.0) if not f else 1.0
		var pill: PackedVector2Array = Sketch.rect(Rect2(c - Vector2(26, 9), Vector2(54, 18)), i + 2, 8, 1)
		Sketch.shape(ci, pill, Color("#38305f"), 3.5, Vector2(2, 3), 0.0, Pal.INK, false)
		if k > 0.02:
			Sketch.fill(ci, Sketch.rect(Rect2(c - Vector2(24, 7), Vector2(50 * k, 14)), i + 2, 6, 0), Pal.MAGIC if not f else Pal.GOLD, true)
			draw_rect(Rect2(c - Vector2(20, 5), Vector2(maxf(0.0, 42 * k), 2.5)), Color(1, 1, 1, 0.5))
		Sketch.line(ci, pill, Pal.INK, 3.0)
	var blip: Dictionary = (Data.row("blip", "base"))
	_ability(self, Vector2(122, 134), "blip", "blip", 0.0 if _extra else cooldown("blip"), AbilityRules.cooldown(ctx.stats, "blip"), _extra or f or _pays("blip", float(blip.get("mana", 22))), Pal.SCHOOL["blip"])
	var x: float = 350 - (_timed.size() - 1) * 78
	for t: Array in _timed:
		_timer(ci, Vector2(x, 78), t)
		x += 156

## on = the part whose picture it goes into: HudSpells draws its buttons with this too.
func _ability(on: HudPart, c: Vector2, pic: String, action: String, cd: float, cd_full: float, afford: bool, tone: Color) -> void:
	var ci: RID = on.get_canvas_item()
	var r: float = 40.0
	var pts: PackedVector2Array = Sketch.circle(c, r, pic.length() + 2, 0.035, 26)
	Sketch.shape(ci, pts, tone if afford else Color("#6b6390"), 3.5, Vector2(3, 5))
	on.icon(pic, c, 66, Color.WHITE if afford else Color(0.62, 0.6, 0.75))
	if cd > 0.05:
		var k: float = clampf(cd / maxf(cd_full, 0.1), 0.0, 1.0)
		var pie := PackedVector2Array([c])
		for i: int in 25:
			pie.append(c + Vector2.from_angle(-PI / 2 + TAU * (1.0 - k) + TAU * k * i / 24.0) * r)
		Sketch.fill(ci, pie, Color(Pal.NIGHT_DEEP, 0.78))
		if cd_full >= 1.0:
			on.ink_text(c + Vector2(0, 12), str(ceili(cd)), 36, Pal.PAPER_LIGHT, 1)
		Sketch.line(ci, pts, Pal.INK, 3.5)
	key_cap(ci, c, action)
	if not afford:
		on.icon("mana_drop", c + Vector2(28, -28), 30)

func key_cap(ci: RID, c: Vector2, action: String, size_: float = 1.0) -> void:
	var key: String = KeyCap.label_for(action)
	var w: float = maxf(30, Sketch.width(UiTheme.display, key, 21) + 14) * lerpf(size_, 1.0, 0.6)
	KeyCap.draw_cap(ci, Rect2(c.x - w * 0.5, c.y + 24, w, 29 * lerpf(size_, 1.0, 0.6)), key)

func _timer(ci: RID, c: Vector2, t: Array) -> void:
	var row: Dictionary = Data.row(t[3] if t.size() > 3 else "powerups", t[0])
	var end: bool = t[1] >= 0 and t[1] <= 5
	var r := Rect2(c - Vector2(70, 21), Vector2(140, 42))
	Sketch.shape(ci, Sketch.rect(r, hash(t[0]) % 60, 9, 2), Pal.PAPER_LIGHT, 3.0, Vector2(3, 5))
	Sketch.fill(ci, Sketch.rect(Rect2(r.position + Vector2(4, 32), Vector2(132 * float(t[2]), 7)), 2, 2, 0), Pal.RED if end else Color(str(row.get("color", "#ffc63f"))))
	icon(str(row["icon"]) if t.size() > 3 else str(t[0]), r.position + Vector2(12, 19), 52)
	if t[1] < 0:
		icon("moon", Vector2(r.position.x + 92, c.y - 2), 34)
	else:
		Sketch.text(ci, UiTheme.display, Vector2(r.position.x + 74, c.y + 9), str(t[1]), 34, Pal.RED_DARK if end else Pal.INK, 0, 1)
	var nm: String = str(row.get("name", t[0])).capitalize() if t.size() < 4 else str(row.get("name", t[0]))
	ink_text(c + Vector2(8, -26), nm, 19, Pal.PAPER_LIGHT, 1, null, 6)

## Is there mana for it, at my own price and out of my own pool?
func _pays(id: String, base: float) -> bool:
	if ctx.player == null or ctx.stats == null:
		return _mana * 100.0 >= base
	return float(ctx.player.mana) >= AbilityRules.mana_cost(ctx.stats, id, false, false)
