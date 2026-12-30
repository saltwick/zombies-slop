extends Toy
## The smaller cards: welcome mats and what lives under them, parking clamps, second opinions, power bills, the empty wallet.

const CLAMPS := 40
const BILLS := 40
const LEADER := 0.075              # the sim strikes at once, so the bolt may not dawdle
const BILL_DOWN := 1.5            # the burnt notice sails down afterwards
const VOLT := Color("ffd23f")
const VIOLET := Color("a36afa")
const COIN := Color("ffc93c")
const MINT := Color("82ffd2")

class Mat:
	var node: Node3D
	var t: float = 0.0
	var floor_y: float = 0.0
	var arm: float = 0.6

class Boot:
	var node: Node3D
	var t: float = 9.0
	var y: float = 0.0

class Clamped:
	var zid: int
	var left: float
	var t: float = 0.0
	var p: Vector3

class Bill:
	var on: bool = false
	var from: Vector3
	var to: Vector3
	var t: float
	var spin: float

class Bob: # something small over somebody's head
	var node: Node3D
	var pid: int = -1
	var t: float = 9.0
	var life: float = 1.2

var _mats: Dictionary[int, Mat] = {}
var _busy: float = 1.0
var _boots: Array[Boot] = []
var _boot: int = 0
var _clamps: Dictionary[int, Clamped] = {}
var _clamp_crowd: ToyCrowd
var _bills: Array[Bill] = []
var _bill: int = 0
var _bill_crowd: ToyCrowd
var _hearts: Array[Bob] = []
var _wallets: Array[Bob] = []
var _gone: Array[int] = []

func ready_up() -> void:
	_clamp_crowd = ToyCrowd.make(ToyModels.mesh_of("clamp"), CLAMPS)
	_bill_crowd = ToyCrowd.make(ToyModels.mesh_of("bill"), BILLS)
	add_child(_clamp_crowd)
	add_child(_bill_crowd)
	for i: int in BILLS:
		_bills.append(Bill.new())
	for i: int in 3:
		var b := Boot.new()
		b.node = _own("boot")
		_boots.append(b)
	for list: Array in [[_hearts, "heart"], [_wallets, "wallet"]]:
		for i: int in 3:
			var b := Bob.new()
			b.node = _own(list[1])
			(list[0] as Array).append(b)
	ctx.on("cfx", _on_cfx)
	ctx.on("card", func(e: Dictionary) -> void:
		if str(e.get("c", "")) == "debt":
			_wallet(int(e.get("pid", -1))))

func _wallet(pid: int) -> void:
	if not toys.known(pid):
		return
	var at: Vector3 = toys.pos_of(pid) + toys.look_of(pid) * Vector3(1, 0, 1) * 1.9 + Vector3(0, 0.7, 0)
	_busy = maxf(_busy, 1.6)
	_bob(_wallets, pid, 1.35 if toys.mine(pid) else 1.1)
	toys.fx(&"flare", [at, COIN, 0.5])
	toys.fx(&"confetti", [at, 22, [COIN, Color("ffe9a0"), Color("7fd66b")]]) # the last coins and a few notes fly out of the wallet
	toys.fx(&"dust", [at, Color("a08fb5"), 3, 0.35, 0.18, 0.6])

func _own(id: String) -> Node3D:
	var n: Node3D = ToyModels.make(id)
	n.visible = false
	add_child(n)
	return n

func reset() -> void:
	for id: int in _mats:
		_mats[id].node.queue_free()
	_mats.clear()
	_clamps.clear()
	for b: Bill in _bills:
		b.on = false
	for b: Boot in _boots:
		b.t = 9.0
		b.node.visible = false
	for b: Bob in _hearts + _wallets:
		b.t = 9.0
		b.node.visible = false

func _bob(list: Array[Bob], pid: int, life: float) -> void:
	var b: Bob = list[0]
	for q: Bob in list:
		if q.t > b.t:
			b = q
	b.pid = pid
	b.t = 0.0
	b.life = life

func _on_cfx(e: Dictionary) -> void:
	_busy = 5.0
	match str(e.get("a", "")):
		"wallet": _wallet(int(e.get("pid", -1)))
		"mat": _lay(int(e["id"]), e["pos"], float(e.get("yaw", 0.0)), bool(e.get("pap", false)), true)
		"now":
			for m: Variant in e.get("mats", []):
				if m is Dictionary:
					_lay(int(m["id"]), m["pos"], float(m.get("yaw", 0.0)), bool(m.get("pap", false)), false)
		"snap": _snap(e)
		"clear", "end":
			if e["a"] == "clear":
				_clamps.clear()
			for id: Variant in e.get("ids", []):
				if _mats.has(int(id)):
					_mats[int(id)].node.queue_free()
					_mats.erase(int(id))
		"clamp": _clamp(e)
		"heal", "ready": _heal(e)
		"bill": _post(e)

# ---- welcome mat ----
func _lay(id: int, at: Vector3, yaw: float, pap: bool, fresh: bool) -> void:
	if _mats.has(id):
		return
	var m := Mat.new()
	m.node = CardFaces.card(false)
	m.node.visible = true
	m.node.rotation.x = PI * 0.5
	m.arm = float(Data.row("cards", "mat").get("arm", 0.6))
	m.t = 0.0 if fresh else 9.0
	add_child(m.node)
	m.floor_y = at.y
	m.node.position = at + Vector3(0, 0.02, 0)
	m.node.rotation.y = yaw + PI
	m.node.scale = Vector3.ONE * (1.35 if pap else 1.1)
	_mats[id] = m
	if fresh:
		toys.fx(&"smoke", [at, Color("c79a5e"), 4, 0.5, 0.5])

func _snap(e: Dictionary) -> void:
	var at: Vector3 = e["pos"]
	var m: Mat = _mats.get(int(e.get("id", -1)))
	if m:
		m.node.queue_free()
		_mats.erase(int(e["id"]))
	var b: Boot = _boots[_boot]
	_boot = (_boot + 1) % _boots.size()
	b.t = 0.0
	b.y = at.y
	b.node.position = at
	b.node.rotation.y = randf() * TAU
	b.node.visible = true
	var r: float = float(e.get("r", 5.0))
	toys.fx(&"explosion", [at + Vector3(0, 0.6, 0), r * 0.8, Color("ff9a2e"), 1.0])
	toys.fx(&"shockwave", [at + Vector3(0, 0.1, 0), r * 1.1, Color("ff8ac4"), 0.5])
	toys.fx(&"dust", [at, Color("c79a5e"), 6, r * 0.3, 0.55])
	toys.sound("gumBoing", at, 1.2, 0.7)
	toys.shake(at, 0.35)

# ---- parking enforcement ----
func _clamp(e: Dictionary) -> void:
	var fresh: bool = e.has("pos")
	if fresh:
		toys.fx(&"ring", [e["pos"] + Vector3(0, 0.1, 0), float(e.get("r", 6.5)), VIOLET, 0.55])
	for row: Array in e.get("ids", []):
		var z: ZView = ctx.zombies.get(int(row[0]))
		if z == null or _clamps.size() >= CLAMPS:
			continue
		var c := Clamped.new()
		c.zid = z.id
		c.left = float(row[1])
		c.p = z.pos
		c.t = -randf() * 0.18 if fresh else 0.2
		if not fresh:
			c.left += c.t
		_clamps[z.id] = c

# ---- second opinion ----
func _heal(e: Dictionary) -> void:
	var pid: int = int(e.get("q", e.get("pid", -1)))
	if not toys.known(pid):
		return
	_bob(_hearts, pid, 1.6)
	var p: Vector3 = toys.pos_of(pid)
	if toys.mine(pid):
		toys.fx(&"shockwave", [p + Vector3(0, 0.05, 0), 3.0, MINT, 0.6])
		toys.fx(&"rise", [p, MINT, 18, 1.4])
	else:
		toys.fx(&"pillar", [p, MINT, 0.9, 6.0, 0.8])
	toys.fx(&"burst", [p + Vector3(0, 1.0, 0), Color("ff8fc4"), 16, 3.0, 0.12])
	if str(e["a"]) == "heal":
		toys.fx(&"beam", [toys.hand_of(int(e["pid"])), p + Vector3(0, 0.8, 0), MINT, 0.45, 0.16])

# ---- unpaid power bill ----
## A small thunderhead of its own over everybody on the list, a bolt out of each, and the notice, burnt, comes down last.
func _post(e: Dictionary) -> void:
	var pts: Array = e.get("pts", [])
	if pts.is_empty():
		return
	var mid := Vector3.ZERO
	var i: int = 0
	for to: Vector3 in pts:
		mid += to / pts.size()
		var high: float = clampf(toys.headroom(to, 7.4) - 0.5, 2.6, 6.9)
		var top: Vector3 = to + Vector3(randf_range(-0.5, 0.5), high, randf_range(-0.5, 0.5))
		var lead: float = LEADER + 0.045 * mini(i, 6) + randf() * 0.03
		toys.fx(&"cloud", [top + Vector3.UP * 0.35, 0.95 if i < 5 else 0.7, VOLT, lead])
		toys.fx(&"lightning", [top, to + Vector3(0, 0.75, 0), VOLT, {"lead": lead, "hit": i < 6, "width": 0.17 if i < 4 else 0.12, "branches": 5 if i < 5 else 3, "life": 0.5}])
		var b: Bill = _bills[_bill]
		_bill = (_bill + 1) % BILLS
		b.on = true
		b.from = top
		b.to = to
		b.t = -lead - 0.12
		b.spin = randf() * TAU
		i += 1
	toys.fx(&"glare", [Color("fff3b0"), 0.34, 0.24])
	toys.fx(&"ring", [mid + Vector3(0, 0.05, 0), 9.0, VOLT, 0.55])
	toys.shake(mid, 0.6, 26.0)
	toys.sound("cardZap", mid, 1.2, 0.8)
	toys.sound("cardZap", mid, 0.8, 1.2)

func tick(dt: float) -> void:
	_busy -= dt
	if _busy <= 0.0 and _clamps.is_empty(): # nothing happened for a while: all is still
		return
	for id: int in _mats:
		var m: Mat = _mats[id]
		if m.t < 1.5: # drops flat, then opens its eyes
			m.t += dt
			m.node.position.y = m.floor_y + 0.024 + 0.26 * (1.0 - smooth(m.t / 0.25))
	for b: Boot in _boots:
		if b.t < 1.3:
			b.t += dt
			var up: float = pop(b.t / 0.16) if b.t < 0.75 else 1.0 - smooth((b.t - 0.75) / 0.5)
			b.node.scale = Vector3(1.05, maxf(0.02, 1.15 * up * (1.0 + 0.12 * sin(b.t * 30.0) * exp(-b.t * 5.0))), 1.05) * _modest(b.node.global_position)
			b.node.visible = b.t < 1.25
	_tick_clamps(dt)
	_tick_bills(dt)
	_tick_bobs(_hearts, dt)
	_tick_bobs(_wallets, dt)

## Smaller within arm's reach, so that nothing of mine stands between me and a zombie.
func _modest(at: Vector3) -> float:
	return clampf(ctx.camera.global_position.distance_to(at) * 0.36, 0.25, 1.0)

func _tick_clamps(dt: float) -> void:
	if _clamps.is_empty() and _clamp_crowd.n == 0:
		return
	_clamp_crowd.begin()
	_gone.clear()
	for id: int in _clamps:
		var c: Clamped = _clamps[id]
		var was: float = c.t
		c.t += dt
		var z: ZView = ctx.zombies.get(c.zid)
		if z:
			c.p = z.pos
		if (z == null or c.t > c.left) and c.left < 90.0:
			c.left = 99.0
			c.t = 100.0 # bursts open
			toys.fx(&"sparks", [c.p + Vector3(0, 0.3, 0), VIOLET, 5])
			was = c.t
		if c.t > 100.25:
			_gone.append(id)
			continue
		if was < 0.12 and c.t >= 0.12:
			toys.sound("cardClamp", c.p, 0.5, randf_range(0.9, 1.3))
			toys.fx(&"sparks", [c.p + Vector3(0, 0.25, 0), Color("ffd385"), 9])
			toys.fx(&"flare", [c.p + Vector3(0, 0.35, 0), Color("ffc35a"), 0.4])
			toys.fx(&"dust", [c.p + Vector3(0, 0.1, 0), Color("8f86a8"), 3, 0.35, 0.2, 0.55])
		if c.t < 0.0:
			continue
		var s: float = maxf(0.02, (z.radius / 0.45 if z else 1.0) * 1.15)
		var drop: float = (1.0 - minf(1.0, c.t / 0.12)) * 1.6
		s *= clampf(ctx.camera.global_position.distance_to(c.p) * 0.5 - 0.35, 0.3, 1.0) # not a signpost in my face
		if c.t >= 100.0:
			s *= maxf(0.02, 1.0 - (c.t - 100.0) * 4.0)
		var rattle: float = 0.07 * sin(ctx.time * 23.0 + id) * float(int(ctx.time * 1.3 + id * 0.37) % 3 == 0)
		_clamp_crowd.put(Transform3D(Basis(Vector3.UP, (z.yaw if z else 0.0) + rattle) * Basis(Vector3.BACK, rattle * 0.6) * Basis.from_scale(Vector3.ONE * s), c.p + Vector3(0, drop, 0)))
	_clamp_crowd.done()
	for id: int in _gone:
		_clamps.erase(id)

func _tick_bills(dt: float) -> void:
	var any: bool = false
	for b: Bill in _bills:
		any = any or b.on
	if not any and _bill_crowd.n == 0:
		return
	_bill_crowd.begin()
	for b: Bill in _bills:
		if not b.on:
			continue
		var was: float = b.t
		b.t += dt
		if b.t < 0.0:
			continue
		var k: float = b.t / BILL_DOWN
		if k >= 1.0:
			b.on = false
			continue
		var side := Vector3(cos(b.spin), 0.0, sin(b.spin))
		var p: Vector3 = b.from.lerp(b.to + Vector3(0, 0.1, 0), k * k * 0.35 + k * 0.65) + side * sin(b.t * 5.0) * 0.5
		if int(was * 7.0) != int(b.t * 7.0) and k < 0.6: # still smouldering
			toys.fx(&"sparks", [p, Color("ff8a2a"), 1])
		_bill_crowd.put(Transform3D(Basis.from_euler(Vector3(sin(b.t * 5.0) * 0.9, b.spin + b.t * 2.0, cos(b.t * 5.0) * 0.6)).scaled(Vector3.ONE * 0.55 * smooth((1.0 - k) * 5.0) * _modest(p)), p))
	_bill_crowd.done()

func _tick_bobs(list: Array[Bob], dt: float) -> void:
	for b: Bob in list:
		if b.t >= b.life:
			continue
		b.t += dt
		b.node.visible = b.t < b.life and toys.known(b.pid) and not (list == _hearts and toys.mine(b.pid) and b.t > 0.9)
		if not b.node.visible:
			continue
		var k: float = b.t / b.life
		if toys.mine(b.pid) and list == _wallets:
			var wobble: float = sin(b.t * 14.0)
			var size: float = maxf(0.01, 0.48 * pop(b.t / 0.26) * smooth((1.0 - k) * 5.0))
			var basis := Basis(Vector3.BACK, wobble * 0.09).scaled(Vector3(size, size * (1.0 - 0.07 * wobble), size))
			b.node.global_transform = ctx.camera.global_transform * Transform3D(basis, Vector3(0.08, 0.035 + 0.06 * absf(wobble), -1.14))
			continue
		var at: Vector3 = toys.pos_of(b.pid) + Vector3(0, 2.0 + 0.5 * k, 0)
		if toys.mine(b.pid): # my own chest is where I cannot look: show it low in front
			at = ctx.camera.global_transform * Vector3(-0.42, -0.42 + 0.2 * k, -1.1)
		var beat: float = 1.0 + 0.16 * maxf(0.0, sin(b.t * 14.0)) if list == _hearts else 1.0
		var cam: Vector3 = ctx.camera.global_position - at
		b.node.transform = Transform3D(Basis(Vector3.UP, atan2(cam.x, cam.z)).scaled(Vector3.ONE * maxf(0.02, (0.3 if toys.mine(b.pid) else 0.7) * pop(b.t / 0.2) * beat * smooth((1.0 - k) * 6.0))), at)
