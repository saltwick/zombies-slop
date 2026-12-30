extends SpellSchool
## Fire. Everything is made of the same boiling stuff: a ball in the hand, a ball that flies, a blast that rolls outwards, a stream that sticks. A stronger
## spell is the same picture with a bigger radius, so an upgraded Fireball grows into the blast that clears a room.

const HOT := Color("ff8a2a")
const FIRE := SpellVfx.Pal8.FIRE

var flight: SpellFlight
var _held: Array[SpellShow] = []      # fireballs that are still growing in somebody's hand
var _paint: Array[SpellShow] = []
var _suns: Array[SpellShow] = []
var _send_t: float = 0.0

func ready_up() -> void:
	flight = SpellFlight.new(ab, _ball_lands)

func begin(s: SpellShow) -> void:
	match s.spell:
		"fireball":
			if s.n("charge") > 0.0 and not s.free:
				_hold_ball(s)
			else:
				_throw(s, 0.0)
		"firewall": _start_paint(s)
		"mini_nuke": _start_sun(s)

func heard(s: SpellShow, e: Dictionary) -> void:
	match str(e.get("spell", s.spell if s else "")):
		"fireball":
			match str(e.get("a", "")):
				"throw":
					if s:
						s.row["r"] = float(e.get("r", s.n("r")))
						s.bag["nuke"] = e.get("nuke", false)
						if _held.has(s):
							s.o = e.get("o", s.o)
							s.d = e.get("d", s.d)
							_throw(s, float(e.get("share", 0.0)))
				"let_go":
					if s and _held.has(s):
						s.o = ab.eye()
						s.d = ab.look()
						_throw(s, _k(s))
				"land":
					if s:
						s.row["r"] = float(e.get("r", s.n("r", 3.2)))
						s.bag["nuke"] = e.get("nuke", s.bag.get("nuke", false))
						s.bag["k"] = float(e.get("share", s.bag.get("k", 0.0)))
						_let_go(s)
						flight.heard(s, e["pos"])
				"end":
					if s:
						_let_go(s)
						s.over = true
		"firewall":
			if str(e.get("a", "")) == "leap":
				_leap(e)
			elif s and (e.get("a") == "end" or e.get("a") == "let_go"):
				_stop_paint(s)
		"mini_nuke":
			match str(e.get("a", "")):
				"land": _boom(s, e)
				"let_go": _cancel(s)
				"end": _fizzle(s)

func refused(s: SpellShow, why: String) -> void:
	super(s, why)
	_let_go(s)
	_stop_paint(s)
	_fizzle(s)

# ---- Fireball ----
func _k(s: SpellShow) -> float:
	return clampf(s.t / maxf(0.1, s.n("charge", 1.0)), 0.0, 1.0)

static func ball_size(k: float, nuke: bool = false) -> float:
	return 0.30 + 0.42 * k + (0.35 if nuke else 0.0)

## It stays in the hand and grows: the longer the hotter.
func _hold_ball(s: SpellShow) -> void:
	_held.append(s)
	s.bag["loop"] = ab.loop("mini_nuke_loop", Vector3.INF if s.mine else ab.feet(s.pid), 0.55)
	if s.mine:
		ab.busy(s, true)
		ab.sound("fireball_cast", Vector3.INF, 0.5, 0.8)
	else:
		s.bag["orb"] = ab.looks.orb(FIRE)

func _let_go(s: SpellShow) -> void:
	if not _held.has(s):
		return
	_held.erase(s)
	ab.loop_end(int(s.bag.get("loop", 0)))
	ab.looks.orb_back(s.bag.get("orb"))
	s.bag["orb"] = null
	var l: SpellVfx.Lamp = s.bag.get("lamp")
	if l and l.turn == int(s.bag["turn"]):
		ab.vfx.lamp_off(l)
	if s.mine:
		ab.hand.gather = -1.0
		ab.hand.swell = 1.0
		ctx.player.rig.fov_add = 0.0
		if ab.running == s:
			ab.running = null
		ab.hand.release()

func _grow_ball(s: SpellShow, dt: float) -> void:
	var k: float = _k(s)
	var full: bool = k >= 1.0
	var at: Vector3 = ab.hand_at(s.pid)
	if not at.is_finite() or s.t > 20.0:
		_let_go(s)
		s.over = true
		return
	var v: SpellVfx = ab.vfx
	v.whose(s.mine)
	if s.mine:
		ab.hand.gather = 0.55 + 0.45 * k
		ab.hand.swell = (1.0 + 0.75 * k) * (1.0 + 0.04 * k * sin(ab.clock * 30.0))
		ctx.player.rig.fov_add = -5.0 * k * k
		if k > 0.6:
			ctx.player.shake(0.10 * (k - 0.5) * dt * 20.0)
	elif s.bag.get("orb"):
		var o: MeshInstance3D = s.bag["orb"]
		o.position = at + Vector3.UP * (0.12 + ball_size(k) * 0.8)
		o.scale = Vector3.ONE * ball_size(k)
	# heat is sucked in from all round
	s.bag["in"] = float(s.bag.get("in", 0.0)) + dt * (14.0 + 30.0 * k) * v.many
	var mid: Vector3 = at if s.mine else at + Vector3.UP * (0.12 + ball_size(k) * 0.8)
	while float(s.bag["in"]) > 1.0:
		s.bag["in"] = float(s.bag["in"]) - 1.0
		var d: Vector3 = SpellVfx._ball()
		var far: float = randf_range(0.5, 0.9) * (1.0 + k)
		if s.mine: # not between my eye and the zombies
			d = (d + ab.look() * 0.7).normalized()
		v.bit(SpellVfx.SPARK, FIRE, mid + d * far, d * -far * 3.0, 0.02 + 0.015 * k, 0.012, 0.32, 0.0, 0.4, 3.2, Color.WHITE, 0.3)
	var l: SpellVfx.Lamp = s.bag.get("lamp")
	if l == null:
		l = v.lamp(mid, FIRE, 1.0, 5.0, INF, 1.6)
		if l:
			l.flick = 0.2
			s.bag["lamp"] = l
			s.bag["turn"] = l.turn
	elif l.turn == int(s.bag["turn"]):
		l.node.position = mid
		l.power = 1.0 + 2.6 * k
		l.node.omni_range = 5.0 + 7.0 * k
	if full and not s.bag.get("full", false):
		s.bag["full"] = true
		v.glow(mid + (ab.look() * 0.4 if s.mine else Vector3.ZERO), 0.9, FIRE, 0.3, 0.5)
		ab.sound("firewall_cast", Vector3.INF if s.mine else mid, 0.5, 1.4)

func _throw(s: SpellShow, k: float) -> void:
	_let_go(s)
	s.bag["k"] = k
	if s.n("charge") > 0.0 and not s.bag.has("nuke"): # the sim will say; until then a good guess
		s.row["r"] = s.n("r", 3.2) * (1.0 + k)
	flight.fire(s, FIRE, ball_size(k, s.bag.get("nuke", false)))
	if s.mine:
		ab.sound("fireball_cast", Vector3.INF, 1.0, 1.0 - 0.25 * k)
		ctx.player.kick(0.5 + 1.2 * k)

func _ball_lands(s: SpellShow, at: Vector3, _wall: bool) -> void:
	s.bag["at"] = at
	var r: float = s.n("r", 3.2)
	var k: float = float(s.bag.get("k", 0.0))
	if s.bag.get("nuke", false):
		nuke(at, r, s.mine)
		return
	ab.vfx.whose(s.mine)
	ab.vfx.explode(at, r, FIRE, 1.0 + k)
	ab.sound("fireball_impact", at, 1.0, 1.0 - 0.22 * k)
	ab.shake(at, 0.28 + 0.4 * k, 12.0 + 10.0 * k)

## The big one: a ball that fills the room from the middle out, a pillar that rolls up into a cap, a floor that glows on.
func nuke(at: Vector3, r: float, mine: bool) -> void:
	var v: SpellVfx = ab.vfx
	v.whose(mine)
	var y: float = ctx.grid.floor_at(at + Vector3.UP * 0.4)
	var foot := Vector3(at.x, y, at.z)
	var top: float = minf(r * 0.85, AbilityRules.headroom(ctx.grid, foot, r) - 0.4)
	v.explode(foot + Vector3.UP * minf(1.4, top * 0.5), r * 0.62, FIRE, 3.0)
	v.lamp(foot + Vector3.UP * minf(2.5, top * 0.7), FIRE, 6.0, r * 2.4, 1.1, 9.0)
	v.mark(SpellVfx.Mark.FRONT, FIRE, foot, r * 1.1, wave_secs(r) * 1.35)
	v.mark(SpellVfx.Mark.SCORCH, FIRE, foot, r * 0.72, 14.0)
	v.mark(SpellVfx.Mark.CRACK, FIRE, foot, r * 0.5, 9.0)
	v.dust(foot + Vector3.UP * 0.3, r * 1.05, Color("5a4650"), 14.0)
	var steps: int = 5
	for i: int in steps: # the pillar, and the cap it rolls into
		var u: float = float(i + 1) / steps
		v.later(0.05 * i + 0.04, func() -> void:
			v.blaze(foot + Vector3.UP * top * u * 0.85, r * lerpf(0.24, 0.20, u), FIRE, 8.0, 0.75, 1.2))
	v.later(0.22, func() -> void:
		for i: int in 7:
			var a: float = TAU * i / 7.0
			v.blaze(foot + Vector3(cos(a) * r * 0.26, top * 0.86, sin(a) * r * 0.26), r * 0.20, FIRE, 3.0, 0.85, 0.3)
		v.smoke(foot + Vector3.UP * top * 0.85, r * 0.55, Color("3b2b30"), 14.0, 2.6, 0.5))
	for i: int in 6: # it goes on outside
		var a: float = TAU * (i + randf()) / 6.0
		var p: Vector3 = foot + Vector3(cos(a), 0.0, sin(a)) * r * randf_range(0.6, 0.85)
		v.later(wave_secs(r) * 0.7 + randf() * 0.12, func() -> void:
			if ctx.grid.node_at(p + Vector3.UP * 0.4) >= 0:
				v.blaze(p + Vector3.UP * 0.3, r * 0.15, FIRE, 5.0, 0.6, 0.9))
	ab.sound("mini_nuke_impact", at)
	ab.shake(at, 0.85, 34.0)
	if mine:
		ctx.player.rig.fov += 8.0 * float(ctx.setting("shake"))

# ---- Fire Wall ----
func _start_paint(s: SpellShow) -> void:
	s.bag["stream"] = FireStream.new(ab, s)
	s.bag["loop"] = ab.loop("firewall_loop", Vector3.INF if s.mine else s.o, 0.8)
	_paint.append(s)
	if s.mine:
		ab.busy(s, true)
		ab.sound("firewall_cast")
		ctx.player.kick(0.25)

func _stop_paint(s: SpellShow) -> void:
	if not _paint.has(s):
		return
	_paint.erase(s)
	var f: FireStream = s.bag["stream"]
	f.close()
	ab.loop_end(int(s.bag.get("loop", 0)))
	ab.sound("firewall_end", Vector3.INF if s.mine else f.head(), 0.7)
	ab.done(s)

func _run_paint(s: SpellShow, dt: float) -> void:
	var f: FireStream = s.bag["stream"]
	var o: Vector3 = ab.eye() if s.mine else ab.feet(s.pid) + Vector3.UP * 1.6
	if not o.is_finite():
		_stop_paint(s)
		return
	f.tick(dt, o, ab.look() if s.mine else _look_of(s.pid))
	if s.mine:
		if f.over:
			s.bag["held"] = false
			ab._send(s, "release")
			_stop_paint(s)
	else:
		ab.loop_at(int(s.bag.get("loop", 0)), f.head())
		if s.t > 9.0:
			_stop_paint(s)

func _look_of(pid: int) -> Vector3:
	var v: PView = ctx.players.get(pid)
	return AbilityRules.look(v.yaw, v.pitch) if v else Vector3.FORWARD

## The fire jumps over to somebody or to the next wall.
func _leap(e: Dictionary) -> void:
	var a: Vector3 = e["from"]
	var b: Vector3 = e["to"]
	var v: SpellVfx = ab.vfx
	v.whose(ab.mine(e))
	var l: float = a.distance_to(b)
	for i: int in v.count(8.0 + l * 4.0):
		var k: float = randf()
		var secs: float = 0.30 + 0.05 * l
		v.bit(SpellVfx.FLAME, FIRE, a + Vector3.UP * 0.4 + SpellVfx._ball() * 0.15, (b - a) / secs + Vector3.UP * 5.0 * secs, 0.16, 0.42, secs * 1.15, -10.0, 0.05, 1.8, Color.WHITE, 0.6, k * 0.16)
	v.later(0.3 + 0.05 * l, func() -> void: v.blaze(b, 0.9, FIRE, 6.0, 0.4))
	ab.sound("firewall_impact", b, 0.7)

# ---- Fire Blast, no longer sold; its blast is that of a fully charged Fireball ----
func _start_sun(s: SpellShow) -> void:
	s.bag["sun"] = ab.props.take("sun")
	s.bag["mark"] = ab.marks.take()
	s.bag["loop"] = ab.loop("mini_nuke_loop", Vector3.INF if s.mine else ab.feet(s.pid), 0.9)
	_suns.append(s)
	if s.mine:
		ab.busy(s, true)
		ab.sound("mini_nuke_cast")
		if ctx.stats.value("charge_walk", 0.0, AbilityRules.tags("mini_nuke")) <= 0.0:
			ab.moves.slow = s.n("charge_move", 0.45)

func _drop_sun(s: SpellShow) -> void:
	if s == null or not _suns.has(s):
		return
	_suns.erase(s)
	ab.props.give(s.bag.get("sun"))
	ab.marks.give(s.bag.get("mark"))
	ab.loop_end(int(s.bag.get("loop", 0)))
	if s.mine:
		ab.moves.slow = 1.0
		ctx.player.rig.fov_add = 0.0
	ab.done(s)

func _cancel(s: SpellShow) -> void:
	if s and s.t < s.n("charge") - 0.05:
		_fizzle(s)

func _fizzle(s: SpellShow) -> void:
	if s == null or not _suns.has(s):
		return
	var at: Vector3 = (s.bag["sun"] as Node3D).position
	ctx.fx.smoke(at, Color("6a5560"), 5, 0.2, 0.3)
	ab.sound("mini_nuke_end", at)
	_drop_sun(s)

func _boom(s: SpellShow, e: Dictionary) -> void:
	_drop_sun(s)
	nuke(e["pos"] + Vector3.UP * 0.6, float(e.get("r", 9.0)), ab.mine(e))

func _run_sun(s: SpellShow) -> void:
	var k: float = clampf(s.t / s.n("charge", 2.2), 0.0, 1.0)
	var p: Vector3 = ab.feet(s.pid)
	if not p.is_finite():
		_drop_sun(s)
		return
	var sun: Node3D = s.bag["sun"]
	var own: bool = s.mine and not ctx.player.free_cam
	sun.visible = not own           # in my own view it grows in my hand
	var size: float = 1.2 + 7.5 * k * k
	sun.position = p + Vector3.UP * (2.35 + 0.5 * k)
	sun.scale = Vector3.ONE * size
	sun.rotation.z = s.t * (1.0 + 5.0 * k)
	sun.rotation.y = ab.yaw_of(s.pid) + PI
	if own and ab.hand.held:
		ab.hand.held.scale = Vector3.ONE * (1.0 + 1.1 * k * k) * (1.0 + 0.05 * sin(s.t * (12.0 + 26.0 * k)))
		ctx.player.rig.fov_add = -6.0 * k * k
	ab.marks.put(s.bag.get("mark"), Vector3(p.x, ctx.grid.floor_at(p), p.z), s.n("r", 9.0), SpellMarks.FILL, HOT, k)
	ab.loop_at(int(s.bag.get("loop", 0)), p)
	if s.t > s.n("charge", 2.2) + 1.2: # nobody told us how it ended
		_drop_sun(s)

## Fire out of the way out of a hole.
func geyser(at: Vector3, r: float) -> void:
	var v: SpellVfx = ab.vfx
	v.whose(true)
	var top: float = minf(6.5, AbilityRules.headroom(ctx.grid, at, 6.5))
	for i: int in 6:
		v.later(0.06 * i, func() -> void:
			v.blaze(at + Vector3.UP * top * i / 7.0, maxf(0.7, r * 0.35), FIRE, 6.0, 0.6, 1.8))
	v.sparks(at + Vector3.UP * 0.5, r, FIRE, 26.0, Vector3.UP)
	v.lamp(at + Vector3.UP * 2.0, FIRE, 4.0, 10.0, 0.7, 3.0)
	v.mark(SpellVfx.Mark.FRONT, FIRE, at, r, 0.4)

func tick(dt: float) -> void:
	flight.tick(dt)
	for s: SpellShow in _held.duplicate():
		_grow_ball(s, dt)
	_send_t -= dt
	var i: int = _paint.size() - 1
	while i >= 0:
		var s: SpellShow = _paint[i]
		_run_paint(s, dt)
		if s.mine and _send_t <= 0.0 and s.bag.get("held", false):
			_send_t = 0.07
			ab._send(s, "hold")
		i -= 1
	i = _suns.size() - 1
	while i >= 0:
		_run_sun(_suns[i])
		i -= 1

func reset() -> void:
	flight.reset()
	while not _held.is_empty():
		_let_go(_held[0])
	while not _paint.is_empty():
		_stop_paint(_paint[0])
	while not _suns.is_empty():
		_drop_sun(_suns[0])
