extends Toy
## The lure and the two hunters issued by Summons. Live and join rows use the
## same id and remaining time. A zero duration is the permanent pet goose.
## Cutouts and storm clouds belong to their spell schools.

class Guest:
	var body: Node3D
	var kind: String
	var goal: Vector3
	var yaw := 0.0
	var age := 0.0
	var left := INF
	var next := 0.0
	var landed := false

var guests: Dictionary[int, Guest] = {}
var _bread: ArrayMesh
var _bees: ArrayMesh
var _gone: Array[int] = []

func ready_up() -> void:
	ctx.on("summon", _summon)
	ctx.on("pets", _move)

func reset() -> void:
	for g: Guest in guests.values():
		g.body.queue_free()
	guests.clear()
	_gone.clear()

func _summon(e: Dictionary) -> void:
	var id := int(e.id)
	var g: Guest = guests.get(id)
	if e.a == "end":
		if g:
			g.left = minf(g.left, 0.18)
		return
	var kind := str(e.what)
	if kind not in ["bread", "goose", "bees"]:
		return
	var secs := float(e.secs)
	if not g:
		g = Guest.new()
		g.kind = kind
		match kind:
			"bread":
				if not _bread:
					_bread = _loaf()
				var loaf := MeshInstance3D.new()
				loaf.mesh = _bread
				g.body = loaf
				# Lay it across the line of fire, with the scored side up.
				var toward: Vector3 = ctx.player.pos - e.pos
				g.yaw = atan2(toward.x, toward.z)
				g.body.rotation.y = g.yaw
				if secs < float(Data.row("signatures","famas").effects[0].secs) - 0.1:
					g.age = 0.6
					g.landed = true
			"goose":
				var bird := CharRig.make(["goose"], ctx.world, 1.1)
				bird.play("idle", 0.0)
				g.body = bird
			"bees":
				if not _bees:
					_bees = WonderMeshes.bees(36)
					var mat := ShaderMaterial.new()
					mat.shader = preload("res://client/toys/shaders/bees.gdshader")
					_bees.surface_set_material(0, mat)
				var swarm := MeshInstance3D.new()
				swarm.mesh = _bees
				swarm.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
				swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				swarm.set_instance_shader_parameter("size", clampf(e.r * 0.55, 0.8, 1.55))
				g.body = swarm
		add_child(g.body)
		g.body.position = e.pos
		guests[id] = g
	g.goal = e.pos
	g.left = secs if secs > 0.0 else INF

func _move(e: Dictionary) -> void:
	for row: Array in e.v:
		var g: Guest = guests.get(int(row[0]))
		if g:
			g.goal = row[1]
			g.yaw = float(row[2]) + PI # rig faces +Z, the host measures yaw from -Z

func tick(dt: float) -> void:
	if guests.is_empty():
		return
	for id: int in guests:
		var g: Guest = guests[id]
		g.age += dt
		g.left -= dt
		var body := g.body
		if g.left <= 0.0:
			body.queue_free()
			_gone.append(id)
			continue
		var size := smooth(minf(g.left, g.age) / 0.18)
		body.scale = Vector3.ONE * maxf(0.001, size)
		match g.kind:
			"bread": _warm(g)
			"goose": _waddle(g, dt)
			"bees":
				body.position = body.position.lerp(g.goal + Vector3.UP * 0.85, damp(14.0, dt))
				if g.age >= g.next:
					toys.sound("beeswarm", body.position, 0.36)
					g.next = g.age + 0.72
	for id: int in _gone:
		guests.erase(id)
	_gone.clear()

func _warm(g: Guest) -> void:
	var t := minf(1.0, g.age / 0.36)
	var bounce := clampf((g.age - 0.36) / 0.24, 0.0, 1.0)
	g.body.position.y = g.goal.y + 1.2 * (1.0 - t * t) + 0.18 * sin(bounce * PI)
	g.body.rotation.z = -0.48 * (1.0 - t) + 0.13 * sin(bounce * PI)
	if not g.landed and t >= 1.0:
		g.landed = true
		toys.fx(&"burst", [g.goal + Vector3.UP * 0.12, Color("f6af48"), 9, 1.9, 0.06])
	if g.landed and g.age >= g.next:
		var at := g.goal + Vector3.UP * 0.52 + g.body.basis.x * sin(g.age * 7.0) * 0.32
		toys.fx(&"smoke", [at, Color("fff1d1"), 2, 0.07, 0.24])
		g.next = g.age + 0.13

func _waddle(g: Guest, dt: float) -> void:
	var bird := g.body as CharRig
	var gap := bird.position.distance_squared_to(g.goal)
	bird.position = g.goal if gap > 64.0 else bird.position.lerp(g.goal, damp(13.0, dt))
	bird.rotation.y = lerp_angle(bird.rotation.y, g.yaw, damp(16.0, dt))
	if gap > 0.04:
		bird.play("run")
	elif g.age >= g.next:
		var feeding := false
		for z: ZView in ctx.zombies.values():
			if z.pos.distance_squared_to(g.goal) < 2.25:
				feeding = true
				break
		bird.play("attack" if feeding else "idle", 0.08, feeding)
		g.next = g.age + 0.5
	bird.advance(dt)

## One baked mesh. A dark bottom crust, a golden crown, five diagonal cuts
## through to the crumb and two little eyes peeking over the toasted edge.
static func _loaf() -> ArrayMesh:
	var kit := PrimKit.new()
	kit.ball(Color("873712"),0,0.23,0,0.89,0.226,0.375)
	kit.ball(Color("d96619"),0,0.28,0,0.91,0.245,0.394)
	kit.ball(Color("ffa936"),0,0.33,0,0.86,0.245,0.368)
	var cut := SphereMesh.new()
	cut.radius = 1.0
	cut.height = 2.0
	cut.radial_segments = 12
	cut.rings = 6
	for i: int in range(-2,3):
		var x := i * 0.265
		var y := 0.565 - x*x*0.23
		var basis := Basis(Vector3.FORWARD,x*0.42) * Basis(Vector3.UP,0.43)
		kit.add(cut,Color("aa441a"),Transform3D(basis.scaled_local(Vector3(0.084,0.05,0.255)),Vector3(x,y-0.026,0)))
		kit.add(cut,Color("ffed99"),Transform3D(basis.scaled_local(Vector3(0.059,0.044,0.22)),Vector3(x,y-0.008,0.01)))
	for sign_: float in [-1.0,1.0]:
		kit.ball(Color("432235"),0.153*sign_,0.306,0.384,0.049,0.069,0.027)
		kit.ball(Color.WHITE,0.153*sign_-0.012,0.331,0.409,0.014)
		kit.ball(Color("ff8056"),0.268*sign_,0.267,0.376,0.055,0.026,0.012)
	return kit.mesh(ToyModels.paint)
