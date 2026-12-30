extends Toy
## The Landlord. A tenement that climbs out of the floor in front of you, raises both fists, brings them down when the rent is due and sinks
## back into the paperwork. You look between his arms at what is behind him: he stands to the far side of the crowd.

const SINK := 1.1
const CONTACT := 0.83              # of the slam clip: seconds until the fists are down
const DUST := Color("c4b39c")
const MANY := 2

class Visit:
	var node: ToyActor
	var on: bool = false
	var t: float = 0.0
	var pos: Vector3
	var yaw: float
	var size: float
	var wait: float
	var hit: bool = false
	var dust: float = 0.0

var _v: Array[Visit] = []
var _linger: float = 1.6

func ready_up() -> void:
	_linger = float((Data.t("card_rules").get("rent", {}) as Dictionary).get("linger", 1.6))
	ctx.on("cfx", func(e: Dictionary) -> void:
		if str(e.get("a", "")) == "rent":
			_come(e)
		elif e.get("a") == "clear":
			reset())

func reset() -> void:
	for v: Visit in _v:
		v.on = false
		v.node.visible = false

func _make() -> Visit:
	var v := Visit.new()
	v.node = ToyActor.make("landlord")
	add_child(v.node)
	_v.append(v)
	return v

func _come(e: Dictionary) -> void:
	var v: Visit = null
	for q: Visit in _v:
		if not q.on:
			v = q
	if v == null:
		v = _make() if _v.size() < MANY else _v[0]
	v.on = true
	v.t = 0.0
	v.hit = false
	v.dust = 0.0
	v.pos = e["pos"]
	v.yaw = float(e.get("yaw", 0.0))
	v.wait = float(e.get("wait", 2.6))
	v.size = clampf((float(e.get("h", 9.0)) - 0.15) / 9.3, 0.36, 1.0)
	v.node.visible = true
	v.node.play("rise", v.wait - CONTACT, true, 0.0)
	toys.fx(&"ring", [v.pos + Vector3(0, 0.1, 0), 4.5 * v.size, Color("c79bff"), 0.9])
	toys.shake(v.pos, 0.3, 40.0)

func tick(dt: float) -> void:
	for v: Visit in _v:
		if v.on:
			_act(v, dt)

func _act(v: Visit, dt: float) -> void:
	v.t += dt
	var t: float = v.t
	var end: float = v.wait + _linger
	if t > end + SINK:
		v.on = false
		v.node.visible = false
		return
	var rise: float = v.wait - CONTACT
	var after: float = maxf(0.0, t - v.wait)
	var moving: bool = t < rise * 0.6 or t > end
	if t >= end:
		if v.node.clip != "rise back":
			v.node.play_back("rise", SINK)
	elif t >= rise:
		v.node.play("slam" if after < 1.6 - CONTACT else "idle")
	v.node.step(dt, ctx.camera)
	# shivers while he pushes through the boards, jolts when the fists land. He faces back to the caster: yaw is the caster's, models look along +Z
	var tremble: float = 0.05 if moving else 0.0
	var jolt: float = exp(-after * 7.0) * sin(after * 38.0) * 0.05 if v.hit else 0.0
	v.node.transform = Transform3D(Basis(Vector3.UP, v.yaw) * Basis(Vector3.RIGHT, jolt) * Basis.from_scale(Vector3.ONE * v.size), v.pos + Vector3(sin(t * 47.0) * tremble, 0.0, cos(t * 53.0) * tremble))
	v.dust -= dt
	if moving and v.dust <= 0.0:
		v.dust = 0.12
		var a: float = randf() * TAU
		toys.fx(&"dust", [v.pos + Vector3(cos(a) * 2.4, 0.15, sin(a) * 1.7) * v.size, DUST, 2, 0.5, 0.6 * v.size])
		toys.shake(v.pos, 0.07, 30.0)
	if not v.hit and t >= v.wait:
		_slam(v)

func _slam(v: Visit) -> void:
	v.hit = true
	var f := Vector3(sin(v.yaw), 0, cos(v.yaw))
	var at: Vector3 = v.pos + f * 3.2 * v.size + Vector3(0, 0.1, 0)
	for i: int in 4:
		toys.fx(&"shockwave", [at, (5.0 + 5.5 * i) * maxf(0.7, v.size), [Color("fff1c3"), Color("ff9a3c"), Color("c79bff"), Color("ffb730")][i], 0.5 + 0.17 * i])
	toys.fx(&"glare", [Color("ffe9b8"), 0.4, 0.35])
	toys.fx(&"shine", [at + Vector3.UP * 2.0, Color("ffcf86"), 11.0, 26.0, 0.6])
	for s: float in [-1.0, 1.0]:
		var q: Vector3 = at + Vector3(cos(v.yaw), 0, -sin(v.yaw)) * s * 2.4 * v.size
		toys.fx(&"rubble", [q + Vector3(0, 0.3, 0), 5.0 * v.size, Color("a5574a"), 12])
		toys.fx(&"dust", [q, DUST, 9, 2.1 * v.size, 1.0 * v.size, 1.3])
	toys.fx(&"decal", [at, Color("302345"), 3.4 * v.size, 8.0])
	toys.fx(&"confetti", [at + Vector3(0, 1.5, 0), 40]) # receipts
	toys.sound("cardRentHit", at, 1.4)
	toys.shake(at, 1.0, 45.0)
