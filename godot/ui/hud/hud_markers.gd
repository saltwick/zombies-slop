class_name HudMarkers
extends HudPart
## Friends on the floor: a hand that sticks to the screen edge when they are out of view, with distance and seconds left.

var _list: Array = []
var _t: float = 0.0

func tick(dt: float) -> void:
	_t += dt
	var out: Array = []
	if ctx.camera and ctx.player:
		for p: Dictionary in ctx.G.get("players", []):
			var id: int = int(p["id"])
			if id == ctx.my_id or not p.get("down", false) or p.get("dead", false) or not ctx.players.has(id):
				continue
			var at: Vector3 = ctx.players[id].pos + Vector3(0, 1.3, 0)
			var d: float = at.distance_to(ctx.player.pos)
			if d < 3.0:
				continue
			out.append(_place(at) + [p, d])
	if not out.is_empty() or not _list.is_empty():
		_list = out
		queue_redraw()

## [screen point, at the edge?, direction]
func _place(at: Vector3) -> Array:
	var c: Vector2 = size * 0.5
	var l: Vector3 = ctx.camera.global_transform.affine_inverse() * at
	var k: float = size.y * 0.5 / tan(deg_to_rad(ctx.camera.fov) * 0.5)
	var v := Vector2(l.x, -l.y) * k / maxf(0.1, -l.z) if l.z < -0.1 else Vector2(l.x, 0.4).normalized() * 9999.0
	var box := Vector2(size.x * 0.5 - 90, size.y * 0.5 - 150)
	var edge: bool = absf(v.x) > box.x or absf(v.y) > box.y
	if edge:
		v *= minf(box.x / maxf(absf(v.x), 0.01), box.y / maxf(absf(v.y), 0.01))
	return [c + v, edge, v.normalized()]

func _draw() -> void:
	var ci: RID = get_canvas_item()
	for m: Array in _list:
		var at: Vector2 = m[0]
		var p: Dictionary = m[3]
		var left_: float = hud.left(p.get("bleed", 0))
		var bob: float = sin(_t * 6.0) * 4.0
		var c: Color = Pal.player(int(p.get("color", 0)))
		if m[1]:
			var d: Vector2 = m[2]
			var tip: Vector2 = at + d * 58
			Sketch.shape(ci, PackedVector2Array([tip, at + d * 30 + d.orthogonal() * 19, at + d * 30 - d.orthogonal() * 19]), Pal.RED, 3.5, Vector2(2, 3))
		Sketch.shape(ci, Sketch.circle(at + Vector2(0, bob), 32, 4, 0.05), c, 3.5, Vector2(3, 5), 2.5)
		icon("help", at + Vector2(0, bob), 54)
		ink_text(at + Vector2(0, 60 + bob), "%s  %ds" % [p.get("name", ""), ceili(left_)], 22, Pal.PAPER_LIGHT, 1)
		ink_text(at + Vector2(0, 84 + bob), "%d m" % roundi(m[4]), 20, Pal.CYAN, 1)
