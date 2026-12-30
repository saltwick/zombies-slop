class_name BossGlobs
extends Node3D
## Everything that is thrown in an arc (`spit`) and everything that comes down on a spot (`slam`): goo, sweets, bodies, bathtubs.
## Each one has its circle on the floor from the moment it leaves, and a splash where it lands.

const SWEETS: Array[Color] = [Color("ff4c98"), Color("2ce4f4"), Color("8a42d6"), Color("b456ec"), Color("ffc323")]
const GLOB := 0.86
const MANY := 10                      # of a kind at once
const HEAVY := {"toilet": 2.0, "washer": 1.5, "piano": 1.2, "barrel": 1.7} # what lives in the pipes above him, and how much bigger than in a room

class Fly:
	extends RefCounted
	var node: Node3D
	var from: Vector3
	var to: Vector3
	var high: float
	var t0: float
	var secs: float
	var spin: Vector3
	var kind: String
	var radius: float
	var tone: Color

var ctx: Ctx
var danger: DangerMarks
var _live: Array[Fly] = []
var _free: Dictionary = {}            # kind -> idle nodes
var _made: Dictionary[String, int] = {}

func setup(c: Ctx, marks: DangerMarks) -> void:
	ctx = c
	danger = marks

func _take(kind: String) -> Node3D:
	var idle: Array = _free.get_or_add(kind, [])
	if not idle.is_empty():
		return idle.pop_back()
	if _made.get(kind, 0) >= MANY:
		return null
	_made[kind] = _made.get(kind, 0) + 1
	var n: Node3D = _make(kind)
	n.visible = false
	add_child(n)
	return n

## He throws the people of this map ("cast" in data/maps), not hotel staff everywhere.
func _walker() -> String:
	var map: String = str(ctx.G.get("map", "")) if "G" in ctx else Args.text("map")
	var own: String = "zombie_walker_" + str(Data.map(map).get("cast", "resort")) if map else ""
	return own if own and not CharRig.info(own).is_empty() else "zombie_walker"

func _make(kind: String) -> Node3D:
	if kind == "body":
		var r: CharRig = CharRig.make([_walker()], ctx.world, 1.8)
		r.play("fall", 0.0)
		r.far(20.0)
		return r
	if HEAVY.has(kind):
		var path: String = "res://assets/models/props/%s.glb" % kind
		if ResourceLoader.exists(path):
			var n: Node3D = (load(path) as PackedScene).instantiate()
			if ctx.world:
				ctx.world.adopt(n)
			return n
		push_warning("nothing to drop at %s" % path)
	var m := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0 if kind == "goo" else 0.62
	ball.radial_segments = 14
	ball.rings = 7
	m.mesh = ball
	m.material_override = BossShapes.toon(Color("bcff30"), 0.9) if not kind.begins_with("sweet") else BossShapes.toon(SWEETS[int(kind)], 0.15, Color.WHITE)
	return m

## spit{from, to, dur, id}
func spit(e: Dictionary, kind: String, r: float) -> void:
	var from: Vector3 = e["from"]
	var to: Vector3 = e["to"]
	var secs: float = maxf(0.2, float(e.get("dur", 0.8)))
	danger.circle(to, r, secs)
	var radius: float
	var tone: Color = Color("9be02b")
	if kind == "sweet":
		var i: int = randi() % SWEETS.size()
		kind = "sweet%d" % i
		tone = SWEETS[i]
	elif kind == "body":
		tone = Color("7c8f3a")
	_throw(kind, from, to, 1.2 + from.distance_to(to) * 0.16, secs, {"goo": GLOB, "body": 1.0}.get(kind, 0.75), tone, r)

## Something heavy out of the ceiling onto a circle that is already painted.
func fall(to: Vector3, secs: float, size: float) -> void:
	var kind: String = HEAVY.keys().pick_random()
	_throw(kind, to + Vector3(randf() - 0.5, 15.0, randf() - 0.5), to, 0.0, secs, size * float(HEAVY[kind]), Color("d8cdb8"))

func _throw(kind: String, from: Vector3, to: Vector3, high: float, secs: float, size: float, tone: Color, radius: float = 0.0) -> void:
	var n: Node3D = _take(kind)
	if n == null:
		return
	var f := Fly.new()
	f.node = n
	f.node.scale = Vector3.ONE * size
	f.node.visible = true
	f.from = from
	f.to = to
	f.high = high
	f.t0 = ctx.time
	f.secs = secs
	f.spin = Vector3(randf_range(-9, 9), randf_range(-5, 5), randf_range(-9, 9)) if kind != "goo" else Vector3.ZERO
	f.kind = kind
	f.radius = radius
	f.tone = tone
	f.node.position = from
	_live.append(f)

## Harmless sweets all over the place, no circle: the pinata is open.
func shower(from: Vector3, n: int) -> void:
	for i: int in n:
		var a: float = i * TAU / n + randf() * 0.4
		var to: Vector3 = from + Vector3(sin(a), 0.0, cos(a)) * randf_range(2.0, 8.0)
		to.y = ctx.grid.floor_at(to)
		_throw("sweet%d" % (i % SWEETS.size()), from, to, randf_range(1.5, 3.5), randf_range(0.7, 1.2), randf_range(0.35, 0.7), SWEETS[i % SWEETS.size()])

func clear() -> void:
	for f: Fly in _live:
		_rest(f)
	_live.clear()

func _rest(f: Fly) -> void:
	f.node.visible = false
	_free[f.kind].append(f.node)

func _process(dt: float) -> void:
	for i: int in range(_live.size() - 1, -1, -1):
		var f: Fly = _live[i]
		var u: float = (ctx.time - f.t0) / f.secs
		if u >= 1.0:
			_land(f)
			_rest(f)
			_live.remove_at(i)
			continue
		var p: Vector3 = f.from.lerp(f.to, u if f.high > 0.0 else u * u)
		p.y += f.high * 4.0 * u * (1.0 - u)
		if f.spin == Vector3.ZERO: # goo wobbles instead of turning
			var wobble: float = 0.12 * sin(ctx.time * 15.0 + i)
			f.node.scale = Vector3(1.0 + wobble, 1.0 - wobble, 1.0 + wobble) * GLOB
		else:
			f.node.rotation += f.spin * dt
			if f.node is CharRig:
				(f.node as CharRig).advance(dt * 2.0)
		f.node.position = p

func _land(f: Fly) -> void:
	if ctx.fx == null:
		return
	if f.kind == "goo":
		# A crown of spray inside the same radius the warning covered.
		ctx.fx.shockwave(f.to, f.radius, Color("cfff51"), 0.42)
		for i: int in 10:
			var a: float = TAU * i / 10.0
			var rim: Vector3 = f.to + Vector3(cos(a), 0.1, sin(a)) * (f.radius * 0.63)
			ctx.fx.rise(rim, Color("bfff38") if i % 2 else Color("79ca17"), 3, 0.18)
		ctx.fx.burst(f.to + Vector3.UP * 0.28, f.tone, 18, 2.0, 0.24)
		ctx.fx.decal(f.to, f.tone.darkened(0.25), 1.1, 4.0)
		return
	ctx.fx.burst(f.to + Vector3.UP * 0.2, f.tone, 14, 4.5, 0.16)
	if f.kind.begins_with("sweet"):
		ctx.fx.confetti(f.to + Vector3.UP * 0.3, 10, SWEETS)
	elif HEAVY.has(f.kind):
		ctx.fx.dust(f.to, Color("b8a68c"), 8, 1.1, 0.55, 1.0)
		ctx.fx.rubble(f.to + Vector3.UP * 0.3, 3.4, Color("e6dfd0"), 9)
		ctx.fx.flare(f.to + Vector3.UP * 0.5, Color("ffe2b0"), 1.3)
		ctx.fx.shockwave(f.to, 3.0, Color("f1ece0"), 0.4)
	else:
		ctx.fx.ring(f.to, f.radius, f.tone.lightened(0.25), 0.35)
		ctx.fx.dust(f.to + Vector3.UP * 0.2, f.tone.darkened(0.15), 4, 0.6, 0.3, 0.7)
		ctx.fx.decal(f.to, f.tone.darkened(0.25), 1.1, 4.0)
