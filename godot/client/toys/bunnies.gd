extends Toy
## Dust bunnies: hop out from under the caster, run at whoever the server names, burst into fluff. The server owns hits, this owns the hopping.

const MANY := 72
const POSES := 8
const TURN := 7.0

class Bun:
	var id: int
	var p: Vector3
	var yaw: float
	var goal: int = -1
	var t: float = 0.0
	var floor_y: float = 0.0
	var phase: float = 0.0
	var target: Vector3 = Vector3.INF
	var life: float = 6.0
	var paired: bool = false

var _all: Dictionary[int, Bun] = {}
var _crowds: Array[ToyCrowd] = []  # one per moment of the hop
var _rule: Dictionary = {}
var _speed: float = 8.5
var _idle: float = 6.0
var _idle_for: float = 0.8
var _dead: Array[int] = []
var _tick: int = 0

func ready_up() -> void:
	_rule = Data.t("card_rules").get("bunny", {})
	_speed = float(_rule.get("speed", _speed))
	_idle = float(_rule.get("idle_speed", _idle))
	_idle_for = float(_rule.get("idle_for", _idle_for))
	for m: Mesh in ToyActor.bake("bunny", "bunny_lod1", "hop", POSES):
		var c: ToyCrowd = ToyCrowd.make(m, MANY)
		add_child(c)
		_crowds.append(c)
	ctx.on("cfx", _on_cfx)

func reset() -> void:
	_all.clear()
	_wipe()

func _wipe() -> void:
	for c: ToyCrowd in _crowds:
		if c.n > 0:
			c.begin()
			c.done()

func _on_cfx(e: Dictionary) -> void:
	match str(e.get("a", "")):
		"bun":
			var n: int = int(e.get("n", 4))
			for i: int in n:
				var b := Bun.new()
				b.id = int(e["id"]) + i
				b.p = e["pos"]
				b.floor_y = b.p.y
				b.yaw = float(e.get("yaw", 0.0)) + (i - (n - 1) * 0.5) * float(_rule.get("fan", 0.3))
				b.phase = randf() * 0.3
				b.life = float(e.get("life", Data.row("cards", "bunny").life)) + 1.0
				b.goal = int(e.get("goal", -1))
				b.paired = e.get("wear", "") == "bunny"
				_all[b.id] = b
			toys.fx(&"smoke", [(e["pos"] as Vector3) + Vector3(0, 0.2, 0), Color("b3a6c6"), 4, 0.5, 0.4])
		"hops":
			for pair: Array in e.l:
				var b: Bun = _all.get(int(pair[0]))
				if b:
					b.target = pair[1]
		"go":
			for pair: Array in e.get("l", []):
				var b: Bun = _all.get(int(pair[0]))
				if b:
					b.goal = int(pair[1])
		"pop":
			for pair: Array in e.get("b", []):
				_all.erase(int(pair[0]))
				_burst(pair[1])
		"clear", "end", "fuse":
			if e.a == "fuse" and _all.has(int(e.id)):
				for id: int in e.get("keep", [e.id]):
					var first: Bun = _all.get(id)
					if first:
						first.life = first.t + float(e.s)
						first.paired = e.wear == "bunny"
			for id: Variant in e.get("ids", []):
				_all.erase(int(id))

func _burst(at: Vector3) -> void:
	var p: Vector3 = at + Vector3(0, 0.45, 0)
	toys.fx(&"explosion", [p, 2.4, Color("ff9133"), 0.55, {"chunks": 0}])
	toys.fx(&"dust", [p, Color("b9a9cf"), 4, 0.6, 0.22, 0.6]) # what he was made of
	toys.sound("boom", at, 0.45, 1.6)
	toys.shake(at, 0.12, 12.0)

func tick(dt: float) -> void:
	if _all.is_empty():
		_wipe()
		return
	_tick += 1
	for c: ToyCrowd in _crowds:
		c.begin()
	_dead.clear()
	var turn: float = damp(TURN, dt)
	var settle: float = damp(14.0, dt)
	var poses: int = _crowds.size()
	for id: int in _all:
		var b: Bun = _all[id]
		b.t += dt
		if b.t > b.life:
			_dead.append(id)
			continue
		var speed: float = _idle if b.t < _idle_for else 0.0
		var z: ZView = ctx.zombies.get(b.goal)
		if b.target.is_finite():
			var way: Vector3 = b.target - b.p
			if way.length_squared() > 0.001:
				b.yaw = lerp_angle(b.yaw, atan2(-way.x, -way.z), turn)
			speed = minf(_speed, way.length() * 9.0)
			b.p = b.p.lerp(b.target, damp(12.0, dt))
		elif z:
			var way: Vector3 = z.pos - b.p
			b.yaw = lerp_angle(b.yaw, atan2(-way.x, -way.z), turn)
			speed = _speed if way.length_squared() > 0.3 else 0.0
		b.phase += dt * 2.6
		var fwd := Vector3(-sin(b.yaw), 0.0, -cos(b.yaw))
		if not b.target.is_finite():
			b.p += fwd * speed * dt
		if (_tick + id) % 10 == 0:
			b.floor_y = toys.floor_under(Vector3(b.p.x, b.floor_y, b.p.z))
		b.p.y = lerpf(b.p.y, b.floor_y, settle)
		var born: float = maxf(0.05, pop(b.t / 0.25)) if b.t < 0.25 else 1.0
		var pose: int = int(b.phase * poses) % poses if speed > 0.0 else 0
		var s: float = 1.25 * born
		_crowds[pose].put(Transform3D(Vector3(fwd.z * s, 0.0, -fwd.x * s), Vector3(0.0, s, 0.0), fwd * s, b.p))
		if b.paired:
			var hat := Transform3D(Basis(Vector3.UP, b.yaw + PI).scaled(Vector3.ONE * s * 0.65), b.p + Vector3.UP * (0.32 + sin(b.phase * TAU) * 0.04))
			_crowds[pose].put(hat)
	for c: ToyCrowd in _crowds:
		c.done()
	for id: int in _dead:
		_all.erase(id)
