class_name IceWallView
extends Node3D
## Ice Wall: rough blocks that shoot out of the ground one after the other. Every block is a bundle of splinters in one MultiMesh; the shader
## (shaders/ice_block.gdshader) lets it rise, cracks it, drops the outer pieces when its health goes and lights it from behind. Fed by the sim's `wall` events.

const BLOCKS := 40
const KINDS := 3
const COLD := Color("bfeaff")

class Block:
	var i: int
	var pos: Vector3
	var w: float
	var h: float
	var y: float
	var hp: float = 1.0
	var slot: int = -1
	var born: float

class Wall:
	var id: int
	var yaw: float
	var thick: float
	var end: float
	var blocks: Dictionary = {}
	var spikes: bool = false
	var fall_t: float = -1.0
	var fall_secs: float = 1.0
	var fall_dir: Vector3
	var drip: float = 0.0

var ab: SpellCasting
var vfx: SpellVfx
var walls: Dictionary[int, Wall] = {}
var _mesh: Array[MultiMesh] = []
var _used: Array[PackedByteArray] = []
var _ghost := MultiMesh.new()
var _ghost_t: float = -1.0
var _dying: Array = []        # [wall, block, when it began, seconds]: solid no more, but still melting

func setup(a: SpellCasting) -> void:
	ab = a
	vfx = a.vfx
	name = "IceWall"
	var mat: ShaderMaterial = vfx.material("ice_block")
	for k: int in KINDS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _bundle(k)
		mm.instance_count = BLOCKS
		for i: int in BLOCKS:
			mm.set_instance_transform(i, FireLines.NONE)
		mm.custom_aabb = AABB(Vector3.ONE * -512, Vector3.ONE * 1024)
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = mat
		add_child(n)
		_mesh.append(mm)
		var free := PackedByteArray()
		free.resize(BLOCKS)
		_used.append(free)
	_ghost.transform_format = MultiMesh.TRANSFORM_3D
	_ghost.use_custom_data = true
	_ghost.mesh = BoxMesh.new()
	_ghost.instance_count = 8
	_ghost.visible_instance_count = 0
	_ghost.custom_aabb = AABB(Vector3.ONE * -512, Vector3.ONE * 1024)
	var g := MultiMeshInstance3D.new()
	g.multimesh = _ghost
	g.material_override = vfx.material("ice_ghost", 2)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	ab.ctx.on("wall", _on_wall)

## A block 1 wide, 1 high, 1 thick: thick splinters side by side that lean a little, smaller ones at the foot. UV2.x = the share of health at which a piece
## falls off (0 = never).
static func _bundle(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21 + kind
	var put := func(foot: Vector3, dir: Vector3, high: float, wide: float, blunt: float, falls: float) -> void:
		st.set_uv2(Vector2(falls, 0.0))
		SpellShapes.shard(st, foot, dir.normalized(), high, wide, rng.randf(), blunt)
	put.call(Vector3(-0.24, -0.12, 0.02), Vector3(-0.03 + 0.03 * kind, 1, 0.03), 1.12 - 0.05 * kind, 0.36, 0.75, 0.0)
	put.call(Vector3(0.25, -0.12, -0.02), Vector3(0.05, 1, -0.03), 1.02 + 0.06 * kind, 0.35, 0.8, 0.0)
	put.call(Vector3(0.02, -0.12, 0.14), Vector3(0.02, 1, 0.10), 0.86, 0.30, 0.6, 0.34)
	put.call(Vector3(-0.05, -0.12, -0.16), Vector3(-0.06, 1, -0.10), 0.80, 0.30, 0.6, 0.42)
	put.call(Vector3(-0.44, -0.1, 0.12), Vector3(-0.10, 1, 0.12), rng.randf_range(0.5, 0.7), 0.20, 0.3, 0.62)
	put.call(Vector3(0.44, -0.1, -0.10), Vector3(0.12, 1, -0.10), rng.randf_range(0.45, 0.72), 0.20, 0.3, 0.68)
	for i: int in 9: # the foot: frozen splash
		var a: float = i * TAU / 9.0 + rng.randf() * 0.4
		var out := Vector3(cos(a) * 0.52, -0.05, sin(a) * 0.62)
		put.call(out, Vector3(cos(a) * 0.55, 1, sin(a) * 0.75), rng.randf_range(0.10, 0.26), rng.randf_range(0.07, 0.12), 0.0, 0.86 if i % 2 else 0.0)
	st.generate_normals()
	return st.commit()

# ---- the preview: only I see it ----
## blocks = the rows a `wall add` would bring; ok = it can stand there.
func preview(blocks: Array, yaw: float, thick: float, ok: bool) -> void:
	_ghost_t = 0.06
	var n: int = mini(blocks.size(), 8)
	var b := Basis(Vector3.UP, yaw)
	for i: int in n:
		var q: Dictionary = blocks[i]
		var h: float = float(q["h"])
		_ghost.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(float(q["w"]) * 0.97, h, thick)), (q["pos"] as Vector3) + Vector3.UP * h * 0.5))
		_ghost.set_instance_custom_data(i, Color(1.0 if ok else 0.0, float(q["w"]), h, thick))
	_ghost.visible_instance_count = n

# ---- the sim ----
func _on_wall(e: Dictionary) -> void:
	var id: int = int(e.get("id", 0))
	var w: Wall = walls.get(id)
	match str(e.get("a", "")):
		"add": _add(e)
		"list":
			reset()
			for row: Dictionary in e.get("list", []):
				_add(row)
		"hit":
			if w and w.blocks.has(int(e.get("i", -1))):
				_hurt(w, w.blocks[int(e["i"])], float(e.get("share", 0.5)))
		"break":
			if w and w.blocks.has(int(e.get("i", -1))):
				_break(w, w.blocks[int(e["i"])], str(e.get("how", "hit")))
				if w.blocks.is_empty():
					walls.erase(id)
		"shards":
			var at: Vector3 = e["pos"]
			vfx.whose(ab.mine(e))
			ab.looks.spikes(at, float(e.get("r", 2.0)) * 0.7, 0.35)
			for i: int in vfx.count(22.0):
				var d: Vector3 = SpellVfx._ball()
				d.y = absf(d.y) * 0.5
				vfx.chip(at + Vector3.UP * 1.0, d * randf_range(7.0, 12.0), randf_range(0.08, 0.17), COLD, 0.7, at.y, 2.6, 0.5)
			ab.sound("ice_wall_break", at)
		"fall":
			if w:
				w.fall_t = 0.0
				w.fall_secs = maxf(0.2, float(e.get("secs", 0.9)))
				w.fall_dir = e.get("dir", Vector3.FORWARD)
				ab.sound("ice_wall_fall", (w.blocks.values()[0] as Block).pos if not w.blocks.is_empty() else Vector3.INF)

func _add(e: Dictionary) -> void:
	var w := Wall.new()
	w.id = int(e["id"])
	w.yaw = float(e.get("yaw", 0.0))
	w.thick = float(e.get("thick", 0.8))
	w.spikes = e.get("spikes", false)
	var age: float = float(e.get("age", 0.0))
	w.end = ab.clock + float(e.get("ttl", 12.0)) - age
	walls[w.id] = w
	var rise: float = float(e.get("rise", 0.5))
	var rows: Array = e.get("blocks", [])
	for q: Dictionary in rows:
		var b := Block.new()
		b.i = int(q["i"])
		b.pos = q["pos"]
		b.w = float(q["w"])
		b.h = float(q["h"])
		b.y = float(q.get("y", 0.0))
		b.hp = float(q.get("hp", 1.0)) if float(q.get("hp", 1.0)) <= 1.0 else 1.0
		b.born = ab.clock + b.i * 0.05 - age
		var k: int = b.i % KINDS
		b.slot = _used[k].find(0)
		if b.slot < 0:
			continue
		_used[k][b.slot] = 1
		w.blocks[b.i] = b
		_place(w, b)
		if age < 0.5:
			vfx.whose(int(e.get("pid", 0)) == ab.ctx.my_id)
			vfx.later(b.i * 0.05, _erupt.bind(w, b))
	if not rows.is_empty() and age < 0.5:
		ab.shake(rows[rows.size() / 2]["pos"], 0.35, 12.0)
	if rise <= 0.0:
		return

func _place(w: Wall, b: Block, tip: float = 0.0) -> void:
	var turn := Basis(Vector3.UP, w.yaw + (PI if b.i % 2 else 0.0))
	var t := Transform3D(turn.scaled_local(Vector3(b.w * 1.03, b.h + b.y, w.thick * 1.05)), b.pos - Vector3.UP * b.y)
	if tip > 0.0:
		var ax: Vector3 = Vector3.UP.cross(w.fall_dir).normalized()
		var edge: Vector3 = b.pos + w.fall_dir * w.thick * 0.5
		var r := Basis(ax, tip)
		t = Transform3D(r * t.basis, edge + r * (t.origin - edge))
	_mesh[b.i % KINDS].set_instance_transform(b.slot, t)
	_mesh[b.i % KINDS].set_instance_custom_data(b.slot, Color(b.born, 1.0 - b.hp, float((w.id * 7 + b.i * 3) % 23) / 23.0, 1.0 if w.spikes else 0.0))

## It breaks through the floor.
func _erupt(w: Wall, b: Block) -> void:
	if not w.blocks.has(b.i):
		return
	vfx.mark(SpellVfx.Mark.FROST, SpellVfx.Pal8.FROST, b.pos, b.w * 1.3, 11.0)
	for i: int in vfx.count(5.0):
		var a: float = randf() * TAU
		var out := Vector3(cos(a), 0.0, sin(a))
		vfx.bit(SpellVfx.SMOKE, 0, b.pos + out * 0.4 + Vector3.UP * 0.15, out * randf_range(1.2, 3.2) + Vector3.UP * randf_range(0.4, 1.6), 0.2, randf_range(0.55, 0.95), randf_range(0.8, 1.5), 0.0, 2.6, 1.0, Color(0.70, 0.86, 0.95, 0.5), 1.0)
	for i: int in vfx.count(7.0):
		var a: float = randf() * TAU
		vfx.chip(b.pos + Vector3.UP * 0.1, Vector3(cos(a) * randf_range(1.0, 3.0), randf_range(2.5, 6.0), sin(a) * randf_range(1.0, 3.0)), randf_range(0.07, 0.18), COLD, randf_range(0.8, 1.4), b.pos.y, 1.5, 0.3)
	ab.sound("ice_wall_rise", b.pos, 0.9, 0.88 + 0.05 * b.i)

func _hurt(w: Wall, b: Block, k: float) -> void:
	var was: float = b.hp
	b.hp = k
	_place(w, b)
	vfx.whose(true)
	var mid: Vector3 = b.pos + Vector3.UP * b.h * randf_range(0.3, 0.7)
	for i: int in vfx.count(3.0 + 14.0 * maxf(0.0, was - k)):
		var d: Vector3 = SpellVfx._ball()
		vfx.chip(mid + d * 0.35, d * randf_range(1.0, 2.6) + Vector3.UP, randf_range(0.05, 0.14), COLD, randf_range(0.7, 1.3), b.pos.y, 1.4, 0.3)
	vfx.smoke(mid, 0.6, Color("c3dfee"), 2.0, 0.8, 0.0)
	ab.sound("ice_wall_crack", mid, 0.8, 1.1 - 0.25 * (1.0 - k))

func _free(b: Block) -> void:
	_mesh[b.i % KINDS].set_instance_transform(b.slot, FireLines.NONE)
	_used[b.i % KINDS][b.slot] = 0

## It runs down into its own puddle: lower, a bit wider at the foot, in the end only a wet patch.
func _melting() -> void:
	for i: int in range(_dying.size() - 1, -1, -1):
		var w: Wall = _dying[i][0]
		var b: Block = _dying[i][1]
		var k: float = (ab.clock - float(_dying[i][2])) / float(_dying[i][3])
		if k >= 1.0:
			_free(b)
			_dying.remove_at(i)
		elif k > 0.0:
			var thin: float = 1.0 - 0.45 * k * k
			var turn := Basis(Vector3.UP, w.yaw + (PI if b.i % 2 else 0.0))
			var high: float = maxf(0.02, 1.0 - k * k * (3.0 - 2.0 * k))
			_mesh[b.i % KINDS].set_instance_transform(b.slot, Transform3D(turn.scaled_local(Vector3(b.w * 1.03 * thin, (b.h + b.y) * high, w.thick * 1.05 * (thin + 0.3 * k))), b.pos - Vector3.UP * b.y * high))
			if randf() < 0.35 * vfx.many and vfx.near(b.pos, 28.0):
				vfx.whose(true)
				var side := Vector3(randf_range(-0.5, 0.5) * b.w, b.h * high * randf(), (0.5 if randf() < 0.5 else -0.5) * w.thick)
				vfx.chip(b.pos + Basis(Vector3.UP, w.yaw) * side, Vector3.DOWN * 0.6, randf_range(0.03, 0.07), Color("8fd3f2"), 0.7, b.pos.y, 1.3, 0.0)

func _break(w: Wall, b: Block, how: String) -> void:
	w.blocks.erase(b.i)
	if how in ["end", "melt"]:
		_dying.append([w, b, ab.clock + (0.09 * b.i if how == "end" else 0.0), 1.5 if how == "end" else 0.8])
	else:
		_free(b)
	vfx.whose(true)
	var up: Vector3 = Vector3.UP
	var foot: Vector3 = b.pos
	if how == "fall": # it lies along the ground now
		up = w.fall_dir
		foot += w.fall_dir * w.thick * 0.5 + Vector3.UP * 0.3
	var melt: bool = how in ["end", "melt"]
	for i: int in vfx.count(4.0 if melt else 20.0):
		var at: Vector3 = foot + up * b.h * randf() + SpellVfx._ball() * b.w * 0.35
		var d: Vector3 = SpellVfx._ball()
		d.y = absf(d.y)
		var push: float = 5.0 if how == "smash" or how == "fall" else 2.4
		vfx.chip(at, d * randf_range(0.6, 1.0) * push, randf_range(0.10, 0.34), COLD, randf_range(0.9, 1.7), b.pos.y, 1.3, 0.25)
	for i: int in vfx.count(5.0 if melt else 6.0):
		var at: Vector3 = foot + up * b.h * randf()
		if melt: # steam
			vfx.bit(SpellVfx.SMOKE, 0, at, Vector3(randf_range(-0.4, 0.4), randf_range(1.2, 2.4), randf_range(-0.4, 0.4)), 0.25, randf_range(0.8, 1.3), randf_range(1.2, 2.2), 0.5, 0.8, 1.0, Color(0.78, 0.86, 0.9, 0.42), 1.0)
		else:
			vfx.bit(SpellVfx.SMOKE, 0, at, SpellVfx._ball() * 1.6, 0.25, randf_range(0.7, 1.1), randf_range(0.7, 1.3), -0.3, 2.0, 1.0, Color(0.72, 0.87, 0.96, 0.45), 1.0)
	if melt:
		vfx.mark(SpellVfx.Mark.SPLAT, SpellVfx.Pal8.FROST, b.pos, b.w * 1.1, 5.0, Vector3.UP, Color("4f9cc4"))
		ab.sound("ice_wall_melt", b.pos, 0.6 if how == "end" else 0.9)
	else:
		ab.sound("ice_wall_break", b.pos, 0.9)
		ab.shake(b.pos, 0.4 if how == "fall" else 0.12, 9.0)

func tick(dt: float) -> void:
	if _ghost_t >= 0.0:
		_ghost_t -= dt
		if _ghost_t < 0.0:
			_ghost.visible_instance_count = 0
	_melting()
	for w: Wall in walls.values():
		if w.fall_t >= 0.0:
			w.fall_t += dt
			var k: float = minf(1.0, w.fall_t / w.fall_secs)
			for b: Block in w.blocks.values():
				_place(w, b, k * k * PI * 0.49 + 0.001)
			continue
		w.drip -= dt
		if w.drip <= 0.0 and not w.blocks.is_empty(): # cold air runs down off it
			w.drip = 0.14 / maxf(0.4, vfx.many)
			var b: Block = w.blocks.values()[randi() % w.blocks.size()]
			if vfx.near(b.pos, 28.0):
				var side: Vector3 = Basis(Vector3.UP, w.yaw) * Vector3(randf_range(-0.5, 0.5) * b.w, 0.0, (0.55 if randf() < 0.5 else -0.55) * w.thick)
				vfx.whose(true)
				vfx.bit(SpellVfx.SMOKE, 0, b.pos + side + Vector3.UP * b.h * randf_range(0.1, 0.6), side.normalized() * 0.5 + Vector3.DOWN * 0.45, 0.16, randf_range(0.45, 0.7), randf_range(1.2, 1.9), 0.0, 1.1, 1.0, Color(0.60, 0.80, 0.92, 0.22), 1.0)

func reset() -> void:
	for d: Array in _dying:
		_free(d[1])
	_dying.clear()
	for w: Wall in walls.values():
		for b: Block in w.blocks.values():
			_mesh[b.i % KINDS].set_instance_transform(b.slot, FireLines.NONE)
			_used[b.i % KINDS][b.slot] = 0
	walls.clear()
	_ghost.visible_instance_count = 0
