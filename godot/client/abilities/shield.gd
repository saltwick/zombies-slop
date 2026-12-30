extends SpellSchool
## Shield: held air. A ward somebody pushes with (ward.gd), a bubble that stands (domes.gd), and the ball that rolls. Mint, clear, and it always shows where
## it was hit.

const MINT := Color("62f0b4")
const CREAM := Color("dcfff1")

class Stance:
	var s: SpellShow
	var ring: Node3D
	var racket: Node3D
	var letters: Array[Node3D] = []
	var hits: int = 0
	var spin: float = 0.0

const LETTERS := 6

const SHIELD := SpellVfx.Pal8.SHIELD

var ward := WardView.new()
var _plates: Array = []           # [show, prop, seconds since the slam or -1]
var _stances: Array[Stance] = []
var _mail: Array = []             # letters going back: [prop, from, way, seconds]
var _ball: bool = false
var _roll_loop: int = 0

func ready_up() -> void:
	add_child(ward)
	ward.setup(ab)

func begin(s: SpellShow) -> void:
	match s.spell:
		"bubble":
			if s.mine:
				ab.sound("bubble_cast")
			s.over = true
		"ward":
			s.bag["wall"] = ward.raise(s)
			if s.mine:
				ab.sound("ward_cast")
				if not s.free:
					ab.busy(s, true)
			else:
				ab.sound("ward_cast", ab.feet(s.pid), 0.8)
		"shove_it":
			_plates.append([s, ab.props.take("plate"), -1.0])
			s.bag["loop"] = ab.loop("shove_it_loop", Vector3.INF if s.mine else ab.feet(s.pid), 0.8)
			if s.mine:
				ab.sound("shove_it_cast")
				if not s.free:
					ab.busy(s, true)
					ab.moves.start(SpellMoves.PLATE, s)
		"return_to_sender":
			var st := Stance.new()
			st.s = s
			st.ring = ab.props.take("shell")
			st.racket = ab.props.take("racket")
			st.hits = int(s.row.get("blocked", 0))
			for i: int in mini(st.hits, LETTERS):
				st.letters.append(ab.props.take("letter"))
			_stances.append(st)
			if s.mine:
				ab.sound("return_to_sender_cast")
				if not s.free:
					ab.busy(s, false)
					ab.moves.slow = s.n("move", 0.4)

func again(s: SpellShow) -> bool:
	if s.spell == "return_to_sender" and s.t > 0.15:
		ab._send(s, "press")
		return true
	return false

func heard(s: SpellShow, e: Dictionary) -> void:
	match [str(e.get("spell", s.spell if s else "")), str(e.get("a", ""))]:
		["ward", "block"]: ward.block(_wall(s, e), e.get("from", Vector3.INF))
		["ward", "burst"]: ward.finish(_wall(s, e), "burst")
		["ward", "throw"]: ward.finish(_wall(s, e), "throw", float(e.get("share", 0.0)))
		["ward", "let_go"]:
			if s and not s.row.has("throw_v"): # a thrown one waits for the word how hard
				ward.finish(_wall(s, e), "let_go")
			if s:
				ab.done(s)
		["ward", "end"]:
			ward.finish(_wall(s, e), str(e.get("how", "let_go")))
			if s:
				ab.done(s)
		["bubble", "sting"]: _sting(e)
		["shove_it", "let_go"]: _stop_plate(s, false)
		["shove_it", "land"]:
			_slam(e["pos"], float(e["r"]), int(e.get("n", 0)))
			_stop_plate(s, true)
		["shove_it", "end"]: _stop_plate(s, false)
		["shove_it", "block"], ["return_to_sender", "block"]: _block(s, e)
		["return_to_sender", "land"]: _send_back(s, e)
		["return_to_sender", "end"]: _stop_stance(s)

func refused(s: SpellShow, why: String) -> void:
	super(s, why)
	if s.spell == "ward":
		ward.finish(_wall(s, {}), "let_go")
	_stop_plate(s, false)
	_stop_stance(s)

func _wall(s: SpellShow, e: Dictionary) -> WardView.Wall:
	if s and s.bag.get("wall") is WardView.Wall:
		var w: WardView.Wall = s.bag["wall"]
		return w if w.used and w.pid == s.pid and w.out < 0.0 else null
	return ward.of(int(e.get("id", 0)))

## The spiky bubble gave one back.
func _sting(e: Dictionary) -> void:
	var at: Vector3 = (e["pos"] as Vector3) + Vector3.UP * 1.0
	ab.vfx.whose(ab.mine(e))
	ab.vfx.sparks(at, 0.7, SHIELD, 10.0)
	ab.vfx.stars(at, 0.6, SHIELD, 4.0, 0.12)
	ab.vfx.glow(at, 0.8, SHIELD, 0.15, 0.4)
	ab.sound("ward_block", at, 0.6, 1.3)

func _block(s: SpellShow, e: Dictionary) -> void:
	var from: Vector3 = e.get("from", Vector3.INF)
	var pid: int = int(e.get("pid", 0))
	var p: Vector3 = ab.feet(pid)
	if not p.is_finite():
		return
	var d := Vector3(from.x - p.x, 0.0, from.z - p.z).normalized() if from.is_finite() else Vector3.FORWARD
	var at: Vector3 = p + d * 1.1 + Vector3.UP * 1.2
	ctx.fx.burst(at, CREAM, 6, 3.5, 0.07)
	ctx.fx.ring(at, 0.6, MINT, 0.2)
	for st: Stance in _stances:
		if st.s == s:
			st.hits += 1
			if st.letters.size() < LETTERS:
				st.letters.append(ab.props.take("letter"))
	ab.sound(("shove_it" if s and s.spell == "shove_it" else "return_to_sender") + "_loop" if s and s.spell != "shove_it" else "shove_it_impact", at, 0.6, 1.0 + 0.06 * minf(8.0, float(e.get("n", 1)) * 0.02))
	if ab.mine(e):
		ctx.player.shake(0.12)

# ---- Shove It ----
func _slam(at: Vector3, r: float, n: int) -> void:
	ctx.fx.shockwave(at, r, MINT, 0.38)
	ctx.fx.ring(at + Vector3.UP * 0.8, r * 0.7, CREAM, 0.3)
	ctx.fx.smoke(at, Color("d9cbb4"), 5, 1.0, 0.45)
	if n > 0:
		ab.words.say(at + Vector3.UP * 2.2, Data.text("spells.bonk"), CREAM, 1.0, 0.55, "", MINT)
	ab.sound("shove_it_impact", at)
	ab.shake(at, 0.45, 14.0)

func _stop_plate(s: SpellShow, slam: bool) -> void:
	if s == null:
		return
	for p: Array in _plates:
		if p[0] == s and p[2] < 0.0:
			p[2] = 0.0 if slam else 0.0001
			ab.loop_end(int(s.bag.get("loop", 0)))
	if s.spell == "shove_it" and s.mine and ab.running == s:
		ab.moves.mode = SpellMoves.NONE
		ab.done(s)

func _run_plates(dt: float) -> void:
	var i: int = _plates.size() - 1
	while i >= 0:
		var p: Array = _plates[i]
		var s: SpellShow = p[0]
		var n: Node3D = p[1]
		var feet: Vector3 = ab.feet(s.pid)
		var out: float = 1.0
		if p[2] >= 0.0:
			p[2] += dt
			out = 1.0 - smooth(p[2] / 0.22)
		elif s.mine and ab.moves.mode == SpellMoves.PLATE:
			var p2 = ctx.player
			var d := Vector3(-sin(p2.yaw), 0.0, -cos(p2.yaw))
			if ab.moves.gone >= s.n("range", 12.0) - 0.05 or s.t > s.n("range", 12.0) / s.n("speed", 12.0) + 0.3 or (s.t > 0.2 and ctx.grid.ray(p2.pos + Vector3.UP, d, 1.1) < 1.0):
				s.bag["held"] = false
				ab._send(s, "release")
				_stop_plate(s, false)
			ctx.player.rig.fov_add = move_toward(ctx.player.rig.fov_add, 7.0, dt * 60.0)
		elif s.t > 2.0:
			_stop_plate(s, false)
		if not feet.is_finite() or out <= 0.01:
			if s.mine:
				ctx.player.rig.fov_add = 0.0
			ab.props.give(n)
			_plates.remove_at(i)
			i -= 1
			continue
		var yaw: float = ab.yaw_of(s.pid)
		var own: bool = s.mine and not ctx.player.free_cam
		var push: float = 0.95 + 0.55 * sin(clampf(p[2] / 0.2, 0.0, 1.0) * PI) if p[2] > 0.0 else 0.95
		var b := Basis(Vector3.UP, yaw)
		var wob: float = sin(s.t * 42.0) * 0.02
		# in my own view it is low enough to see over
		n.position = feet + b * Vector3(0.0, -0.62 if own else 0.02, -(push + (0.35 if own else 0.0)))
		n.basis = (b * Basis(Vector3.RIGHT, -0.10 + wob)).scaled(Vector3.ONE * pop(s.t / 0.14) * maxf(0.01, out))
		ab.loop_at(int(s.bag.get("loop", 0)), feet)
		i -= 1

# ---- Return to Sender ----
func _stop_stance(s: SpellShow) -> void:
	if s == null:
		return
	for st: Stance in _stances:
		if st.s == s:
			ab.props.give(st.ring)
			ab.props.give(st.racket)
			for l: Node3D in st.letters:
				ab.props.give(l)
			_stances.erase(st)
			break
	if s.mine and ab.running == s:
		ab.moves.slow = 1.0
		ab.done(s)

func _send_back(s: SpellShow, e: Dictionary) -> void:
	var at: Vector3 = e["pos"]
	var r: float = float(e["r"])
	var n: int = int(e.get("n", 0))
	var own: bool = ab.mine(e) and not ctx.player.free_cam
	ctx.fx.shockwave(at, r, MINT, 0.45)
	ctx.fx.ring(at + Vector3.UP * 1.0, r * 0.85, CREAM, 0.4)
	ab.looks.burst(at + Vector3.UP * 0.8, r, 2, wave_secs(r))
	for i: int in 4 + mini(8, n * 2):
		var a: float = TAU * i / float(4 + mini(8, n * 2))
		_mail.append([ab.props.take("letter"), at + Vector3.UP * 1.2, Vector3(cos(a), 0.12, sin(a)) * r * 2.2, 0.0])
	var f: Vector3 = AbilityRules.look(ab.yaw_of(int(e.get("pid", 0))), 0.0) * (2.4 if own else 0.0)
	ab.words.say(at + f + Vector3.UP * (1.8 if own else 2.6), Data.text("spells.no_you"), CREAM, 1.0 + 0.08 * mini(n, 6), 0.9, "", MINT)
	ab.sound("return_to_sender_impact", at)
	ab.shake(at, 0.3 + 0.06 * mini(n, 6), 14.0)
	_stop_stance(s)

func _run_stances(dt: float) -> void:
	var i: int = _stances.size() - 1
	while i >= 0:
		var st: Stance = _stances[i]
		var s: SpellShow = st.s
		var feet: Vector3 = ab.feet(s.pid)
		if not feet.is_finite() or s.t > s.n("secs", 3.0) + 1.0:
			_stop_stance(s)
			i -= 1
			continue
		var own: bool = s.mine and not ctx.player.free_cam
		var k: float = pop(s.t / 0.2)
		st.spin += dt * (2.6 + 0.6 * st.hits)
		st.ring.position = feet + Vector3.UP * 0.06
		st.ring.scale = Vector3(1.25, 1.0, 1.25) * k * (1.0 + 0.03 * sin(ab.clock * 9.0))
		st.ring.rotation.y = ab.clock * 0.9
		st.racket.visible = not own
		st.racket.transform = Transform3D((Basis(Vector3.UP, ab.yaw_of(s.pid)) * Basis(Vector3.FORWARD, sin(ab.clock * 6.0) * 0.4)).scaled(Vector3.ONE * 3.4 * k), feet + Basis(Vector3.UP, ab.yaw_of(s.pid)) * Vector3(-0.35, 1.0, -0.5))
		for j: int in st.letters.size():
			var a: float = st.spin + TAU * j / st.letters.size()
			var l: Node3D = st.letters[j]
			l.position = feet + Vector3(cos(a) * 1.25, (0.95 if own else 1.25) + 0.12 * sin(a * 2.0 + ab.clock * 3.0), sin(a) * 1.25)
			l.rotation = Vector3(0.3 * sin(ab.clock * 5.0 + j), -a, 0.2)
			l.scale = Vector3.ONE * 1.1
		i -= 1
	i = _mail.size() - 1
	while i >= 0:
		var m: Array = _mail[i]
		m[3] += dt
		var n: Node3D = m[0]
		n.position = (m[1] as Vector3) + (m[2] as Vector3) * (1.0 - exp(-m[3] * 3.2)) * 0.5 + Vector3.UP * (1.6 * m[3] - 3.4 * m[3] * m[3])
		n.rotation = Vector3(m[3] * 11.0, m[3] * 7.0 + i, m[3] * 5.0)
		n.scale = Vector3.ONE * 1.1 * (1.0 - smooth((m[3] - 0.55) / 0.2) + 0.001)
		if m[3] > 0.75:
			ab.props.give(n)
			_mail.remove_at(i)
		i -= 1

# ---- the hamster ball ----
func _run_ball(dt: float) -> void:
	var on: bool = float(ctx.me.get("ball", 0.0)) > 0.0 and not ctx.player.down
	if on != _ball:
		_ball = on
		if on:
			ab.moves.start(SpellMoves.BALL)
			_roll_loop = ab.loop("hamster_loop", Vector3.INF, 0.6)
			ab.sound("hamster_cast")
		else:
			if ab.moves.mode == SpellMoves.BALL:
				ab.moves.mode = SpellMoves.NONE
			_roll_loop = ab.loop_end(_roll_loop)
			ab.sound("hamster_end")
			ctx.player.rig.fov_add = 0.0
	if on:
		if ab.moves.mode == SpellMoves.NONE:
			ab.moves.start(SpellMoves.BALL)
		ctx.player.rig.fov_add = move_toward(ctx.player.rig.fov_add, clampf(ab.moves.ball_v.length() * 0.8, 0.0, 11.0), dt * 40.0)
		if ab.moves.bumped > 3.0:
			ctx.player.shake(clampf(ab.moves.bumped * 0.05, 0.1, 0.6))
			ab.vfx.whose(true)
			ab.vfx.stars(ctx.player.pos + AbilityRules.look(ctx.player.yaw, 0.0) * 1.6 + Vector3.UP, 0.8, SHIELD, 6.0, 0.12)
			ab.words.say(ctx.player.pos + AbilityRules.look(ctx.player.yaw, 0.0) * 2.2 + Vector3.UP * 1.5, Data.text("spells.boing"), CREAM, 0.7, 0.4)
			ab.sound("hamster_impact", Vector3.INF, clampf(ab.moves.bumped / 12.0, 0.3, 1.0))
		ab.moves.bumped = 0.0

func tick(dt: float) -> void:
	ward.tick(dt)
	_run_plates(dt)
	_run_stances(dt)
	_run_ball(dt)

func reset() -> void:
	ward.reset()
	for p: Array in _plates:
		ab.props.give(p[1])
		ab.loop_end(int((p[0] as SpellShow).bag.get("loop", 0)))
	_plates.clear()
	while not _stances.is_empty():
		_stop_stance(_stances[0].s)
	for m: Array in _mail:
		ab.props.give(m[0])
	_mail.clear()
	_roll_loop = ab.loop_end(_roll_loop)
	_ball = false
