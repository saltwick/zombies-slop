extends "res://tests/scenarios/toys_show.gd"
## --dev --scenario=deck [--film] [--duo] and a second --scenario=deck --to=localhost:PORT.
## Every card exactly once. The first three let us test aim while the hand is still full.
const ORDER := ["mat", "monitor", "bunny", "moth", "monitor", "bunny", "kettle", "fusion",
	"debt", "rent", "clamp", "monitor", "bunny", "gary", "rent", "nurse", "bill", "mat",
	"rent", "monitor", "bunny", "moth", "debt", "clamp", "rent", "monitor", "bunny", "kettle",
	"mat", "nurse", "monitor", "bunny", "gary", "rent", "clamp", "debt", "monitor", "bunny", "bill", "mat"]
var _kind: WeaponKind
var _capture: String
var _start: int
var _next: int
var _played: int
var _visit: bool
var _filled: bool
var _private: int

func needs_game() -> bool:
	return not Args.has("to")

func _record(prefix: String) -> void:
	if not Args.has("film"):
		return
	_capture = prefix
	_start = Time.get_ticks_msec()
	_next = 0
	RenderingServer.frame_post_draw.connect(_grab)

func _grab() -> void:
	if _capture == "" or Time.get_ticks_msec() - _start < _next * 1000 / 15:
		return
	var pic: Image = get_viewport().get_texture().get_image()
	pic.resize(960, 540)
	pic.save_jpg("res://.shots/deck/%s%04d.jpg" % [_capture, _next], 0.9)
	_next += 1

func _photo(label: String) -> void:
	await shot(("dark_" if Args.text("look") == "dark" else "") + ("small_" if Args.text("res").begins_with("960x") else "") + label)

func run(c: Ctx) -> void:
	if Args.has("to"):
		await _guest()
		return
	dev("god")
	dev("calm", {"on": true})
	await wait(0.5)
	_hide_perf()
	dev("doors")
	at = Vector3(52.9, 0.0, 35.7)
	yaw = 1.8
	await tp(at, yaw)
	dev("killall")
	if Args.has("duo"):
		check(await until(func() -> bool: return not c.players.is_empty(), 20.0), "friend connected")
		await wait(2.5)
	await wait(2.6 if not Args.has("duo") else 0.2)
	_kind = c.weapons.kinds.cards
	c.on("card", func(e: Dictionary) -> void:
		if e.left >= 0:
			_played += 1
			print("[deck] ", _played, " ", e.c, " left ", e.left))
	c.on("cfx", func(e: Dictionary) -> void:
		if e.a == "rent":
			_visit = true)
	_aim(8, 0, 1.3)
	_record("play")
	await wait(0.35)
	dev("weapon", {"w": "cards"})
	if Args.has("hands"):
		await _hands()
		return
	dev("card", {"l": ORDER, "free": true})
	check(await until(func() -> bool: return c.weapons.current == "cards" and _kind.hand.size() == 3), "tray received")
	await wait(0.16)
	await _photo("open")
	await wait(0.67)
	await _photo("hand")
	for i: int in 3:
		await press("ads", 0.06)
		await wait(0.10)
	for i: int in 35:
		if not await until(func() -> bool: return _kind.index() >= 0 and c.weapons.cd <= 0.0, 2.0):
			check(false, "draw %d" % i)
			break
		var id: String = _kind.hand[_kind.index()].c
		if id == "mat" or id == "clamp":
			_aim(4.5, -0.65, 0)
		elif id == "monitor":
			_aim(5, -0.95, 0)
		else:
			_aim(8, 0, 1.35)
		if i == 2:
			await _photo("locked")
		if i == 7:
			dev("gloves", {"w": "driver"})
		if i == 12 or i == 26:
			for j: int in 7:
				dev("spawn", {"ty": "walker", "pos": _fwd(9.0 + j % 3, -2 + j * 0.62)})
		var before: int = _played
		await press("fire", 0.065)
		if not await until(func() -> bool: return _played > before, 1.1):
			check(false, "host accepted " + id)
			break
		await wait(0.17)
		if i in [0, 1, 3, 7, 34]:
			await _photo({0: "trap", 1: "monitor", 3: "sacrifice", 7: "fusion", 34: "break"}[i])
		if i == 7:
			await wait(0.65)
			await _photo("wings")
			if Args.has("short"):
				return
		if _visit and not _filled:
			_filled = true
			_aim(10, 0, 2.4)
			await wait(1.65)
			await _photo("landlord")
		if i == 8:
			await wait(0.68)
			await _photo("five")
		await wait(0.48)
	check(_played == 35 and _visit, "35 plays and five automatic pages")
	check(await until(func() -> bool: return c.weapons.current != "cards", 2.0), "empty slot released")
	dev("card", {"fresh": true, "l": ["bill", "mat", "monitor", "bunny", "debt"]})
	dev("glow", {"id": "heart_cards"})
	await wait(0.9)
	await press("fire")
	await wait(0.94)
	var held: int = _kind.uid
	dev("calm", {"on": false})
	dev("round", {"n": 7})
	dev("calm", {"on": true})
	await wait(1.0)
	check(_kind.uid == held and _kind.left + _kind.pages == 40, "Heart refilled and kept the hand")
	await _photo("heart")
	await wait(0.4)
	_capture = ""
	await _hands()
	if Args.has("duo"):
		return
	dev("gum", {"n": 1, "v": 5})
	await wait(1.2)
	await _photo("gum")
	await press("slot2")
	await wait(0.8)
	await _photo("noodles")
	dev("gum", {"n": 0})
	await wait(0.8)
	await _photo("gloves")

func _hands() -> void:
	dev("card", {"l": ["debt", "monitor", "bunny", "bill", "moth", "mat", "nurse"]})
	check(await until(func() -> bool: return _kind.hand.size() == 3 and _kind.hand[0].c == "debt"), "ready to wash")
	dev("wash")
	check(await until(func() -> bool: return _kind.hand.size() == 4 and _kind.left == 40), "four after washing")
	await wait(1.2)
	await _photo("washed")
	if Args.has("duo") or Args.has("hands"):
		await _floor("floor_four")
	await press("fire")
	check(await until(func() -> bool: return _kind.hand.size() == 6 and _kind.left == 39), "six with Overdraft")
	await wait(1.2)
	await _photo("six")
	if Args.has("duo") or Args.has("hands"):
		await _floor("floor_six")

func _floor(label: String) -> void:
	if ctx.me.weapons.size() < ctx.me.slots:
		dev("weapon", {"w": "rifle"})
		dev("weapon", {"w": "cards"})
	dev("weapon", {"w": "smg"})
	if not await until(func() -> bool: return ctx.G.drops.any(func(d: Dictionary) -> bool: return d.get("w") == "cards"), 2.0):
		check(false, "dropped the washed deck")
		return
	var drop: Dictionary = ctx.G.drops.filter(func(d: Dictionary) -> bool: return d.get("w") == "cards")[0]
	var target: Vector3 = drop.pos + Vector3.UP * 0.61
	ctx.camera.hide()
	await wait(0.9)
	var node: Node3D = get_tree().root.find_child("gun_cards", true, false)
	if node:
		camera(target + node.global_basis.z.normalized() * 2.73 + Vector3.UP * 0.13, target, 47)
	else:
		camera(target + Vector3(0, 0.3, 2.4), target, 47)
	await _photo(label)
	camera(Vector3.INF)
	ctx.camera.show()
	ctx.send({"t": "use", "id": "gun:%d" % drop.id})
	check(await until(func() -> bool: return ctx.weapons.current == "cards"), "picked up the same deck")
	await wait(0.8)

func _hide_perf() -> void:
	for node: Node in ctx.crowd.get_children():
		if node is CanvasLayer and node.has_method("_toggle"):
			node.call("_toggle", false)

func _guest() -> void:
	App.join(Args.text("to"), {"name": "Guest", "color": 2})
	if not await until(func() -> bool: return App.state == "game" and App.ctx and not App.ctx.me.is_empty(), 25.0):
		check(false, "friend joined")
		return
	ctx = App.ctx
	ctx.player.auto = true
	_hide_perf()
	dev("god")
	ctx.on("card", func(_e: Dictionary) -> void: _private += 1)
	ctx.on("deck", func(_e: Dictionary) -> void: _private += 1)
	if not await until(func() -> bool: return not ctx.players.is_empty(), 5.0):
		return
	var q: PView = ctx.players.values()[0]
	await until(func() -> bool: return q.weapon == "cards", 12.0)
	var f := Vector3(-sin(q.yaw), 0, -cos(q.yaw))
	var r := Vector3(cos(q.yaw), 0, -sin(q.yaw))
	await tp(q.pos + f * 2.5 - r * 2.5, q.yaw + PI)
	var target := q.pos + Vector3.UP * 1.35
	ctx.weapons.view.hide()
	camera(target + f * 2.5 - r * 1.65 + Vector3.UP * 0.38, target, 55)
	if Args.has("hands"):
		await _friend_hands(q, target, f, r)
		return
	_record("friend")
	await wait(0.8)
	await _photo("friend3")
	await wait(1.6)
	camera(target + f * 8.0 - r * 6.0, target, 48)
	await wait(0.5)
	await _photo("friend10")
	await wait(1.0)
	camera(target - r * 2.45 + f * 1.7, target + f * 0.65, 57)
	await wait(0.7)
	await _photo("side")
	await wait(2.6)
	camera(target - r * 3 + f * 3, target + f * 2, 55)
	await wait(1.4)
	await _photo("friend_fusion")
	camera(target - r * 9 + f * 4.36, target + f * 1.5, 48)
	await wait(0.5)
	await _photo("friend_wide")
	_capture = ""
	check(_private == 0, "friend received no private events")
	await _friend_hands(q, target, f, r)

func _friend_hands(q: PView, target: Vector3, f: Vector3, r: Vector3) -> void:
	camera(target + f * 1.2 - r * 0.75 + Vector3.UP * 0.55, target + f * 0.35 - r * 0.15, 46)
	if not await until(func() -> bool: return q.weapon == "cards" and q.pap, 60.0):
		check(false, "friend washed")
		return
	await wait(0.42)
	await _photo("friend_four")
	var six := func() -> bool:
		return ctx.row(q.id).get("weapons", []).any(func(w: Dictionary) -> bool: return w.get("backs") == 6)
	check(await until(six, 12.0), "friend holds six")
	await wait(0.3)
	await _photo("friend_six")
	check(_private == 0, "friend saw only the backs")
	await until(func() -> bool: return App.state != "game" or q.weapon != "cards", 6.0)
