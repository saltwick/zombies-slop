class_name HudLabels
extends HudPart
## Keeps painted names and prices in the world from lying on top of each other. Where two would overlap on screen only one stays:
## the one I look at from close by, else the nearer one. The others shrink away and pop back. Labels come from world/view, this only scales them.

const NEAR := 4.5          # metres in which looking at something counts
const LOOK := 0.97         # cosine of how straight
const SAME := 0.6          # name and price of one thing hang this close together

class Sign:
	var labels: Array[Label3D] = []
	var at: Vector3
	var reach: float
	var rect: Rect2
	var score: float
	var want: float = 1.0
	var now: float = 1.0

var _signs: Array[Sign] = []
var _seen: Array[Sign] = []
var _kept: Array[Sign] = []
func setup() -> void:
	# Signs belong to fixed doors and machines. Index once before play.
	_collect()

func tick(dt: float) -> void:
	for s: Sign in _signs:
		if s.now != s.want:
			s.now = move_toward(s.now, s.want, dt * 7.0)
			var k: float = maxf(0.001, s.now)
			for l: Label3D in s.labels:
				if is_instance_valid(l):
					l.scale = Vector3(k, k, k)

func _collect() -> void:
	if not is_instance_valid(ctx.world):
		return
	var all: Array[Node] = ctx.world.find_children("*", "Label3D", true, false)
	var parents := {}
	for l: Label3D in all:
		var home: Sign = null
		var group: Array = parents.get_or_add(l.get_parent(), [])
		for s: Sign in group:
			if s.at.distance_to(l.global_position) < SAME:
				home = s
				break
		if home == null:
			home = Sign.new()
			home.at = l.global_position
			home.reach = l.visibility_range_end if l.visibility_range_end > 0.0 else 40.0
			_signs.append(home)
			group.append(home)
		home.labels.append(l)
		l.scale = Vector3.ONE

func slow() -> void:
	if ctx.camera == null:
		return
	_seen.clear()
	_kept.clear()
	var eye: Vector3 = ctx.camera.global_position
	var look: Vector3 = -ctx.camera.global_basis.z
	for s: Sign in _signs:
		if not is_instance_valid(s.labels[0]):
			continue
		s.at = s.labels[0].global_position
		var to: Vector3 = s.at - eye
		var d: float = to.length()
		s.want = 1.0
		if d > s.reach or d < 0.05 or to.dot(look) < 0.2 or not s.labels[0].is_visible_in_tree():
			continue
		s.rect = _box(s, d)
		s.score = d - (1000.0 if d < NEAR and to.dot(look) > LOOK * d else 0.0)
		_seen.append(s)
	_seen.sort_custom(func(a: Sign, b: Sign) -> bool: return a.score < b.score)
	for s: Sign in _seen:
		for k: Sign in _kept:
			if s.rect.intersects(k.rect):
				s.want = 0.0
				break
		if s.want > 0.0:
			_kept.append(s)

## Screen rectangle around all labels of one thing. Written size, so a shrunk one still keeps its place.
func _box(s: Sign, d: float) -> Rect2:
	var px: float = size.y * 0.5 / tan(deg_to_rad(ctx.camera.fov) * 0.5) / d # a metre there in pixels
	var out := Rect2()
	for l: Label3D in s.labels:
		var box: Vector3 = l.get_aabb().size * px
		var turn: float = absf(l.global_basis.z.normalized().dot(ctx.camera.global_basis.z))
		var v: Vector3 = ctx.camera.to_local(l.global_position)
		var mid := Vector2(v.x, -v.y) * px * d / maxf(0.1, -v.z)
		var r := Rect2(mid - Vector2(box.x * maxf(0.25, turn), box.y) * 0.5, Vector2(box.x * maxf(0.25, turn), box.y)).grow(5.0)
		out = r if out.size == Vector2.ZERO else out.merge(r)
	return out
