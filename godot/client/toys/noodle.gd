extends Toy
## Noodle Arms: two pool noodles with fists, mine and my teammates'. Poke (click), flail (hold), clap (right click at zombies), yoink (right
## click at a wall or ledge). This file is input, timing and hits (named here, judged by the server); noodle_arms.gd draws.

const EAT := 0.62                  # pickle in the mouth before the arms spring out
const LIME := Color("9eda38")

class Later:
	var t: float
	var f: Callable

var out: bool = false              # my fists are up
var _on: bool = false              # I am made of foam
var arms: NoodleArms
var _pairs: Dictionary[int, NoodleArms.Pair] = {}
var _later: Array[Later] = []
var _held: float = 0.0
var _was_held: bool = false
var _big: float = 0.0
var _busy: float = 0.0
var _flail_cd: float = 0.0
var _slam: float = 0.0             # until the clap lands
var _eat: float = -1.0
var _pickle: Node3D
var _bites: int = 0
var _gone: Array[int] = []
var _cfg: Dictionary = {}

func ready_up() -> void:
	_cfg = GumRules.cfg()
	arms = NoodleArms.new()
	arms.name = "arms"
	add_child(arms)
	arms.setup(toys)
	_pickle = ToyModels.make("pickle")
	_pickle.visible = false
	Toy.set_all(ToyModels.meshes(_pickle), &"near", 1.0)
	add_child(_pickle)
	if ctx.weapons and ctx.weapons.has_method("set_hands_full"):
		ctx.weapons.set_hands_full(func() -> bool: return out or _eat >= 0.0)
	if ctx.player.get("mover"):
		ctx.player.mover.bounce = _bounce
	ctx.on("gum", _on_gum)
	ctx.on("stow_hands", func(_e: Dictionary) -> void: stow())
	ctx.on("powerup", func(e: Dictionary) -> void:
		if str(e.get("kind", "")) == "gum" and toys.mine(int(e.get("by", -1))) and _on:
			_start_eating())

func reset() -> void:
	_later.clear()
	_eat = -1.0
	_pickle.visible = false
	_on = false
	out = false
	for pid: int in _pairs:
		arms.drop(_pairs[pid])
		if ctx.players.has(pid):
			ctx.players[pid].hands = PView.H.GUN
	_pairs.clear()

func _after(secs: float, f: Callable) -> void:
	var l := Later.new()
	l.t = secs
	l.f = f
	_later.append(l)

# ---- mine: input ----
func _live() -> bool:
	return _on and ctx.playing() and not ctx.player.down and not ctx.player.dead and not ctx.me.get("down", false)

func _start_eating() -> void:
	_eat = 0.0
	_bites = 0
	toys.sound("gumEat")

func take_out() -> void:
	if out or not _live():
		return
	out = true
	_held = 0.0
	_was_held = true # a trigger that was already down is not a punch
	arms.pair(_pairs, ctx.my_id).draw = 1.0
	ctx.send({"t": "gum", "a": "o", "on": true})
	toys.sound("gumSnap", Vector3.INF, 0.6, 0.9)

func stow(tell: bool = true) -> void:
	if not out:
		return
	out = false
	_slam = 0.0
	_later.clear()
	var p: NoodleArms.Pair = _pairs.get(ctx.my_id)
	if p:
		for a: NoodleArms.Arm in p.arms + p.ghosts:
			a.k = ""
			NoodleArms.hide_arm(a)
	if ctx.weapons and ctx.weapons.view:
		ctx.weapons.view.redraw()
	if tell:
		ctx.send({"t": "gum", "a": "o", "on": false})

func _unhandled_input(event: InputEvent) -> void:
	if ctx == null or not _live() or event is InputEventMouseMotion or event.is_echo() or ctx.menu_open():
		return
	if event.is_action_pressed("slot4") or event.is_action_pressed("melee"):
		if not out and _eat < 0.0:
			take_out()
		elif event.is_action_pressed("melee") and _busy <= 0.0:
			_poke()
		get_viewport().set_input_as_handled() # the knife stays in its sheath
	elif out:
		for i: int in 3:
			if event.is_action_pressed("slot%d" % (i + 1)) and i < (ctx.me.get("weapons", []) as Array).size():
				stow() # the weapons get the same key after me

func _state(dt: float) -> void:
	var secs: float = float(ctx.me.get("gum", 0.0)) if ctx.playing() else 0.0
	if secs > 0.0 and not _on:
		_on = true
		if int(ctx.me.get("fists", 1)) == 1:
			_start_eating()
	elif secs <= 0.0 and _on:
		_on = false
		stow(false)
		_eat = -1.0
		_pickle.visible = false
		toys.sound("gumBoing", Vector3.INF, 0.7, 0.6)
		toys.fx(&"burst", [ctx.camera.global_transform * Vector3(0.0, -0.4, -1.2), NoodleArms.PAIR[0], 12, 2.0, 0.06])
	if out and not _live():
		stow(false)
	if _eat >= 0.0:
		_chew(dt)
	if _on and secs > 0.0:
		var p: NoodleArms.Pair = arms.pair(_pairs, ctx.my_id)
		p.left = secs
		p.out = out

func _chew(dt: float) -> void:
	_eat += dt
	var k: float = _eat / EAT
	var cam: Transform3D = ctx.camera.global_transform
	_pickle.visible = k < 0.95
	var bite: int = mini(3, int(k * 4.0))
	var up: float = smooth(k * 5.0)
	_pickle.global_transform = cam * Transform3D(Basis.from_euler(Vector3(0.35, 0.35 + 0.12 * sin(k * 40.0), 0.3)).scaled(Vector3(1, 1, 1.0 - 0.27 * bite) * 0.62), Vector3(0.05, lerpf(-0.42, -0.13, up) - 0.02 * bite, -0.4 + 0.06 * absf(sin(k * PI * 4.0))))
	if bite > _bites:
		_bites = bite
		toys.fx(&"burst", [cam * Vector3(0.03, -0.12, -0.55), LIME, 6, 1.6, 0.03])
		ctx.player.shake(0.08)
	if k >= 1.0:
		_eat = -1.0
		_pickle.visible = false
		take_out()
		toys.fx(&"burst", [cam * Vector3(0, -0.25, -0.9), NoodleArms.PAIR[0], 10, 2.5, 0.06])

func _input_mine(dt: float) -> void:
	_big = maxf(0.0, _big - dt)
	_busy = maxf(0.0, _busy - dt)
	_flail_cd = maxf(0.0, _flail_cd - dt)
	if not out:
		return
	var w = ctx.weapons
	if _slam > 0.0:
		_slam -= dt
		if _slam <= 0.0:
			_clap()
	var down: bool = w.held
	if not down:
		_was_held = false
		_held = 0.0
	elif not _was_held:
		_held += dt
	if _slam > 0.0:
		return
	if w.right and _big <= 0.0 and _busy <= 0.2:
		_big_move()
	elif down and _held > float(_cfg["gatling"]["delay"]) and _flail_cd <= 0.0 and _busy <= 0.0:
		_flail()
	elif w.clicked > 0.0 and _busy <= 0.0 and not _was_held:
		w.clicked = 0.0
		_poke()

func _say(a: String, d: Vector3, l: float, list: Array[ZView]) -> void:
	var ids: Array = []
	for z: ZView in list:
		ids.append(z.id)
	ctx.send({"t": "gum", "a": a, "d": d, "l": snappedf(l, 0.01), "ids": ids})

func _mark(head: bool) -> void:
	if ctx.hud and ctx.hud.has_method("hitmarker"):
		ctx.hud.hitmarker(head, false)

func _poke() -> void:
	var o: Vector3 = toys.eye_of(ctx.my_id)
	var d: Vector3 = toys.look_of(ctx.my_id)
	var list: Array[ZView] = NoodleReach.find(ctx, _cfg, "pistol", o, d)
	var far: float = float(_cfg["pistol"]["range"])
	var l: float = maxf(0.4, NoodleReach.wall(ctx, o, d, far) - 0.12)
	var to: Vector3 = NoodleReach.spot(list[0], o, d) if not list.is_empty() else o + d * l
	l = minf(l, o.distance_to(to)) if list.is_empty() else o.distance_to(to)
	_busy = float(_cfg["pistol"]["cd"])
	_say("p", d, l, list)
	arms.strike(arms.pair(_pairs, ctx.my_id), "p", to, l)
	toys.sound("gumStretch", Vector3.INF, 0.8, randf_range(1.05, 1.25))
	ctx.player.shake(0.08)
	var hit: bool = not list.is_empty()
	_after(NoodleArms.POKE["out"], func() -> void:
		if hit:
			_smack(to, d, false)
			_mark(false)
			ctx.player.shake(0.16)
		elif l < far - 0.3:
			toys.fx(&"burst", [to, Color("cfc4b0"), 6, 3.0, 0.1])
			toys.sound("gumBoing", to, 0.5, 1.3))
	_after(NoodleArms.POKE["back"], func() -> void: toys.sound("gumSnap", Vector3.INF, 0.6, randf_range(1.0, 1.15)))

func _flail() -> void:
	var o: Vector3 = toys.eye_of(ctx.my_id)
	var d: Vector3 = toys.look_of(ctx.my_id)
	var list: Array[ZView] = NoodleReach.find(ctx, _cfg, "gatling", o, d)
	var far: float = float(_cfg["gatling"]["range"])
	_flail_cd = float(_cfg["gatling"]["cd"])
	ctx.weapons.clicked = 0.0
	_say("g", d, minf(NoodleReach.wall(ctx, o, d, far), far), list)
	var p: NoodleArms.Pair = arms.pair(_pairs, ctx.my_id)
	for i: int in 2:
		var to: Vector3
		if not list.is_empty() and randf() < 0.8:
			to = NoodleReach.spot(list[randi() % list.size()], o, d) + Vector3(randf_range(-0.2, 0.2), randf_range(-0.3, 0.25), randf_range(-0.2, 0.2))
			if i == 0:
				_smack(to, d, false)
				_mark(false)
		else:
			var q: Vector3 = (d + Vector3(randf_range(-0.24, 0.24), randf_range(-0.18, 0.18), randf_range(-0.24, 0.24))).normalized()
			to = o + q * maxf(0.5, NoodleReach.wall(ctx, o, q, far * randf_range(0.7, 1.0)) - 0.15)
			if i == 0:
				toys.sound("gumSnap", Vector3.INF, 0.35, randf_range(1.3, 1.6))
		arms.flurry(p, to, o.distance_to(to))
	ctx.player.shake(0.06)

## Right click: somebody in reach gets both fists, otherwise the wall gets grabbed.
func _big_move() -> void:
	var o: Vector3 = toys.eye_of(ctx.my_id)
	var d: Vector3 = toys.look_of(ctx.my_id)
	var plan: Dictionary = {}
	if NoodleReach.find(ctx, _cfg, "bazooka", o, d).is_empty() and NoodleReach.find(ctx, _cfg, "pistol", o, d).is_empty() and ctx.grid is MapGrid:
		plan = GumRules.rocket_plan(ctx.grid, o, d, ctx.player.pos.y)
	if plan.is_empty():
		_big = float(_cfg["bazooka"]["cd"])
		_busy = 0.72
		_slam = NoodleArms.CLAP["slam"]
		arms.strike(arms.pair(_pairs, ctx.my_id), "b", o + d * 5.0, 5.0)
		toys.sound("gumWind")
		return
	_big = float(_cfg["rocket"]["cd"])
	_busy = 0.4
	var at: Vector3 = plan["at"]
	_say("r", d, plan["dist"], [])
	arms.strike(arms.pair(_pairs, ctx.my_id), "r", at - d * 0.06, plan["dist"])
	toys.sound("gumStretch", Vector3.INF, 1.0, 0.8)
	_after(0.11, func() -> void:
		if not _live():
			return
		toys.fx(&"burst", [at, Color("d8cdb8"), 8, 3.0, 0.12])
		toys.sound("gumSnap", at, 1.0, 0.8)
		toys.sound("gumBoing", Vector3.INF, 0.8, 0.85)
		ctx.emit("fling", {"pid": ctx.my_id, "v": plan["vel"], "to": plan["to"] if plan["ledge"] else null}))
	_after(0.11 + float(plan["time"]) * 0.8, func() -> void:
		for a: NoodleArms.Arm in arms.pair(_pairs, ctx.my_id).arms:
			if a.k == "r" and not a.let_go:
				a.let_go = true
				a.t = 0.0)

func _clap() -> void:
	var o: Vector3 = toys.eye_of(ctx.my_id)
	var d: Vector3 = toys.look_of(ctx.my_id)
	var far: float = float(_cfg["bazooka"]["range"])
	var list: Array[ZView] = NoodleReach.find(ctx, _cfg, "bazooka", o, d)
	var l: float = maxf(0.5, NoodleReach.wall(ctx, o, d, far) - 0.15)
	var to: Vector3 = NoodleReach.spot(list[0], o, d) if not list.is_empty() else o + d * l
	l = o.distance_to(to)
	for a: NoodleArms.Arm in arms.pair(_pairs, ctx.my_id).arms:
		a.to = to
		a.len = l
	_say("b", d, l, list)
	ctx.player.shake(0.3)
	toys.sound("gumStretch", Vector3.INF, 1.0, 0.7)
	_after(0.075, func() -> void:
		toys.fx(&"shockwave", [to - Vector3(0, 0.6, 0), 3.0, Color("ffd9a0"), 0.32])
		if list.is_empty():
			toys.sound("gumBoing", to, 0.6, 0.8)
			return
		_smack(to, d, true)
		for z: ZView in list.slice(1, 5):
			toys.fx(&"burst", [z.pos + Vector3(0, z.height * 0.6, 0), Color("fff1c3"), 7, 5.0, 0.12])
		_mark(true)
		ctx.player.shake(0.5))

## A fist lands.
func _smack(at: Vector3, d: Vector3, big: bool) -> void:
	toys.pops.pop(at + Vector3(0, 0.35, 0), 1.5 if big else 0.9)
	toys.fx(&"burst", [at, Color("fff1c3"), 16 if big else 8, 8.0 if big else 5.0, 0.13])
	toys.fx(&"blood", [at, d, 10 if big else 5])
	toys.sound("gumPunch", at, 1.4 if big else 0.9, 0.65 if big else randf_range(0.95, 1.2))

## Foam lands softly and pops up again. Not while jump is held: a bunny hop is already better.
func _bounce(hard: float) -> float:
	if not _on or ctx.player.down or hard < 5.6 or Input.is_action_pressed("jump"):
		return 0.0
	var v: float = minf(8.0, hard * 0.5)
	toys.sound("gumBoing", Vector3.INF, 0.6, 1.25 - v * 0.06)
	toys.fx(&"ring", [ctx.player.pos + Vector3(0, 0.05, 0), 0.7 + v * 0.12, NoodleArms.PAIR[0], 0.3])
	return v

# ---- teammates ----
func _on_gum(e: Dictionary) -> void:
	var pid: int = int(e.get("pid", -1))
	if toys.mine(pid) or not ctx.players.has(pid):
		return
	var p: NoodleArms.Pair = arms.pair(_pairs, pid)
	var d: Vector3 = e["d"]
	var l: float = float(e.get("l", 3.0))
	var o: Vector3 = toys.eye_of(pid)
	var to: Vector3 = o + d * l
	var a: String = str(e.get("a", "p"))
	if a == "g":
		for i: int in 2:
			arms.flurry(p, to + Vector3(randf_range(-1, 1), randf_range(-0.8, 0.8), randf_range(-1, 1)) * l * 0.18, l)
		if randf() < 0.4 and _near(to):
			toys.pops.pop(to + Vector3(0, 0.3, 0), 0.8)
		return
	arms.strike(p, a, to, l)
	if a == "r":
		return
	_after(0.09, func() -> void:
		if _near(to):
			_smack(to, d, a == "b")
		if a == "b":
			toys.fx(&"shockwave", [to - Vector3(0, 0.6, 0), 3.0, Color("ffd9a0"), 0.32]))

func _near(at: Vector3) -> bool:
	for id: int in ctx.zombies:
		var z: ZView = ctx.zombies[id]
		if Vector2(z.pos.x - at.x, z.pos.z - at.z).length_squared() < 4.0:
			return true
	return false

func _mates() -> void:
	for id: int in ctx.players:
		if toys.mine(id):
			continue
		var row: Dictionary = ctx.row(id) if ctx.has_method("row") else {}
		var q: PView = ctx.players[id]
		var secs: float = float(row.get("gum", 0.0))
		var up: bool = secs > 0.0 and int(row.get("fists", 1)) == 1 and not q.has("DEAD") and not q.has("DOWN")
		if up:
			var p: NoodleArms.Pair = arms.pair(_pairs, id)
			if not p.out:
				p.draw = 1.0
				q.hands = PView.H.FISTS
			p.out = true
			p.left = secs
		elif _pairs.has(id):
			_gone.append(id)

# ---- every frame ----
var _look_t: float = 0.0

func tick(dt: float) -> void:
	arms.fade_trail(dt)
	_state(dt)
	_input_mine(dt)
	for i: int in range(_later.size() - 1, -1, -1):
		_later[i].t -= dt
		if _later[i].t <= 0.0:
			var f: Callable = _later[i].f
			_later.remove_at(i)
			f.call()
	_look_t -= dt
	if _look_t <= 0.0: # rows change ten times a second
		_look_t = 0.1
		_gone.clear()
		_mates()
		for id: int in _pairs:
			if not toys.known(id) and not _gone.has(id):
				_gone.append(id)
		for id: int in _gone:
			arms.drop(_pairs[id])
			_pairs.erase(id)
			if ctx.players.has(id):
				ctx.players[id].hands = PView.H.GUN
	for id: int in _pairs:
		var p: NoodleArms.Pair = _pairs[id]
		if toys.mine(id):
			arms.draw_mine(p, dt, out)
		else:
			arms.mate(p, dt)
