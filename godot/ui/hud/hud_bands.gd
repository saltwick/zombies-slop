class_name HudBands
extends HudPart
## Top right: everybody wears a resort wristband. Mine is the big one with my points; gains fly off it. Friends below: name, points, health line, what is wrong.

var _rows: Array = []
var _test: String = ""
var _pops: Array[Dictionary] = []
var _buf: int = 0
var _buf_t: float = 0.0
var _why: String = ""
var _bump: float = 0.0
var _lane: int = 0
var _show_pts: float = -1.0
var _t: float = 0.0

func setup() -> void:
	anchor(Control.PRESET_TOP_RIGHT, Vector2(22, 18), Vector2(460, 470))
	ctx.on("pts", _on_pts)

func _on_pts(e: Dictionary) -> void:
	var n: int = int(e.get("n", 0))
	if int(e.get("pid", -1)) != ctx.my_id or n == 0:
		return
	if _buf != 0 and signi(_buf) != signi(n):
		_flush()
	if _buf == 0:
		_buf_t = 0.07
	_buf += n
	_why = str(e.get("why", ""))

func _flush() -> void:
	if _pops.size() > 5:
		_pops.pop_front()
	_pops.append({"n": _buf, "t": 0.0, "lane": _lane, "big": absi(_buf) >= 100})
	_lane = (_lane + 1) % 4 # one below the other, never on top
	if _buf > 0:
		_bump = 1.0
	_buf = 0

func tick(dt: float) -> void:
	_t += dt
	if _buf != 0:
		_buf_t -= dt
		if _buf_t <= 0.0:
			_flush()
	var want: float = float(ctx.me.get("points", 0))
	if _show_pts < 0.0:
		_show_pts = want
		queue_redraw()
	var moving: bool = not is_equal_approx(_show_pts, want)
	if moving: # the number rolls instead of jumping
		_show_pts = move_toward(_show_pts, want, dt * maxf(400.0, absf(want - _show_pts) * 9.0))
	_bump = maxf(0.0, _bump - dt * 6.0)
	var animating := not _pops.is_empty()
	for i in range(_pops.size() - 1, -1, -1):
		_pops[i].t += dt
		if _pops[i].t >= 1.0:
			_pops.remove_at(i)
	if moving or _bump > 0.0 or animating or _rows.any(func(r: Array) -> bool: return r[4]):
		queue_redraw()

func _marker(g: Dictionary) -> String:
	var modes: PackedStringArray = []
	for row: Dictionary in g.get("players", []):
		if row.get("god", false) and not modes.has("god"):
			modes.append("god")
		if row.get("unlimited", false) and not modes.has("unlimited ammo"):
			modes.append("unlimited ammo")
	var dev: Dictionary = g.get("dev", {})
	if dev.get("calm", false):
		modes.append("no spawns")
	if dev.get("freeze", false):
		modes.append("frozen")
	var scale: float = float(dev.get("slow", 1.0))
	if scale != 1.0:
		modes.append("slow motion")
	return "TEST: " + ", ".join(modes) if not modes.is_empty() else ("TEST" if g.get("tested", false) else "")

func slow() -> void:
	var rows: Array = []
	for p: Dictionary in ctx.G.get("players", []):
		if int(p["id"]) != ctx.my_id:
			rows.append([int(p["id"]), str(p.get("name", "?")), int(p.get("color", 0)), int(p.get("points", 0)), bool(p.get("down", false)) and not bool(p.get("dead", false)), bool(p.get("dead", false)), snappedf(float(p.get("hp", 0)) / maxf(1.0, float(p.get("maxHp", 100))), 0.02), ceili(hud.left(p.get("bleed", 0)))])
	var marker := _marker(ctx.G)
	if marker != _test:
		_test = marker
		# Reserve a line above the whole stack, at the same HUD scale as the bands.
		offset_top = 36 if marker != "" else 18
		queue_redraw()
	if rows != _rows:
		_rows = rows
		queue_redraw()

func _band(r: Rect2, c: Color, seed_: int, tilt: float) -> void:
	var ci: RID = get_canvas_item()
	var pts: PackedVector2Array = Sketch.rect(r, seed_, r.size.y * 0.3, 2)
	pts = Sketch.turned(pts, tilt, r.get_center())
	Sketch.shape(ci, pts, c, 3.2, Vector2(3, 5))
	draw_set_transform_matrix(Transform2D(tilt, r.get_center()) * Transform2D(0, -r.get_center()))
	for i: int in 3: # snap holes
		Sketch.fill(ci, Sketch.circle(Vector2(r.end.x - 13 - i * 12, r.get_center().y), 3.2, i), Color(Pal.INK, 0.55))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if _test != "":
		ink_text(Vector2(size.x, -12), _test, 17, Pal.GOLD, 2, UiTheme.bold)
	var ci: RID = get_canvas_item()
	var mine: Color = Pal.player(int(ctx.me.get("color", 0)))
	var w: float = 268
	var r := Rect2(size.x - w, 4, w, 62)
	_band(r, mine, 3, 0.022)
	var tag := Rect2(r.position.x + 12, 11, 206, 48)
	Sketch.shape(ci, Sketch.turned(Sketch.rect(tag, 8, 6, 2), 0.022, r.get_center()), Pal.PAPER_LIGHT, 2.5, Vector2.ZERO)
	icon("points", Vector2(tag.position.x + 27, 34), 42 + 6 * _bump)
	Sketch.text(ci, UiTheme.display, Vector2(tag.position.x + 54, 50), Ui.num(roundi(_show_pts)), int(42 + 4 * _bump), Pal.INK)
	var y: float = 80
	for q: Array in _rows:
		_friend(ci, q, y)
		y += 47
	for p: Dictionary in _pops:
		var k: float = p["t"]
		var at := Vector2(r.position.x - 14 - 58 * (1.0 - pow(1.0 - k, 3)), 28 + float(p["lane"]) * 31 - 22 * k)
		var n: int = p["n"]
		var c: Color = Pal.GOLD if n > 0 else Pal.RED
		ink_text(at, ("+" if n > 0 else "") + Ui.num(n), 34 if p["big"] else 27, Color(c, clampf((1.0 - k) * 3.0, 0.0, 1.0)), 2)

func _friend(ci: RID, q: Array, y: float) -> void:
	var w: float = 262
	var c: Color = Pal.player(q[2])
	var down: bool = q[4]
	var dead: bool = q[5]
	var r := Rect2(size.x - w, y, w, 38)
	if dead:
		c = c.lerp(Color("#6d6888"), 0.75)
	_band(r, c, int(q[0]) + 10, Sketch._n(int(q[0]), 3) * 0.02)
	var tag := Rect2(r.position.x + 8, y + 5, 208, 28)
	Sketch.shape(ci, Sketch.rect(tag, int(q[0]) + 4, 5, 1), Pal.PAPER_LIGHT if not down else Pal.RED, 2.2, Vector2.ZERO)
	var on: Color = Pal.INK
	var who: String = q[1]
	var fs: int = 19
	while fs > 15 and Sketch.width(UiTheme.bold, who, fs) > 122:
		fs -= 1
	while who.length() > 3 and Sketch.width(UiTheme.bold, who, fs) > 122: # still too long: whole letters and dots
		who = who.trim_suffix("..").left(-1).strip_edges() + ".."
	Sketch.text(ci, UiTheme.bold, Vector2(tag.position.x + 8, y + 25), who, fs, on)
	if down or dead:
		Sketch.text(ci, UiTheme.display, Vector2(tag.end.x - 7, y + 26), Data.text("hud_dead") if dead else "%ds" % q[7], 22, on, 0, 2)
		if down and fmod(_t, 0.9) < 0.62:
			icon("help", Vector2(r.position.x - 18, y + 18), 42)
		elif dead:
			icon("skull", Vector2(r.position.x - 14, y + 18), 32)
	else:
		Sketch.text(ci, UiTheme.display, Vector2(tag.end.x - 7, y + 26), Ui.num(q[3]), 22, on, 0, 2)
		if q[6] < 0.98:
			draw_rect(Rect2(tag.position.x + 3, tag.end.y - 5, (tag.size.x - 6) * float(q[6]), 3.5), Pal.RED)
