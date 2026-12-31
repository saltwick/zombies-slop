extends VBoxContainer
## A model on a turntable with triangle count, LODs and its animation list. Drag to turn it.

var _view: SubViewport
var _pivot: Node3D
var _cam: Camera3D
var _anim: AnimationPlayer
var _info: Label
var _anims: HFlowContainer
var _spin: bool = true
var _drag: bool = false

static func make(node: Node3D, size_: Vector2, info: String = "") -> VBoxContainer:
	var v: VBoxContainer = (load("res://ui/dev/dev_viewer.gd") as GDScript).new()
	v.build(node, size_, info)
	return v

static func gun(id: String, inst: Dictionary, size_: Vector2) -> Control:
	# A detached build owns the gun prototypes, even after leaving mid-load.
	if App._loading or App._retired:
		return Ui.gap(size_.x, size_.y)
	return make(GunModels.make(id, inst), size_, "" if GunModels.has_model(id) else "no new model, stand-in")

## Triangles of every mesh under a node.
static func tris(node: Node) -> int:
	var sum: int = 0
	var list: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		list.append(node)
	for m: MeshInstance3D in list:
		if m.mesh == null:
			continue
		for i: int in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(i)
			var idx: int = a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else 0
			sum += (idx if idx > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return sum

func build(node: Node3D, size_: Vector2, info: String) -> void:
	add_theme_constant_override("separation", 3)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size = size_
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.gui_input.connect(_on_input)
	add_child(box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	box.add_child(_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Pal.NIGHT_UP
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.74, 0.85)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, -0.6, 0.0)
	sun.light_energy = 1.2
	_view.add_child(sun)
	_pivot = Node3D.new()
	_view.add_child(_pivot)
	_pivot.add_child(node)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_view.add_child(_cam)
	var b: AABB = bounds(node)
	node.position = -b.get_center()
	var long: float = maxf(maxf(b.size.x, b.size.z), 0.05)
	var aspect: float = 3.0 if size_.x <= 0.0 else size_.x / size_.y
	var half: float = tan(deg_to_rad(_cam.fov) * 0.5)
	var dist: float = maxf(long * 0.58 / (half * aspect), maxf(b.size.y, 0.05) * 0.58 / half) + long * 0.3
	_cam.position = Vector3(0.0, dist * 0.22, dist)
	_cam.look_at_from_position(_cam.position, Vector3.ZERO)
	_cam.near = dist * 0.02
	_cam.far = dist * 10.0
	_pivot.rotation.y = -PI * 0.5 if b.size.z > b.size.x else 0.35
	var players: Array = node.find_children("*", "AnimationPlayer", true, false)
	_anim = players[0] if not players.is_empty() else null
	var names: PackedStringArray = _anim.get_animation_list() if _anim else PackedStringArray()
	_info = Ui.label("%d triangles, %.2f x %.2f x %.2f m, %d animations%s" % [tris(node), b.size.x, b.size.y, b.size.z, names.size(), "" if info == "" else ", " + info], "Note")
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_info)
	if not names.is_empty():
		_anims = HFlowContainer.new()
		for n: String in names:
			var btn := Button.new()
			btn.text = "%s %.1fs" % [n, _anim.get_animation(n).length]
			btn.focus_mode = Control.FOCUS_NONE
			btn.pressed.connect(func() -> void:
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
				_anim.play(n))
			_anims.add_child(btn)
		add_child(_anims)
		_anim.play.call_deferred(names[0])

static func bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first: bool = true
	var list: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		list.append(root)
	for n: MeshInstance3D in list:
		if n.mesh == null:
			continue
		var t := Transform3D.IDENTITY
		var at: Node = n
		while at != root and at is Node3D:
			t = (at as Node3D).transform * t
			at = at.get_parent()
		var b: AABB = t * n.mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
		_spin = false
	elif e is InputEventMouseMotion and _drag:
		_pivot.rotation.y += e.relative.x * 0.012
		_pivot.rotation.x = clampf(_pivot.rotation.x + e.relative.y * 0.008, -0.9, 0.9)

func _process(dt: float) -> void:
	if _spin and _pivot:
		_pivot.rotation.y += dt * 0.6
