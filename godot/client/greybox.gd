extends Node3D
## The world and the crowd as grey boxes, straight from the MapGrid. Draws only what no other module took over:
## walls and floors while ctx.world is empty, zombies while ctx.crowd is empty, a text line while ctx.hud is empty.
## Also the honest picture of what the collision thinks: `--greybox` forces it on.

const KIND_COLORS := {"walker": Color("6d8f5a"), "runner": Color("b08a3c"), "brute": Color("8a3c3c"), "hound": Color("5a5a8f"), "spitter": Color("4f9f8a"), "boss": Color("a02060"), "llama": Color("e080c0"), "dummy": Color("d0d070"), "heart": Color("ff2040")}

var ctx: Ctx
var _doors: Dictionary = {}
var _crowd: MultiMesh
var _line: Label
var _boxes: MultiMeshInstance3D

func setup(c: Ctx) -> void:
	ctx = c
	if ctx.world == null or Args.has("greybox"):
		_light()
		_build()
		ctx.on("g", func(_g: Dictionary) -> void: _show_doors())
	if ctx.crowd == null:
		_crowd = MultiMesh.new()
		_crowd.transform_format = MultiMesh.TRANSFORM_3D
		_crowd.use_colors = true
		var cap := CapsuleMesh.new()
		cap.radius = 0.5
		cap.height = 1.0
		cap.radial_segments = 10
		cap.rings = 4
		cap.material = _mat(Color.WHITE, true)
		_crowd.mesh = cap
		_crowd.instance_count = 256
		_crowd.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = _crowd
		mi.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
		add_child(mi)
	if ctx.hud == null:
		var layer := CanvasLayer.new()
		add_child(layer)
		_line = Label.new()
		_line.position = Vector2(12, 150)
		layer.add_child(_line)
		var cross := ColorRect.new()
		cross.size = Vector2(4, 4)
		cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
		layer.add_child(cross)

static func _mat(c: Color, vertex: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.vertex_color_use_as_albedo = vertex
	m.vertex_color_is_srgb = vertex
	m.roughness = 0.9
	return m

func _light() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("2a3446")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("aab4d0")
	env.environment.ambient_light_energy = 0.45
	env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.6
	add_child(sun)

func _build() -> void:
	var g: MapGrid = ctx.grid
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i: int in g.width * g.depth:
		for s: int in range(g.cell_first[i], g.cell_first[i] + g.cell_count[i]):
			_span(st, g, i, s)
	for p: int in g.prim_type.size():
		if g.prim_block[p] < 0:
			_prim(st, g, p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(Color.WHITE, true)
	(mi.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(mi)
	for id: String in g.doors:
		var d: Dictionary = g.doors[id]
		var size: Vector3 = d["size"] if d.get("size") is Vector3 else Vector3(2, 3, 2)
		_doors[id] = _box(d["pos"] + Vector3(0, size.y * 0.5, 0), size, Color("7a4a2a"), "%s\n%s" % [d.get("label", id), d.get("cost", "")])
	for id: String in g.windows:
		_box(g.windows[id]["pos"] + Vector3(0, 1.2, 0), Vector3(1.0, 0.2, 1.0), Color("3f6f9f"), "")
	for it: Dictionary in g.items.values():
		var extra: String = str(it.get("weapon", it.get("perk", it.get("power", it.get("crate", "")))))
		_box(it["pos"] + Vector3(0, 0.6, 0), Vector3(0.7, 1.2, 0.7), Color.from_hsv(float(hash(it["kind"]) % 100) / 100.0, 0.5, 0.8), "%s %s" % [it["kind"], extra])
	_show_doors()

func _corner(g: MapGrid, s: int, u: float, v: float) -> float:
	return g.span_floor[s] + g.span_rise[s] * [0.0, u, 1.0 - u, v, 1.0 - v][g.span_dir[s]]

func _span(st: SurfaceTool, g: MapGrid, i: int, s: int) -> void:
	var x: float = (i % g.width) * 2.0
	var z: float = (i / g.width) * 2.0
	var tone: float = 0.42 + 0.06 * float((i % g.width + i / g.width) % 2)
	var c := Color(tone, tone, tone).lerp(Color.from_hsv(fmod(g.span_room[s] * 0.37, 1.0), 0.5, 0.6), 0.35)
	var y: Array[float] = [_corner(g, s, 0, 0), _corner(g, s, 1, 0), _corner(g, s, 1, 1), _corner(g, s, 0, 1)]
	_quad(st, Vector3(x, y[0], z), Vector3(x + 2, y[1], z), Vector3(x + 2, y[2], z + 2), Vector3(x, y[3], z + 2), c)
	var top: float = minf(g.span_ceil[s], g.span_floor[s] + 5.0)
	var sides: Array = [[-1, 0, 0, 3], [1, 0, 1, 2], [0, -1, 0, 1], [0, 1, 3, 2]]
	var at: Array[Vector3] = [Vector3(x, 0, z), Vector3(x + 2, 0, z), Vector3(x + 2, 0, z + 2), Vector3(x, 0, z + 2)]
	for side: Array in sides:
		var nx: int = i % g.width + side[0]
		var nz: int = i / g.width + side[1]
		var up: float = top
		if nx >= 0 and nz >= 0 and nx < g.width and nz < g.depth:
			var n: int = nz * g.width + nx
			for t: int in range(g.cell_first[n], g.cell_first[n] + g.cell_count[n]):
				if g.span_floor[t] < g.span_floor[s] + 2.5 and g.span_ceil[t] > g.span_floor[s] + 0.5:
					up = minf(up, g.span_floor[t]) # an open side: at most a step up
		var a: Vector3 = at[side[2]]
		var b: Vector3 = at[side[3]]
		if up > minf(y[side[2]], y[side[3]]) + 0.02:
			_quad(st, Vector3(a.x, y[side[2]], a.z), Vector3(b.x, y[side[3]], b.z), Vector3(b.x, up, b.z), Vector3(a.x, up, a.z), c.darkened(0.25 if up < top else 0.45))

func _prim(st: SurfaceTool, g: MapGrid, p: int) -> void:
	var o: int = p * 8
	var f: PackedFloat32Array = g.prim_f
	var lo: float = f[o + 6]
	var hi: float = f[o + 7]
	var pts: Array[Vector2] = []
	match g.prim_type[p]:
		MapGrid.P_BOX:
			pts = [Vector2(f[o], f[o + 1]), Vector2(f[o + 2], f[o + 1]), Vector2(f[o + 2], f[o + 3]), Vector2(f[o], f[o + 3])]
		MapGrid.P_CYL:
			for k: int in 8:
				pts.append(Vector2(f[o], f[o + 1]) + Vector2.from_angle(k * TAU / 8.0) * f[o + 2])
		_:
			var ax := Vector2(f[o + 4], f[o + 5])
			var az := Vector2(-ax.y, ax.x)
			var m := Vector2(f[o], f[o + 1])
			pts = [m - ax * f[o + 2] - az * f[o + 3], m + ax * f[o + 2] - az * f[o + 3], m + ax * f[o + 2] + az * f[o + 3], m - ax * f[o + 2] + az * f[o + 3]]
	hi = minf(hi, lo + 6.0)
	for k: int in pts.size():
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[(k + 1) % pts.size()]
		_quad(st, Vector3(a.x, lo, a.y), Vector3(b.x, lo, b.y), Vector3(b.x, hi, b.y), Vector3(a.x, hi, a.y), Color("8a7a5a"))
	for k: int in range(1, pts.size() - 1):
		for q: Vector2 in [pts[0], pts[k], pts[k + 1]]:
			st.set_color(Color("a89a70"))
			st.add_vertex(Vector3(q.x, hi, q.y))

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_color(color)
		st.add_vertex(v)

func _box(at: Vector3, size: Vector3, color: Color, text: String) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	(mi.mesh as BoxMesh).size = size
	mi.material_override = _mat(color)
	mi.position = at
	add_child(mi)
	if text != "":
		var l := Label3D.new()
		l.text = text
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.pixel_size = 0.004
		l.position.y = size.y * 0.5 + 0.25
		l.visibility_range_end = 14.0
		mi.add_child(l)
	return mi

func _show_doors() -> void:
	for id: String in _doors:
		_doors[id].visible = not ctx.grid.open.has(id)

func _process(_dt: float) -> void:
	if ctx == null:
		return
	if _crowd:
		var n: int = 0
		for z: ZView in ctx.zombies.values():
			if n >= 256:
				break
			var b := Basis(Vector3.UP, z.yaw).scaled(Vector3(z.radius * 2.0, z.height, z.radius * 2.0) * z.scale)
			_crowd.set_instance_transform(n, Transform3D(b, z.pos + Vector3(0, z.height * z.scale * 0.5, 0)))
			_crowd.set_instance_color(n, KIND_COLORS.get(z.type, Color.GRAY))
			n += 1
		_crowd.visible_instance_count = n
	if _line:
		var me: Dictionary = ctx.me
		var t: Dictionary = ctx.interact.target if ctx.interact else {}
		var ask: String = "" if t.is_empty() else "[%s] %s  %s" % [Controls.label("interact"), Data.text(t["prompt"]["key"], t["prompt"]["vars"]), t["prompt"]["cost"] if t["prompt"]["cost"] else ""]
		_line.text = "round %s  left %s  points %s  hp %s  speed %.1f  zombies %d\n%s\n%s" % [ctx.G.get("round"), ctx.G.get("left"), me.get("points"), me.get("hp"), ctx.player.mover.flat_speed(), ctx.zombies.size(), App.debug_line(), ask]
