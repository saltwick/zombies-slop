class_name HudAim
extends HudPart
## The middle: crosshair that opens with the real spread, hit marks (a skull tick for a kill, a crown of ticks for heads), where pain comes from, hold ring.

const ARROWS := 6
var _gap: float = 6.0
var _alpha: float = 1.0
var _hit: float = 0.0
var _hit_kind: int = 0       # 0 body 1 head 2 kill 3 head kill
var _kill_t: float = 0.0
var _hurt: Array[Dictionary] = []
var _hold: float = -1.0
var _hold_label: String = ""
var _was: int = 0

func setup() -> void:
	ctx.on("dmg", _on_dmg)

func _on_dmg(e: Dictionary) -> void:
	if int(e.get("pid", -1)) != ctx.my_id or not e.get("from") is Vector3:
		return
	if _hurt.size() >= ARROWS:
		_hurt.pop_front()
	_hurt.append({"at": e["from"], "t": 1.1, "amt": float(e.get("amt", 20))})

func hit(head: bool, kill: bool) -> void:
	if not kill and _kill_t > 0.0:
		return
	if kill:
		_kill_t = 0.12
	_hit_kind = int(head) + 2 * int(kill)
	_hit = 0.38 if kill else 0.22
	queue_redraw()

func progress(share: float, label: String) -> void:
	_hold = share
	_hold_label = label
	queue_redraw()

func tick(dt: float) -> void:
	_kill_t -= dt
	var busy: bool = _hit > 0.0 or not _hurt.is_empty()
	_hit = maxf(0.0, _hit - dt)
	for i in range(_hurt.size() - 1, -1, -1):
		_hurt[i].t -= dt
		if _hurt[i].t <= 0.0:
			_hurt.remove_at(i)
	var g: float = _spread_px()
	_gap = lerpf(_gap, g, 1.0 - exp(-dt * 24.0))
	var a: float = 0.0 if _hidden() else 1.0
	_alpha = move_toward(_alpha, a, dt * 9.0)
	var now: int = roundi(_gap * 4.0) * 1000 + roundi(_alpha * 50.0)
	if now != _was or busy:
		_was = now
		queue_redraw()

func _hidden() -> bool:
	var w: Variant = ctx.weapons
	return bool(ctx.me.get("dead", false)) or (w and w.get("ads") != null and float(w.get("ads")) > 0.6) or hud.tab.visible

## Real spread to pixels, so the cross shows where bullets can go.
func _spread_px() -> float:
	var w: Variant = ctx.weapons
	var deg: float = 0.0
	if w and w.has_method("spread_now"):
		deg = float(w.call("spread_now"))
	else:
		var list: Array = ctx.me.get("weapons", [])
		var i: int = int(ctx.me.get("cur", 0))
		var d: Dictionary = Data.row("weapons", str(list[i]["id"])) if i < list.size() else {}
		deg = float(d.get("hip", d.get("spread", 0.01)))
		if ctx.player:
			deg += Vector2(ctx.player.vel.x, ctx.player.vel.z).length() * 0.0016 + (0.0 if ctx.player.on_ground else 0.014)
		if w and w.get("bloom") != null:
			deg *= 1.0 + float(w.get("bloom")) # a share, not an angle
	var fov: float = deg_to_rad(ctx.camera.fov) if ctx.camera else 1.2
	return clampf(4.0 + tan(deg) / tan(fov * 0.5) * size.y * 0.5, 4.0, 90.0)

func _bar(c: Vector2, d: Vector2, from: float, length: float, w: float, col: Color) -> void:
	draw_line(c + d * (from - 1.5), c + d * (from + length + 1.5), Color(Pal.INK, col.a * 0.9), w + 3.6)
	draw_line(c + d * from, c + d * (from + length), col, w)

func _draw() -> void:
	var c: Vector2 = size * 0.5
	var ci: RID = get_canvas_item()
	if _alpha > 0.01:
		var col := Color(Pal.PAPER_LIGHT, _alpha)
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			_bar(c, d, _gap, 9, 3.0, col)
		draw_circle(c, 2.8, Color(Pal.INK, 0.8 * _alpha))
		draw_circle(c, 1.6, col)
	if _hit > 0.0:
		var kill: bool = _hit_kind >= 2
		var head: bool = _hit_kind % 2 == 1
		var k: float = _hit / (0.38 if kill else 0.22)
		var a: float = clampf(k * 2.2, 0.0, 1.0)
		var pop: float = 1.0 + (0.7 if kill else 0.3) * maxf(0.0, k - 0.6) / 0.4
		var tone: Color = Color(Pal.RED if kill else (Pal.GOLD if head else Pal.PAPER_LIGHT), a)
		for i: int in 4:
			_bar(c, Vector2.from_angle(PI / 4 + i * PI / 2), (13.0 if kill else 11.0) * pop, 14.0 if kill else 9.0, 4.5 if kill else 3.2, tone)
		if head:
			for s: int in [-1, 1]:
				_bar(c, Vector2.from_angle(-PI / 2 + s * 0.42), 24 * pop, 7, 3.2, Color(Pal.GOLD, a))
			_bar(c, Vector2.UP, 26 * pop, 9, 3.2, Color(Pal.GOLD, a))
	if ctx.player:
		for h: Dictionary in _hurt:
			var d: Vector3 = (h["at"] as Vector3) - ctx.player.pos
			var ang: float = atan2(d.x, -d.z) + ctx.player.yaw
			var a2: float = clampf(float(h["t"]) * 1.6, 0.0, 1.0)
			var wide: float = clampf(float(h["amt"]) / 60.0, 0.5, 1.3)
			draw_set_transform(c, ang)
			var y: float = -minf(size.y * 0.30, 250.0) + 14.0 * (1.0 - a2)
			Sketch.shape(ci, PackedVector2Array([Vector2(-74 * wide, y + 20), Vector2(-34 * wide, y - 4), Vector2(-13, y - 8), Vector2(0, y - 38), Vector2(13, y - 8), Vector2(34 * wide, y - 4), Vector2(74 * wide, y + 20), Vector2(30 * wide, y + 12), Vector2(0, y + 9), Vector2(-30 * wide, y + 12)]), Color(Pal.RED, a2), 3.5, Vector2.ZERO, 0.0, Pal.INK, false)
			draw_set_transform(Vector2.ZERO)
	if _hold >= 0.0:
		var arc := PackedVector2Array()
		var full := PackedVector2Array()
		for i: int in 41:
			var p: Vector2 = c + Vector2(0, 74) + Vector2.from_angle(-PI / 2 + TAU * i / 40.0) * 32.0
			full.append(p)
			if i <= 40.0 * _hold:
				arc.append(p)
		Sketch.line(ci, full, Pal.INK, 17, false)
		Sketch.line(ci, full, Color("#4a4078"), 11, false)
		if arc.size() > 1:
			Sketch.line(ci, arc, Pal.CYAN, 11, false)
		icon("revive", c + Vector2(0, 74), 42)
		ink_text(c + Vector2(0, 134), _hold_label, 25, Pal.PAPER_LIGHT, 1)
