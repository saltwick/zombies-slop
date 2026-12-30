class_name GunScraps
extends Node3D
## Spent shells, buckshot hulls, goose feathers. One MultiMesh per kind, a ring of slots each, no nodes per piece.

const COUNT := 48
const KINDS: Array[String] = ["brass", "hull", "feather"]

class Pool:
	var mm: MultiMesh
	var next: int = 0
	var pos := PackedVector3Array()
	var vel := PackedVector3Array()
	var spin := PackedVector3Array()
	var life := PackedFloat32Array()
	var floor_y := PackedFloat32Array()
	var alive: int = 0

var ctx
var _pools: Array[Pool] = []

func setup(ctx_) -> void:
	ctx = ctx_
	for kind: String in KINDS:
		var p := Pool.new()
		p.mm = MultiMesh.new()
		p.mm.transform_format = MultiMesh.TRANSFORM_3D
		p.mm.mesh = _mesh(kind)
		p.mm.instance_count = COUNT
		p.mm.visible_instance_count = 0
		for a: Variant in [p.pos, p.vel, p.spin, p.life, p.floor_y]:
			a.resize(COUNT)
		var n := MultiMeshInstance3D.new()
		n.multimesh = p.mm
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.custom_aabb = AABB(Vector3(-500, -100, -500), Vector3(1000, 200, 1000))
		add_child(n)
		_pools.append(p)

static func _mesh(kind: String) -> Mesh:
	var path: String = GunModels.ARMS + {"brass": "shell_rifle", "hull": "shell_shotgun"}.get(kind, "") + ".glb"
	if ResourceLoader.exists(path):
		var root: Node = (load(path) as PackedScene).instantiate()
		var found: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
		var mesh: Mesh = (found[0] as MeshInstance3D).mesh.duplicate() if found.size() == 1 else null
		root.free()
		if mesh:
			for i: int in mesh.get_surface_count():
				mesh.surface_set_material(i, GunLook.material(mesh.surface_get_material(i), {}, false))
			return mesh
	match kind:
		"hull":
			return PrimKit.new().tube(Color("d8372c"), 0, 0, 0, 0.011, 0.045).tube(Color("e7b04a"), 0, 0, 0.026, 0.0125, 0.014).mesh(PrimKit.paint())
		"feather":
			return PrimKit.new().ball(Color("fff4d9"), 0, 0, 0, 0.042, 0.008, 0.143).mesh(PrimKit.paint())
	return PrimKit.new().tube(Color("ffc760"), 0, 0, 0, 0.0065, 0.026, -1.0, 7).tube(Color("c98a34"), 0, 0, 0.014, 0.0075, 0.004, -1.0, 7).mesh(PrimKit.paint())

func throw_shell(kind: String, o: Vector3, v: Vector3) -> void:
	_put(_pools[1 if kind == "hull" else 0], o, v, 2.2)

func throw_feather(o: Vector3, v: Vector3) -> void:
	_put(_pools[2], o, v, 2.6)

func _put(p: Pool, o: Vector3, v: Vector3, life: float) -> void:
	var i: int = p.next
	p.next = (i + 1) % COUNT
	p.pos[i] = o
	p.vel[i] = v
	p.spin[i] = Vector3(randf() * TAU, randf() * TAU, 0.0)
	p.life[i] = life
	p.floor_y[i] = (ctx.grid.floor_at(o) if ctx.grid else 0.0) + 0.012
	p.mm.visible_instance_count = COUNT
	p.alive = COUNT

func update(dt: float) -> void:
	for k: int in _pools.size():
		var p: Pool = _pools[k]
		if p.alive == 0:
			continue
		var alive: int = 0
		var feather: bool = k == 2
		for i: int in COUNT:
			var life: float = p.life[i]
			if life <= 0.0:
				p.mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0.0, -50.0, 0.0)))
				continue
			alive += 1
			life -= dt
			p.life[i] = life
			var v: Vector3 = p.vel[i]
			var o: Vector3 = p.pos[i] + v * dt
			v.y -= (2.2 if feather else 10.0) * dt
			if feather:
				v *= exp(-dt * 1.8)
				v.x += sin(life * 7.0 + i) * dt * 1.5
			var turn: Vector3 = p.spin[i]
			if o.y < p.floor_y[i]:
				o.y = p.floor_y[i]
				v = Vector3(v.x * 0.5, absf(v.y) * 0.35 if absf(v.y) > 0.5 else 0.0, v.z * 0.5)
				turn.x *= 0.3
			elif not (v.y == 0.0):
				turn += Vector3(9.0, 13.0, 0.0) * dt * (0.25 if feather else 1.0)
			p.vel[i] = v
			p.pos[i] = o
			p.spin[i] = turn
			var size: float = clampf(life * 4.0, 0.001, 1.0) * (1.0 if feather else 0.62) # brass next to the lens reads bigger than it is
			p.mm.set_instance_transform(i, Transform3D(Basis.from_euler(turn).scaled(Vector3.ONE * size), o))
		p.alive = alive
		if alive == 0:
			p.mm.visible_instance_count = 0
