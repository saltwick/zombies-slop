extends Toy
## Guests that stay a while: Mothilda beside your shoulder, the Kettle Wyrm overhead, yesterday's zombies as today's colleagues.

const KEEP := 6                    # bodies of each kind that wait for the next card
const LEAVE := 0.7

class Guest:
	var node: Node3D
	var skin: Array[MeshInstance3D] = []
	var ty: String
	var pid: int
	var t: float = 0.0
	var left: float
	var out: float = -1.0          # seconds since it said goodbye
	var p: Vector3
	var yaw: float = 0.0
	var act: float = 9.0           # since the last attack
	var aim: float = 0.0
	var to: Vector3                # colleague: where the server last saw it
	var to_yaw: float = 0.0
	var pap: bool = false
	var n: int = 0                 # place in the line of its kind
	var room: float = 4.0          # free height over the owner
	var look: float = 0.0          # until the next look at the line and the ceiling
	var lit: bool = false
	var owed: float = randf() * 0.03
	var parts: Array[Node3D] = []
	var hat: Node3D
	var actor: ToyActor = null      # moth and kettle have bones, the colleagues have loose limbs

const LIMBS := ["arm_l", "arm_r", "leg_l", "leg_r"]
const MODEL := {"moth": "mothilda", "kettle": "kettle", "pal": "pal", "monitor": "monitor", "hybrid": "kettle_moth"}

class Drop: # boiling tea on its way
	var on: bool = false
	var from: Vector3
	var to: Vector3
	var t: float = 0.0

var _g: Dictionary[int, Guest] = {}
var _spare: Dictionary = {"moth": [], "kettle": [], "pal": [], "monitor": [], "hybrid": []}
var _gone: Array[int] = []
var _drops: Array[Drop] = []
var _drop: int = 0
var _tea: ToyCrowd
var _flight: float = 0.4
var _wet: float = 0.0              # tea is in the air for this long

func ready_up() -> void:
	_flight = float((Data.t("card_rules").get("kettle", {}) as Dictionary).get("flight", 0.4))
	for i: int in 12:
		_drops.append(Drop.new())
	var kit := PrimKit.new().ball(Color("d98a3a"), 0, 0, 0, 0.2).ball(Color("fff1c3"), 0.05, 0.1, 0.05, 0.09).ball(Color("d98a3a"), 0, 0, -0.22, 0.12)
	_tea = ToyCrowd.make(kit.mesh(ToyModels.paint), 12)
	add_child(_tea)
	ctx.on("cfx", _on_cfx)

func reset() -> void:
	for id: int in _g:
		_put_back(_g[id])
	_g.clear()
	for d: Drop in _drops:
		d.on = false

func _put_back(g: Guest) -> void:
	if g.hat:
		g.hat.queue_free()
		g.hat = null
	g.node.visible = false
	if (_spare[g.ty] as Array).size() < KEEP:
		(_spare[g.ty] as Array).append(g)
	else:
		g.node.queue_free()

func _on_cfx(e: Dictionary) -> void:
	match str(e.get("a", "")):
		"sum": _come(e, 0.0)
		"now":
			for s: Variant in e.get("sums", []):
				if s is Dictionary:
					_come(s, 9.0)
		"more":
			var g: Guest = _g.get(int(e["id"]))
			if g:
				g.left = float(e["s"])
				g.out = -1.0
				toys.fx(&"burst", [g.p + Vector3(0, 0.8, 0), Color("ffce65"), 14, 3.0, 0.12])
		"end", "clear", "fuse":
			if e.has("eat"):
				toys.fx(&"implode", [e.eat + Vector3.UP, 2.0, Color("ffce65"), 0.45])
			if e.a == "fuse":
				_fuse(e)
			for id: Variant in e.get("ids", []):
				_bye(int(id))
		"zap": _zap(e)
		"spit": _spit(e)
		"bite":
			var g: Guest = _g.get(int(e["id"]))
			if g:
				g.act = 0.0
		"pals":
			for row: Array in e.get("l", []):
				var g: Guest = _g.get(int(row[0]))
				if g:
					g.to = row[1]
					g.to_yaw = float(row[2])

func _fuse(e: Dictionary) -> void:
	var g: Guest = _g.get(int(e.id))
	if not g:
		return
	toys.fx(&"implode", [g.p + Vector3.UP, 2.0, Color("ff85dd"), 0.38])
	if g.ty == "moth" and e.wear == "kettle":
		var row: Dictionary = {"ty": "moth", "id": e.id, "pid": g.pid, "pos": g.p, "pap": g.pap, "s": e.s, "wear": "kettle"}
		_g.erase(int(e.id))
		_put_back(g)
		_come(row, 0.0)
	else:
		g.left = e.s
		_wear(g, e.wear)

func _wear(g: Guest, ty: String) -> void:
	if g.hat:
		g.hat.queue_free()
	g.hat = ToyModels.make(MODEL.get(ty, ty))
	g.node.add_child(g.hat)
	g.hat.scale = Vector3.ONE * float({"gary": 0.13, "bunny": 1.0, "kettle": 0.24}.get(ty, 0.32))
	g.hat.position.y = 1.86 if g.ty in ["monitor", "pal"] else 1.24

func _come(e: Dictionary, age: float) -> void:
	var ty: String = str(e.get("ty", ""))
	if ty == "moth" and e.get("wear") == "kettle":
		ty = "hybrid"
	var id: int = int(e.get("id", -1))
	if not MODEL.has(ty) or _g.has(id):
		return
	var g: Guest = (_spare[ty] as Array).pop_back()
	if g == null:
		g = Guest.new()
		g.ty = ty
		if ty in ["pal", "monitor"]:
			g.node = ToyModels.make(MODEL[ty])
			g.skin = ToyModels.meshes(g.node)
			for n: String in (LIMBS if ty == "pal" else ["paddle"]):
				g.parts.append(g.node.find_child(n, true, false) as Node3D)
		else:
			g.actor = ToyActor.make(MODEL[ty])
			g.node = g.actor
			g.skin = g.actor.skin
			if ty == "hybrid":
				for wing: String in ["wing_l", "wing_r"]:
					g.parts.append(g.node.find_child(wing, true, false) as Node3D)
		add_child(g.node)
	g.pid = int(e.get("pid", -1))
	g.pap = bool(e.get("pap", false))
	g.left = float(e.get("s", 12.0))
	g.t = age
	g.out = -1.0
	g.act = 9.0
	g.look = 0.0
	g.yaw = toys.yaw_of(g.pid)
	g.p = e["pos"] if e.get("pos") is Vector3 else toys.pos_of(g.pid) + Vector3(0, 1.0, 0)
	g.to = g.p
	g.to_yaw = g.yaw
	_g[id] = g
	if e.has("wear") and ty != "hybrid":
		_wear(g, e.wear)
	if g.actor:
		g.actor.play("fly", 0.0, true, 0.0)
	Toy.set_all(g.skin, &"fade", 1.0)
	if age <= 0.0:
		if ty == "pal":
			toys.fx(&"smoke", [g.p, Color("52745f"), 4, 0.6, 0.5])
			toys.fx(&"ring", [g.p + Vector3(0, 0.06, 0), 1.3, Color("82ffd2"), 0.6])
		else:
			toys.fx(&"burst", [g.p + Vector3(0, 0.6, 0), Color("c79bff"), 20, 4.0, 0.14])

func _bye(id: int) -> void:
	var g: Guest = _g.get(id)
	if g and g.out < 0.0:
		g.out = 0.0

func _zap(e: Dictionary) -> void:
	var g: Guest = _g.get(int(e["id"]))
	var to: Vector3 = e["pos"]
	if g:
		g.act = 0.0
		g.aim = atan2(to.x - g.p.x, to.z - g.p.z)
		g.actor.play("cast", 0.7, true)
		var lamp: Vector3 = g.actor.at_bone("head", Vector3(0.0, 0.35, 0.1))
		toys.fx(&"flare", [lamp, Color("ffd873"), 0.7])
		toys.fx(&"lightning", [lamp, to + Vector3(0, 0.8, 0), Color("ffce5a"), {"width": 0.085, "branches": 4, "hit": true}])
	toys.fx(&"pop", [to + Vector3(0, 0.7, 0), float(Data.row("cards", "moth").get("radius", 2.2)) * 0.6, Color("ffc04a"), 0.3])
	toys.fx(&"ring", [to + Vector3(0, 0.05, 0), float(Data.row("cards", "moth").get("radius", 2.2)), Color("ffce65"), 0.35])
	toys.shake(to, 0.12, 12.0)
	toys.sound("cardZap", to, 0.7, randf_range(1.0, 1.2))

func _spit(e: Dictionary) -> void:
	var g: Guest = _g.get(int(e["id"]))
	var to: Vector3 = e["pos"]
	if g:
		g.act = 0.0
		g.aim = atan2(to.x - g.p.x, to.z - g.p.z)
		var d: Drop = _drops[_drop]
		_drop = (_drop + 1) % _drops.size()
		d.on = true
		d.t = 0.0
		g.actor.play("spit", 0.9, true, 0.05)
		d.from = g.actor.at_bone("jaw", Vector3(0.0, 0.0, 0.3))
		d.to = to
		_wet = _flight + 0.2
	toys.sound("cardSpit", g.p if g else to, 0.8, randf_range(0.92, 1.1))

func _splash(p: Vector3) -> void:
	var r: float = float(Data.row("cards", "kettle").get("radius", 2.8))
	toys.fx(&"explosion", [p + Vector3(0, 0.4, 0), r, Color("ff9a35"), 0.6, {"chunks": 0, "soot": false, "smoke": Color("dfe4f2")}])
	toys.fx(&"burst", [p + Vector3(0, 0.3, 0), Color("e8b06a"), 14, 7.0, 0.15])
	toys.fx(&"decal", [p, Color("7a4526"), r * 0.5, 3.0])
	toys.shake(p, 0.12, 12.0)

func tick(frame: float) -> void:
	_tick_tea(frame)
	if _g.is_empty():
		return
	_gone.clear()
	for id: int in _g:
		var g: Guest = _g[id]
		g.owed += frame
		if g.owed < 0.03 and (g.ty == "pal" or not toys.mine(g.pid)): # my own move every frame, everybody else's thirty times a second
			continue
		var dt: float = g.owed
		g.owed = 0.0
		g.t += dt
		g.left -= dt
		g.act += dt
		g.look -= dt
		if g.look <= 0.0 and g.actor:
			g.look = 0.25
			g.n = _count(g)
			g.room = toys.headroom(toys.pos_of(g.pid), 7.0)
		if g.out < 0.0 and (g.left < -1.0 or not toys.known(g.pid) and g.ty != "pal"):
			g.out = 0.0
		if g.out >= 0.0:
			g.out += dt
			if g.out >= LEAVE:
				_gone.append(id)
				continue
		g.node.visible = true
		match g.ty:
			"moth", "hybrid": _moth(g, dt)
			"monitor":
				var facing: Vector3 = toys.pos_of(g.pid) - g.p
				g.yaw = lerp_angle(g.yaw, atan2(facing.x, facing.z), damp(9.0, dt))
				g.node.transform = Transform3D(Basis(Vector3.UP, g.yaw).scaled(Vector3.ONE * _size(g)), g.p)
				_turn(g.parts[0], Vector3(0, 0, 0.13 * sin(g.t * 4.0)))
			"kettle": _kettle(g, dt)
			"pal": _pal(g, dt)
	for id: int in _gone:
		_put_back(_g[id])
		_g.erase(id)

static func _size(g: Guest) -> float:
	var s: float = maxf(0.02, pop(g.t / 0.4))
	return s * (1.0 - smooth(g.out / LEAVE) if g.out >= 0.0 else 1.0)

static func _turn(n: Node3D, r: Vector3) -> void:
	if n:
		n.rotation = r

func _count(g: Guest) -> int: # how many of the same kind this owner already has: they line up
	var n: int = 0
	for id: int in _g:
		if _g[id] == g:
			return n
		if _g[id].ty == g.ty and _g[id].pid == g.pid:
			n += 1
	return n

## Front right of the owner, never across the crosshair. Watches what the owner watches, then what she zaps.
func _moth(g: Guest, dt: float) -> void:
	var n: int = g.n
	if g.ty == "hybrid":
		var flap: float = 0.7 * sin(g.t * 14.0)
		_turn(g.parts[0], Vector3(0, -flap, 0))
		_turn(g.parts[1], Vector3(0, flap, 0))
	var own: Vector3 = toys.pos_of(g.pid)
	var y: float = toys.yaw_of(g.pid)
	var side: float = 1.0 if n % 2 == 0 else -1.0
	var goal: Vector3 = own + toys.right_of(g.pid) * (2.3 + 0.7 * int(n / 2)) * side + Vector3(-sin(y), 0.0, -cos(y)) * (3.5 - 0.9 * int(n / 2))
	goal.y = own.y + minf(0.8, g.room - 1.6) + 0.14 * sin(ctx.time * 2.3 + n)
	if g.out >= 0.0:
		goal.y += 5.0 * g.out
	g.p = g.p.lerp(goal, damp(6.0, dt))
	var face: float = g.aim if g.act < 0.6 else (y if g.ty == "hybrid" else y + PI)
	g.yaw = lerp_angle(g.yaw, face, damp(10.0, dt))
	if g.act > 0.65:
		g.actor.play("fly" if g.t < 0.8 or g.out >= 0.0 else "idle", 0.0 if g.t < 0.8 else 0.9)
	g.actor.step(dt, ctx.camera, toys.mine(g.pid))
	var hit: float = maxf(0.0, 1.0 - g.act * 5.0)
	g.node.transform = Transform3D(Basis(Vector3.UP, g.yaw) * Basis(Vector3.RIGHT, 0.12 - 0.35 * hit) * Basis.from_scale(Vector3.ONE * _size(g) * (1.0 if g.pap else 0.85)), g.p)
	if hit > 0.0 or g.lit:
		g.lit = hit > 0.0
		Toy.set_all(g.skin, &"flash", Color(1.0, 0.85, 0.4, hit * 0.35))

## Circles between the owner and what is ahead, like a kite with a temper: half of every round passes through the picture, high up.
func _kettle(g: Guest, dt: float) -> void:
	var n: int = g.n
	var own: Vector3 = toys.pos_of(g.pid)
	var a: float = g.t * 1.25 + n * 2.1
	var y: float = toys.yaw_of(g.pid)
	var mid: Vector3 = own + Vector3(-sin(y), 0.0, -cos(y)) * 3.6
	var goal: Vector3 = mid + Vector3(cos(a) * 2.2, clampf(g.room - 2.2, 1.6, 2.5) + 0.2 * sin(g.t * 2.0), sin(a) * 2.2)
	if g.out >= 0.0:
		goal.y += 8.0 * g.out
	g.p = g.p.lerp(goal, damp(5.0, dt))
	var face: float = g.aim if g.act < 0.35 else atan2(-sin(a), cos(a))
	g.yaw = lerp_angle(g.yaw, face, damp(12.0, dt))
	if g.act > 0.85:
		g.actor.play("fly")
	g.actor.step(dt, ctx.camera, toys.mine(g.pid))
	g.node.transform = Transform3D(Basis(Vector3.UP, g.yaw) * Basis(Vector3.BACK, -0.25) * Basis.from_scale(Vector3.ONE * _size(g) * (0.72 if g.pap else 0.6)), g.p + Vector3(0, 0.5, 0))
	if int(g.t * 4.0) != int((g.t - dt) * 4.0): # always on the boil
		toys.fx(&"smoke", [g.actor.at_bone("jaw", Vector3(0.0, 0.05, 0.25)), Color("cfd6e6"), 1, 0.1, 0.35])

func _pal(g: Guest, dt: float) -> void:
	var was: Vector3 = g.p
	g.p = g.p.lerp(g.to, damp(9.0, dt))
	g.yaw = lerp_angle(g.yaw, g.to_yaw, damp(10.0, dt))
	var speed: float = (g.p - was).length() / maxf(dt, 0.001)
	var walk: float = sin(g.t * 11.0) * clampf(speed / 3.0, 0.0, 1.0)
	var bite: float = sin(clampf(g.act / 0.35, 0.0, 1.0) * PI)
	_turn(g.parts[0], Vector3(-0.25 * sin(g.t * 3.0) - bite * 0.9, 0, 0))
	_turn(g.parts[1], Vector3(0.25 * sin(g.t * 3.0) - bite * 0.9, 0, 0))
	_turn(g.parts[2], Vector3(walk * 0.8, 0, 0))
	_turn(g.parts[3], Vector3(-walk * 0.8, 0, 0))
	var rise: float = smooth(g.t / 0.9)
	var s: float = 1.0 - smooth(g.out / LEAVE) if g.out >= 0.0 else 1.0
	g.node.transform = Transform3D(Basis(Vector3.UP, g.yaw) * Basis(Vector3.RIGHT, bite * 0.35 - (1.0 - rise) * 1.1) * Basis.from_scale(Vector3.ONE * maxf(0.02, s)), g.p + Vector3(0, absf(walk) * 0.07 - (1.0 - rise) * 1.2, 0))

func _tick_tea(dt: float) -> void:
	if _wet <= 0.0:
		return
	_wet -= dt # one more round after the last drop, to clear the picture
	_tea.begin()
	for d: Drop in _drops:
		if not d.on:
			continue
		d.t += dt
		var k: float = d.t / _flight
		if k >= 1.0:
			d.on = false
			_splash(d.to)
			continue
		var p: Vector3 = d.from.lerp(d.to, k) + Vector3(0, sin(k * PI) * 1.1, 0)
		var way: Vector3 = (d.to - d.from) + Vector3(0, cos(k * PI) * 3.4, 0)
		toys.fx(&"trail", [p - way * minf(k, 0.05), p, Color("ffa23f"), 0.13, 0.26])
		_tea.put(Transform3D(Basis.looking_at(-way.normalized(), Vector3(0.01, 1, 0)), p))
	_tea.done()
