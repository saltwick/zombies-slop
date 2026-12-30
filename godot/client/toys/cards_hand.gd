extends Toy
## Only my tray has faces. Friends see only the number of card backs.
var _faces: CardFaces
var _cards: Array[MeshInstance3D] = []
var _pages: Array[MeshInstance3D] = []
var _digits: Array[MeshInstance3D] = []
var _fly: MeshInstance3D
var _tray: Node3D
var _revision: int = -1
var _time: float = 2.0
var _trap: bool
var _under: bool

func ready_up() -> void:
	_faces = CardFaces.new()
	add_child(_faces)
	_faces.setup()
	_tray = Node3D.new()
	ctx.camera.add_child(_tray)
	for list: Array in [_cards, _pages, _digits]:
		var count: int = Data.row("cards", "rent").count
		if is_same(list, _cards):
			count = Data.row("card_rules", "deck").max_hand2
		elif is_same(list, _digits):
			count = 2
		for i: int in count:
			var piece: MeshInstance3D = CardFaces.card(true)
			_tray.add_child(piece)
			list.append(piece)
	_fly = CardFaces.card(true)
	_tray.add_child(_fly)
	ctx.on("card_local", _launch)

func reset() -> void:
	_tray.visible = false
	_time = 2.0
	_revision = -1

func _exit_tree() -> void:
	if is_instance_valid(_tray):
		_tray.queue_free()
	CardFaces.forget()

func _launch(e: Dictionary) -> void:
	_time = 0.0
	_trap = e.trap
	_under = e.under
	_fly.set_instance_shader_parameter(&"cell", float(CardFaces.index(e.c)))
	_fly.set_instance_shader_parameter(&"ink", CardFaces.ink(e.c))

func _seat(card: MeshInstance3D, at: Vector3, height: float, cell: int, face: bool = true) -> void:
	card.visible = true
	card.position = at
	card.scale = Vector3.ONE * height
	card.rotation.y = 0.0 if face else PI
	card.set_instance_shader_parameter(&"cell", float(cell))

func _show(k: WeaponKind) -> void:
	var n: int = k.hand.size()
	var front: int = k.index()
	for i: int in _cards.size():
		var card: MeshInstance3D = _cards[i]
		card.visible = i < n
		if i < n:
			var id: String = k.hand[(front + i) % n].c
			var side: int = (i + 1) / 2 * (-1 if i % 2 == 0 else 1)
			# Reserve the front width, then share the space left between the box and rim.
			var pitch := minf(0.106, 0.218 / maxf(1.0, n - 1))
			var center := 0.052 - (0.5 * pitch if n % 2 == 0 else 0.0)
			var x := center + side * pitch + signi(side) * (0.051 - pitch * 0.5)
			var height := minf(0.136, pitch * 1.68)
			var at := Vector3(x, 0.055 if i == 0 else 0.011, 0.053 - absf(side) * 0.007)
			_seat(card, at, 0.142 if i == 0 else height, CardFaces.index(id))
			card.rotation.z = -side * 0.052
			card.set_instance_shader_parameter(&"locked", float(not k.playable(id)))
			card.set_instance_shader_parameter(&"shine", 0.96 if i == 0 else 0.0)
			card.set_instance_shader_parameter(&"ink", CardFaces.ink(id))
	for i: int in _pages.size():
		var page: MeshInstance3D = _pages[i]
		page.visible = i < k.pages
		if page.visible:
			_seat(page, Vector3(0.03 + (i - 2) * 0.044, -0.076, 0.038), 0.05, CardFaces.index("rent"))
			page.rotation.z = 0.06 * (2 - i)
	for i: int in 2:
		var number: int = k.left / 10 if i == 0 else k.left % 10
		_seat(_digits[i], Vector3(-0.18 + i * 0.028, 0.005, 0.076), 0.039, 13 + number)

func tick(dt: float) -> void:
	var w: Weapons = ctx.weapons
	_tray.visible = w != null and w.view.visible and w.view.id == "cards" and w.current == "cards" and w.view.gun != null
	if not _tray.visible:
		_time = 2.0
		return
	var k: WeaponKind = w.kinds["cards"]
	if k._break < 1.0 and k.left == 0:
		_tray.hide()
		return
	_tray.transform = w.view.rig.transform * w.view.gun.transform
	if _revision != k.revision:
		_revision = k.revision
		_show(k)
	_time += dt
	_fly.visible = _time < 0.48
	if _fly.visible:
		var t: float = smoothstep(0.12, 0.48, _time)
		var start := Vector3(0.03, 0.045, 0.06)
		var end := Vector3(-0.16, -0.02, 0.1) if _under else Vector3(0.23, -0.38 if _trap else 0.13, -0.68)
		_fly.position = start.lerp(end, t) + Vector3(0.051, 0.09, 0.13) * sin(t * PI)
		_fly.rotation = Vector3((1.57 if _trap else -0.3) * t, PI * t if _under else 0.0, -0.6 * t)
		_fly.scale = Vector3.ONE * (0.157 - 0.07 * t)
		_fly.set_instance_shader_parameter(&"burn", smoothstep(0.65, 1.0, t))
