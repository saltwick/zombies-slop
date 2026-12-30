class_name ToysRig
extends GunsRig
## The guns rig plus client/toys and teammates that stand around. For tests/test_toyclient_*.gd.

class Ctx8:
	extends GunsRig.FakeCtx
	func row(id: int) -> Dictionary:
		for r: Dictionary in G["players"]:
			if int(r["id"]) == id:
				return r
		return {}

class Mate: # as much of a RemotePlayer as the toys ask for
	extends Node3D
	func arm_point(side: float, fist: bool) -> Vector3:
		return global_position + Vector3(0.3 * side, 1.2, -0.4 if fist else 0.0)

var toys: Toys

func start(mates: int = 0) -> void:
	ctx = Ctx8.new()
	setup()
	for i: int in mates:
		var q := PView.new()
		q.id = i + 2
		q.pos = Vector3(i * 1.2 - 4.0, 0.0, 1.0)
		q.body = Mate.new()
		q.body.position = q.pos
		ctx.scene.add_child(q.body)
		ctx.players[q.id] = q
		(ctx.G["players"] as Array).append({"id": q.id})
	toys = Toys.new()
	ctx.scene.add_child(toys)
	toys.set_process(false)
	toys.setup(ctx)

func run(secs: float) -> void:
	var t: float = 0.0
	while t < secs - 1e-5:
		step(1.0 / 60.0)
		toys.update(1.0 / 60.0)
		t += 1.0 / 60.0

func hear(ev: String, e: Dictionary) -> void:
	ctx.emit(ev, e.merged({"k": ev}))

func zombie(id: int, at: Vector3, type: String = "walker") -> ZView:
	var z: ZView = super(id, at, type)
	z.state = E.ZS.CHASE
	return z
