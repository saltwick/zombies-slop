class_name RiverView
extends Node3D
## What you see and hear of a current: foam that runs along, things that drift round, water that gurgles beside you. Any map with `currents` has it.
## The pushing is world/water_flow.gd.

const HEAR := 15.0
const CHECK := 0.4

class Drifter:
	extends RefCounted
	var node: Node3D
	var s: float
	var side: float                    # metres from the middle line
	var home: float
	var seed: float

class River:
	extends RefCounted
	var stream: WaterFlow.Stream
	var mat: ShaderMaterial
	var ice: PackedFloat32Array
	var things: Array[Drifter] = []
	var hum: int = 0

var ctx: Ctx
var rivers: Array[River] = []
var _dirty: bool = true
var _check: float = 0.0
var _y: float

func setup(c: Ctx) -> void:
	ctx = c
	name = "RiverView"
	_y = float(Data.row("attractions", "current").get("float_y", 0.0))
	for s: WaterFlow.Stream in ctx.player.mover.extra.flow.streams:
		rivers.append(_build(s))
	if rivers.is_empty():
		set_process(false)
		return
	ctx.on("surf", func(_e: Dictionary) -> void: _dirty = true)

func _build(s: WaterFlow.Stream) -> River:
	var r := River.new()
	r.stream = s
	r.ice.resize(128)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var n: int = ceili(s.long)
	for i: int in n:
		var row: Array = []
		for k: int in 2:
			var u: float = s.long * (i + k) / n
			var side: Vector2 = _aside(s, u) * (s.width * 0.5 - 0.1)
			var p: Vector2 = s.point(u)
			row.append([Vector3(p.x - side.x, s.level + 0.035, p.y - side.y), Vector2(0, u), u])
			row.append([Vector3(p.x + side.x, s.level + 0.035, p.y + side.y), Vector2(1, u), u])
		var up: bool = (row[1][0] - row[0][0]).cross(row[2][0] - row[0][0]).y > 0.0
		for v: int in ([0, 2, 1, 1, 2, 3] if up else [0, 1, 2, 1, 3, 2]):
			st.set_uv(row[v][1])
			st.set_uv2(Vector2(row[v][2] / s.long * 127.0, 0))
			st.add_vertex(row[v][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	r.mat = ctx.world.mats.make("stream")
	r.mat.set_shader_parameter("speed", s.speed)
	mi.material_override = r.mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var floats: Array = s.row.get("floats", [])
	for i: int in floats.size():
		var d := Drifter.new()
		d.node = ctx.world.props.model("float_" + str(floats[i]))
		d.s = s.long * (i + 0.35 * sin(i * 2.4)) / floats.size()
		d.seed = i * 1.7
		d.home = sin(i * 4.1) * s.width * 0.2
		d.side = d.home
		add_child(d.node)
		r.things.append(d)
	return r

## Unit vector across the stream, eased round the corners.
static func _aside(s: WaterFlow.Stream, u: float) -> Vector2:
	var d: Vector2 = (s.point(u + 1.2) - s.point(u - 1.2)).normalized()
	return Vector2(-d.y, d.x)

func _process(dt: float) -> void:
	_check -= dt
	if _dirty and _check <= 0.0:
		_check = CHECK
		_dirty = false
		_freeze()
	var ear: Vector3 = ctx.camera.global_position if ctx.camera else Vector3.ZERO
	var me: Vector3 = ctx.player.pos
	for r: River in rivers:
		var s: WaterFlow.Stream = r.stream
		_listen(r, ear)
		for d: Drifter in r.things:
			var at: Vector3 = d.node.position
			d.node.visible = at.distance_squared_to(ear) < 3000.0
			var ice: float = r.ice[clampi(int(d.s / s.long * 127.0), 0, 127)]
			d.s = fposmod(d.s + s.speed * dt * (1.0 - ice) * (0.85 + 0.15 * sin(d.seed)), s.long)
			var p: Vector2 = s.point(d.s)
			var across: Vector2 = _aside(s, d.s)
			var want: float = d.home + sin(ctx.time * 0.4 + d.seed) * 0.3
			if absf(me.y - s.level) < 1.6 and at.distance_squared_to(Vector3(me.x, at.y, me.z)) < 1.0: # makes way for me
				want = signf((p.x + across.x * d.side - me.x) * across.x + (p.y + across.y * d.side - me.z) * across.y) * s.width * 0.36
				d.side = move_toward(d.side, want, dt * 1.6)
			else:
				d.side = move_toward(d.side, want, dt * 0.35)
			var bob: float = (sin(ctx.time * 1.6 + d.seed) * 0.035) * (1.0 - ice)
			d.node.position = Vector3(p.x + across.x * d.side, s.level + _y + bob, p.y + across.y * d.side)
			d.node.rotation = Vector3(sin(ctx.time * 1.1 + d.seed) * 0.07 * (1.0 - ice), d.seed + d.s * 0.35, cos(ctx.time * 1.3 + d.seed) * 0.07 * (1.0 - ice))

func _listen(r: River, ear: Vector3) -> void:
	if ctx.audio == null:
		return
	var p: Vector2 = r.stream.point(r.stream.place(Vector2(ear.x, ear.z)))
	var at := Vector3(p.x, r.stream.level, p.y)
	var near: bool = at.distance_to(ear) < HEAR and ctx.playing()
	if near and r.hum == 0:
		r.hum = ctx.audio.loop("river_flow", {"pos": at})
	elif not near and r.hum != 0:
		ctx.audio.stop(r.hum, true)
		r.hum = 0
	elif r.hum != 0:
		ctx.audio.move(r.hum, at)

## Ice stands still.
func _freeze() -> void:
	for r: River in rivers:
		for i: int in r.ice.size():
			var p: Vector2 = r.stream.point(r.stream.long * i / 127.0)
			var at := Vector3(p.x, 0.0, p.y)
			at.y = ctx.grid.floor_at(Vector3(p.x, r.stream.level + 0.5, p.y))
			r.ice[i] = 1.0 if ctx.ground and str(ctx.ground.at(at).get("element", "")) == "ice" else 0.0
		r.mat.set_shader_parameter("ice", r.ice)
