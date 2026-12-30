class_name HudEdge
extends HudPart
## The screen edge tears inward when I am hurt: jagged red paper, deeper the less health is left. Shape, not only colour. Also a cold rim for frozen time.

var _depth: float = 0.0
var _t: float = 0.0
var _seed: int = 1
var _jolt: float = 0.0

func setup() -> void:
	ctx.on("dmg", func(e: Dictionary) -> void:
		if int(e.get("pid", -1)) == ctx.my_id:
			_jolt = 1.0
			_seed += 1)

func tick(dt: float) -> void:
	var m: Dictionary = ctx.me
	var f: float = clampf(float(m.get("hp", 100)) / maxf(1.0, float(m.get("maxHp", 100))), 0.0, 1.0)
	var want: float = 0.0
	if bool(m.get("dead", false)):
		want = 0.0
	elif bool(m.get("down", false)):
		want = 1.0
	elif f < 0.75:
		want = (0.75 - f) / 0.75
	_jolt = maxf(0.0, _jolt - dt * 3.5)
	_depth = lerpf(_depth, want, 1.0 - exp(-dt * 7.0))
	if _depth > 0.01 or _jolt > 0.0:
		_t += dt
		queue_redraw()
	elif _t > 0.0:
		_t = 0.0
		queue_redraw()

func _draw() -> void:
	if _depth <= 0.01 and _jolt <= 0.0:
		return
	var k: float = clampf(_depth + _jolt * 0.25, 0.0, 1.0)
	var beat: float = sin(_t * 5.0) * 5.0 if _depth > 0.55 and Ui.motion() else 0.0
	for layer_: int in 2:
		var d: float = (12.0 + 58.0 * k + beat) * (1.0 if layer_ == 0 else 0.55)
		var c := Color(Pal.RED_DARK if layer_ == 0 else Pal.RED, (0.4 if layer_ == 0 else 0.7) * clampf(k * 1.5, 0.0, 1.0))
		for side: int in 4:
			_teeth(side, d, c, layer_)

func _teeth(side: int, depth: float, c: Color, layer_: int) -> void:
	var long: float = size.x if side % 2 == 0 else size.y
	var n: int = int(long / (64.0 if layer_ == 0 else 46.0))
	var pts := PackedVector2Array([Vector2(-20, -20), Vector2(long + 20, -20)])
	for i: int in range(n, -1, -1):
		var x: float = long * i / n
		var mid: float = 1.0 - 0.55 * sin(PI * i / n) # deeper in the corners, the middle stays clear
		pts.append(Vector2(x, depth * mid * mid * (1.0 if i % 2 == 0 else 0.42) * (1.0 + Sketch._n(_seed + side * 7 + layer_, i) * 0.4)))
	var tr: Transform2D = [Transform2D.IDENTITY, Transform2D(PI / 2, Vector2(size.x, 0)), Transform2D(PI, size), Transform2D(-PI / 2, Vector2(0, size.y))][side]
	Sketch.fill(get_canvas_item(), tr * pts, c)
	if layer_ == 1:
		Sketch.line(get_canvas_item(), (tr * pts).slice(2), Color(Pal.INK, c.a), 3.0, false)
