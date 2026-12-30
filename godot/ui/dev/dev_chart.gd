extends Control
## A line chart: labelled axes, round on x, direct labels at the line ends, a marker at the chosen round, values on hover.

var series: Array = []          # {name, values: PackedFloat32Array, color, dash: bool}
var y_label: String = ""
var caption: String = ""
var marker: int = 0
var small: bool = false
var _hover: int = 0

signal clicked

func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func() -> void:
		_hover = 0
		queue_redraw())

func put(list: Array, unit: String, title_: String, at: int) -> void:
	series = list
	y_label = unit
	caption = title_
	marker = at
	queue_redraw()

func _rect() -> Rect2:
	var left: float = 44.0 if small else 62.0
	var right: float = 46.0 if small else 150.0
	var top: float = 24.0 if small else 34.0
	var bottom: float = 20.0 if small else 40.0
	return Rect2(left, top, maxf(10.0, size.x - left - right), maxf(10.0, size.y - top - bottom))

## Round steps of 1, 2 or 5 times a power of ten.
static func step_for(span: float, most: int) -> float:
	var raw: float = maxf(span, 0.000001) / most
	var mag: float = pow(10.0, floorf(log(raw) / log(10.0)))
	for k: float in [1.0, 2.0, 5.0, 10.0]:
		if k * mag >= raw:
			return k * mag
	return 10.0 * mag

static func short(v: float) -> String:
	if absf(v) >= 1000000.0:
		return "%sM" % str(snappedf(v / 1000000.0, 0.1))
	if absf(v) >= 10000.0:
		return "%sk" % str(snappedf(v / 1000.0, 0.1))
	if absf(v - roundf(v)) < 0.0005:
		return str(int(roundf(v)))
	return str(snappedf(v, 0.01))

func _draw() -> void:
	var font: Font = UiTheme.body
	var fs: int = 11 if small else 13
	draw_rect(Rect2(Vector2.ZERO, size), Pal.PAPER_LIGHT)
	draw_rect(Rect2(Vector2.ZERO, size), Color(Pal.INK, 0.5), false, 1.0)
	draw_string(UiTheme.bold, Vector2(8, fs + 5), caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, fs + 1, Pal.INK)
	if series.is_empty() or (series[0]["values"] as PackedFloat32Array).is_empty():
		return
	var r: Rect2 = _rect()
	var count: int = (series[0]["values"] as PackedFloat32Array).size()
	var hi: float = 0.0
	for s: Dictionary in series:
		for v: float in s["values"]:
			hi = maxf(hi, v)
	var gap: float = step_for(hi if hi > 0.0 else 1.0, 3 if small else 6)
	hi = maxf(gap, ceilf(hi / gap - 0.0001) * gap)
	var y: float = 0.0
	while y <= hi + gap * 0.5:
		var py: float = r.end.y - y / hi * r.size.y
		draw_line(Vector2(r.position.x, py), Vector2(r.end.x, py), Color(Pal.INK, 0.10), 1.0)
		draw_string(font, Vector2(2, py + fs * 0.35), short(y), HORIZONTAL_ALIGNMENT_RIGHT, r.position.x - 7, fs, Pal.MUTED)
		y += gap
	var every: int = 20 if small else 5
	for k: int in range(0, count + 1, every):
		var round_: int = maxi(1, k)
		var px: float = r.position.x + (round_ - 1) / float(count - 1) * r.size.x
		draw_line(Vector2(px, r.end.y), Vector2(px, r.end.y + 4), Pal.INK, 1.0)
		draw_string(font, Vector2(px - 15, r.end.y + fs + 4), str(round_), HORIZONTAL_ALIGNMENT_CENTER, 30, fs, Pal.MUTED)
	draw_line(r.position + Vector2(0, r.size.y), r.end, Pal.INK, 2.0)
	draw_line(r.position, Vector2(r.position.x, r.end.y), Pal.INK, 2.0)
	if not small:
		draw_string(font, Vector2(r.position.x, size.y - 8), "round", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Pal.INK)
		draw_string(font, Vector2(8, r.position.y - 6), y_label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Pal.INK)
	var at: int = _hover if _hover > 0 else marker
	if at > 0:
		var mx: float = r.position.x + (at - 1) / float(count - 1) * r.size.x
		draw_dashed_line(Vector2(mx, r.position.y), Vector2(mx, r.end.y), Color(Pal.INK, 0.45), 1.0, 4.0)
	var ends: Array = []
	for s: Dictionary in series:
		var vals: PackedFloat32Array = s["values"]
		var pts := PackedVector2Array()
		for i: int in vals.size():
			pts.append(Vector2(r.position.x + i / float(count - 1) * r.size.x, r.end.y - vals[i] / hi * r.size.y))
		if s.get("dash", false):
			for i: int in range(0, pts.size() - 1, 2):
				draw_line(pts[i], pts[i + 1], s["color"], 2.5, true)
		else:
			draw_polyline(pts, s["color"], 2.0 if small else 2.8, true)
		if at > 0:
			draw_circle(pts[at - 1], 3.5, s["color"])
		ends.append([pts[at - 1 if at > 0 else pts.size() - 1].y if small else pts[-1].y, s, vals[at - 1 if at > 0 else vals.size() - 1]])
	# direct labels, pushed apart so none covers another
	ends.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var line: float = fs + 3.0 if small else fs * 2.0 + 6.0
	var free: float = r.position.y
	var places: Array = []
	for e: Array in ends:
		var py: float = maxf(free, e[0] - line * 0.5)
		places.append(py)
		free = py + line
	for i: int in range(places.size() - 1, -1, -1):
		var most: float = r.end.y - line * (places.size() - i)
		places[i] = minf(places[i], most)
	for i: int in ends.size():
		var s: Dictionary = ends[i][1]
		var x: float = r.end.x + 6.0
		if small:
			draw_string(UiTheme.bold, Vector2(x, places[i] + fs), short(ends[i][2]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, s["color"])
		else:
			draw_string(UiTheme.bold, Vector2(x, places[i] + fs), str(s["name"]), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 2, fs, s["color"])
			draw_string(font, Vector2(x, places[i] + fs * 2 + 2), "%s at %d" % [short(ends[i][2]), at if at > 0 else count], HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 2, fs, s["color"])

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and not series.is_empty():
		var r: Rect2 = _rect()
		var count: int = (series[0]["values"] as PackedFloat32Array).size()
		var was: int = _hover
		_hover = clampi(roundi((e.position.x - r.position.x) / r.size.x * (count - 1)) + 1, 1, count) if r.has_point(e.position) else 0
		if was != _hover:
			queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()
