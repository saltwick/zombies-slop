class_name Projectiles
extends Node3D
## Everything that flies slower than a bullet: grenades, rockets, geese, bolts, thrown guns. Mine decide what they hit and tell the server;
## the ones of others are pictures that fly the same way.

class Shot:
	var node: Node3D
	var w: String
	var local: bool
	var target: int = -1           # seeker
	var spin: float = 0.0
	var v: Vector3
	var life: float
	var age: float = 0.0
	var bounces: int = 0
	var n: int = 0                 # bullets left in a thrown gun
	var stuck: bool = false
	var attached: int = -1
	var offset: Vector3

const TRAIL := {"bees": Color("ffbe21"), "hole": Color("ab58ff"), "freezer": Color("63faff"), "gust": Color("a1ef32"), "shrink": Color("ff4099")}
const FEATHERS := 22

var ctx
var hits: HitTest
var shots: Array[Shot] = []
var scraps: GunScraps

func setup(ctx_, hits_: HitTest, scraps_: GunScraps) -> void:
	ctx = ctx_
	hits = hits_
	scraps = scraps_
	ctx.on("boom", _on_boom)

## Somebody else's grenade went off where they are: ours of it is done too.
func _on_boom(e: Dictionary) -> void:
	if int(e.get("by", -1)) == ctx.my_id or not e.get("pos") is Vector3:
		return
	for i: int in shots.size():
		if not shots[i].local and shots[i].w == str(e.get("w", "")) and shots[i].node.position.distance_squared_to(e["pos"]) < 16.0:
			shots[i].node.queue_free()
			shots.remove_at(i)
			return

func clear() -> void:
	for s: Shot in shots:
		s.node.queue_free()
	shots.clear()

static func rule_of(w: String) -> Dictionary:
	if w == "grenade":
		return Data.row("combat", "grenade")
	var def: Dictionary = Guns.def(w)
	return def.get("toss", def)

func launch(w: String, o: Vector3, d: Vector3, local: bool, target: int = -1, spin: float = 0.0, speed_mul: float = 1.0) -> Shot:
	var s := Shot.new()
	var rule: Dictionary = rule_of(w)
	var speed: float = float(rule.get("speed", 40.0)) * speed_mul
	s.node = ProjectileModels.make(w)
	s.w = w
	s.local = local
	s.target = target
	s.spin = spin
	s.v = d * speed
	s.life = 0.18 if w == "bees" else 0.06 if w == "gust" else float(rule["fuse"]) if rule.has("fuse") else float(rule.get("range", 60.0)) / speed
	add_child(s.node)
	s.node.global_position = o
	_face(s, d)
	shots.append(s)
	if w == "goose":
		ctx.sound("honk", {"pos": o})
	return s

func update(dt: float) -> void:
	for i: int in range(shots.size() - 1, -1, -1):
		var s: Shot = shots[i]
		_advance(s, dt)
		if s.life <= 0.0:
			_detonate(s)
			shots.remove_at(i)

static func _face(s: Shot, d: Vector3) -> void:
	s.node.quaternion = Quaternion(Vector3.FORWARD, d) if d.dot(Vector3.BACK) < 0.9999 else Quaternion(Vector3.UP, PI)

func _trace(a: Vector3, b: Vector3, c: Color) -> void:
	if ctx.fx and ctx.fx.has_method("trail") and b.distance_squared_to(ctx.camera.global_position) > 1.0:
		ctx.fx.trail(a, b, c, 0.055, 0.24)

func _steer(s: Shot, dt: float) -> void: # homing with a silly corkscrew
	var def: Dictionary = Guns.def(s.w)
	var o: Vector3 = s.node.position
	if s.target >= 0 and not ctx.zombies.has(s.target):
		var next: ZView = hits.pick(o, s.v.normalized(), float(def["range"]), -0.2)
		s.target = next.id if next else -1
	var z: ZView = ctx.zombies.get(s.target)
	if z:
		var goal: Vector3 = HitTest.center(z, o) - o
		var phase: float = s.spin + s.age * 11.0
		var wobble: float = minf(0.36, goal.length() * 0.07)
		goal.y += sin(phase) * wobble
		goal += Vector3(-s.v.z, 0.0, s.v.x).normalized() * cos(phase) * wobble
		var dir: Vector3 = s.v.normalized()
		var want: Vector3 = goal.normalized()
		var angle: float = dir.angle_to(want)
		if angle > 0.0001:
			var axis: Vector3 = dir.cross(want)
			if axis.length_squared() < 1e-8:
				axis = Vector3.UP
			s.v = s.v.rotated(axis.normalized(), minf(angle, dt * float(def.get("turn", 8.0))))
	_trace(o - s.v * dt, o, Color("ff8939"))

func _advance(s: Shot, dt: float) -> void:
	s.age += dt
	s.life -= dt
	if s.stuck:
		var host: ZView = ctx.zombies.get(s.attached)
		if host:
			s.node.position = host.pos + s.offset
		return
	var w: String = s.w
	var def: Dictionary = Guns.def(w)
	var nade: bool = w == "grenade"
	var bird: bool = w == "goose"
	var tossed: bool = def.has("toss")
	if def.get("seek", false):
		_steer(s, dt)
	if nade or bird or tossed:
		s.v.y -= dt * (13.0 if nade else 9.0 if tossed else 5.0)
	var length: float = s.v.length() * dt
	if length <= 0.0:
		return
	var d: Vector3 = s.v.normalized()
	var o: Vector3 = s.node.position
	var limit: float = hits.wall(o, d, length)
	var hit: Dictionary = {} if nade else hits.first(o, d, limit, 0.15 if bird or tossed else 0.055)
	var dist: float = hit.get("dist", limit)
	var to: Vector3 = o + d * (maxf(0.0, dist - 0.041) if dist < length else dist)
	s.node.position = to
	_face(s, d)
	_dress(s, o, to, tossed, bird)
	if dist >= length:
		return
	if w == "crossbow": # sticks, then goes off
		s.stuck = true
		s.life = 0.06
		if not hit.is_empty():
			s.attached = hit["id"]
			s.offset = to - (hit["z"] as ZView).pos
		if ctx.fx and ctx.fx.has_method("burst"):
			ctx.fx.burst(to, Color("47ffcf"), 5)
	elif nade or (bird and s.bounces == 0 and hit.is_empty()):
		_bounce(s, d, bird)
	else:
		s.life = 0.0

func _bounce(s: Shot, d: Vector3, bird: bool) -> void:
	s.bounces += 1
	var o: Vector3 = s.node.position
	var bounced: bool = false
	for axis: int in [1, 0, 2]: # one axis at a time: a grazing throw keeps its speed along the wall
		var probe: float = absf(d[axis]) * 0.1 + 0.04
		var dir := Vector3.ZERO
		dir[axis] = signf(s.v[axis])
		if dir[axis] != 0.0 and hits.wall(o, dir, probe) < probe:
			s.v[axis] *= -0.6
			bounced = true
			break
	if not bounced:
		s.v *= -0.55
	s.v *= 0.83
	if bird:
		s.life = minf(s.life, 0.3)
		s.v.y = maxf(4.0, s.v.y)
		ctx.sound("honk", {"pos": o, "rate": 1.3})
	else:
		if s.v.length() > 2.0:
			ctx.sound("nade_bounce", {"pos": o, "vol": clampf(s.v.length() / 14.0, 0.2, 1.0)})
		if s.v.length() < 0.68:
			s.v = Vector3.ZERO

func _dress(s: Shot, from: Vector3, to: Vector3, tossed: bool, bird: bool) -> void:
	if tossed:
		(s.node.get_child(0) as Node3D).rotation.x = -s.age * 15.0
		_trace(from, to, Color("2fe6dc"))
	elif bird:
		for side: float in [-1.0, 1.0]:
			var wing: Node3D = s.node.find_child("wing_l" if side < 0.0 else "wing_r", true, false)
			if wing:
				wing.rotation.z = side * 0.85 * sin(23.0 * s.age)
	elif TRAIL.has(s.w):
		_trace(from, to, TRAIL[s.w])
		s.node.rotate_object_local(Vector3.BACK, s.age * 10.0)
	elif s.w == "raygun" or s.w == "voidstaff":
		_trace(from, to, Color("44ff72") if s.w == "raygun" else Color("b632ff"))
		s.node.rotate_object_local(Vector3.BACK, s.age * 7.0)
	elif s.w == "grenade":
		s.node.rotate_object_local(Vector3.RIGHT, s.age * s.v.length() * 0.6)

func _detonate(s: Shot) -> void:
	var o: Vector3 = s.node.position
	var def: Dictionary = Guns.def(s.w)
	var fx: String = str(def.get("fx", ""))
	if s.local: # shown at once, the server only decides the damage
		var m := {"t": "boom", "pos": o, "w": s.w}
		if def.has("toss"):
			m["n"] = s.n
		ctx.send(m)
		var r: float = float(rule_of(s.w).get("radius", 3.0))
		if fx == "" or s.w == "gust": # rocket jumping
			ctx.emit("push", {"pos": o, "w": s.w, "r": r})
		if fx != "": # client/toys/wonder.gd shows it before the server answers
			var gas: bool = fx == "gust"
			var yaw: float = ctx.player.yaw
			ctx.emit("wonder_local", {"fx": fx, "pos": ctx.player.pos + Vector3(0.0, 1.4, 0.0) if gas else o, "r": float(def.get("range", 22.0)) if gas else r, "dir": Vector3(-sin(yaw), 0.0, -cos(yaw))})
		if fx == "":
			ctx.emit("boom", {"pos": o, "w": s.w, "by": ctx.my_id, "r": r})
	if s.w == "goose":
		ctx.sound("honk", {"pos": o, "rate": 0.75})
		for i: int in FEATHERS:
			scraps.throw_feather(o, Vector3(randf() - 0.5, randf(), randf() - 0.5) * 4.0)
	elif def.has("chain"):
		_chain(o, int(def["chain"]))
	s.node.queue_free()

func _chain(o: Vector3, n: int) -> void:
	if not ctx.fx or not ctx.fx.has_method("beam"):
		return
	var near: Array[ZView] = []
	for id: int in ctx.zombies:
		if (ctx.zombies[id] as ZView).pos.distance_squared_to(o) < 81.0:
			near.append(ctx.zombies[id])
	near.sort_custom(func(a: ZView, b: ZView) -> bool: return a.pos.distance_squared_to(o) < b.pos.distance_squared_to(o))
	var a: Vector3 = o
	for z: ZView in near.slice(0, n):
		var b: Vector3 = z.pos + Vector3(0.0, 0.9, 0.0)
		ctx.fx.lightning(a, b, Color("a155ff"), {"width": 0.085, "branches": 3, "hit": true})
		a = b
