extends WeaponKind
## The owner can rotate the hand locally, including during the shot cooldown. A play names
## the exact draw pictured. A stale host update must never undo a more recent choice.
var hand: Array = []
var uid: int = -1
var pages: int = 0
var ready: int = 0
var left: int = 0
var heart: bool = false
var revision: int = 0
var _right: bool = false
var _play: float = 9.0
var _break: float = 9.0
var _parts: Array[Node3D] = []
var _gun: Node3D
var _trap: bool = false

func setup(weapons: Weapons) -> void:
	super(weapons)
	ctx.on("deck", _deck)
	ctx.on("cfx", _fx)

func uses_ads() -> bool:
	return false

func reloads() -> bool:
	return false

func reset() -> void:
	hand = []
	uid = -1
	pages = 0
	_break = 9.0
	_play = 9.0
	_right = false
	revision += 1

func index() -> int:
	for i: int in hand.size():
		if hand[i].uid == uid:
			return i
	return -1

func playable(id: String) -> bool:
	if Data.row("cards", id).kind == "big":
		return (ready & 1) != 0
	return id != "fusion" or (ready & 2) != 0

func _deck(e: Dictionary) -> void:
	if e.get("pid") != ctx.my_id:
		return
	hand = e.hand
	if e.get("pickup", false) or index() < 0:
		uid = e.uid
	if e.pages > pages:
		w.sound("trayPage")
	elif e.left > left and w.current == "cards":
		w.sound("cardShuffle")
	left = e.left
	heart = e.heart
	pages = e.pages
	ready = e.ready
	revision += 1
	for s: WeaponSlot in w.slots.list:
		if s.kind == "cards":
			s.mag = left

func _fx(e: Dictionary) -> void:
	if e.get("a") == "break" and e.pid == ctx.my_id:
		_break = 0.0
		w.sound("trayBreak")

func frame(_dt: float, s: WeaponSlot) -> void:
	if w.right and not _right and hand.size() > 1:
		var h: Dictionary = hand[(index() + 1) % hand.size()]
		uid = h.uid
		revision += 1
		w.sound("cardDraw", {"rate": 1.35})
		ctx.send({"t": "card", "select": true, "uid": uid, "c": h.c})
	_right = w.right
	if w.wants_shot(s):
		if index() >= 0:
			fire(s)
		else:
			w.dry_click()

func idle() -> void:
	_right = w.right

func fire(s: WeaponSlot, _count: int = 1) -> void:
	var i: int = index()
	if i < 0:
		return
	var id: String = hand[i].c
	ctx.send({"t": "card", "uid": uid, "c": id, "yaw": ctx.player.yaw, "pitch": ctx.player.pitch})
	_play = 0.0
	_trap = Data.row("cards", id).kind == "trap"
	ctx.emit("card_local", {"c": id, "trap": _trap, "under": not playable(id)})
	hand.remove_at(i)
	uid = -1 if hand.is_empty() else hand[i % hand.size()].uid
	revision += 1
	w.after_shot(s)

func tick(dt: float) -> void:
	_play += dt
	_break += dt

func pose(v: Viewmodel, _dt: float) -> void:
	if not v.gun or v.id != "cards":
		return
	if v.gun != _gun:
		_gun = v.gun
		_parts.clear()
		for n: Node in _gun.find_children("*", "MeshInstance3D", true, false):
			_parts.append(n)
		w.sound("trayOpen")
	var t: float = minf(1.0, _play / 0.52)
	var reach: float = smoothstep(0.0, 0.27, t) * (1.0 - smoothstep(0.51, 1.0, t))
	var send: float = smoothstep(0.27, 0.55, t) * (1.0 - smoothstep(0.55, 1.0, t))
	v.gun.rotation.x = v._draw * 1.45
	v.hand_r.position = v.hand_r.position.lerp(Vector3(0.092, 0.0, 0.082), reach) + Vector3(0.05, -0.08 if _trap else 0.11, -0.21) * send
	v.hand_r.rotation = Vector3(-0.42 * send, 0.78 * reach, 0.38 * reach)
	v.hand_r.set_pose("point" if reach > 0.25 else "open")
	if _break < 1.0 and left == 0:
		for i: int in _parts.size():
			var dir: float = 1.0 if i % 2 == 0 else -1.0
			_parts[i].position = Vector3(dir * (0.15 + i * 0.08), 0.5 - i * 0.14 - 2.2 * _break, -0.2) * _break
			_parts[i].rotation.z = dir * _break * 4.0
