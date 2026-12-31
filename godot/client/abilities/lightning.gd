extends SpellSchool
## Lightning: thick bolts with side arms that jump from one to the next, a ball of it that hops round the room, and feet that crackle when somebody is
## in a rush. Everything has corners. How thick a bolt is says how much it hurts.

const YELLOW := Color("ffd22e")

## Ball lightning: hangs in the air, reaches for walls and floor, hops in an arc.
class Ball:
	var orb: MeshInstance3D
	var at: Vector3
	var from: Vector3
	var to: Vector3
	var hop: float = -1.0         # seconds since it left, -1 = it hangs
	var secs: float = 0.3
	var end: float = 0.0
	var t: float = 0.0
	var due: float = 0.0
	var lamp: SpellVfx.Lamp
	var turn: int = 0
	var loop: int = 0
	var mine: bool = false

const SHOCK := SpellVfx.Pal8.SHOCK
const BLIP := SpellVfx.Pal8.BLIP      # the ball is cold blue: yellow and round looks like fire
const BLUE := Color("a9c4ff")
const HANG := 1.2                # metres over the floor

var _streams: Array[SpellShow] = []
var _arcs: MultiMesh
var _balls: Dictionary[int, Ball] = {}
var _rush: Dictionary[int, Dictionary] = {}   # player -> {end, foot, last, t}
var _runs: Array[SpellShow] = []      # who runs for the bus
var _claps: Array = []                # [left hand, right hand, seconds, size]
var _clouds: Dictionary = {}          # summon id -> [prop, player id]
var _mine_t: float = -9.0             # my last first hop, already drawn
var _slam: SpellShow = null
var _lock: MeshInstance3D = null
var _lock_z: ZView = null
var _lock_t: float = 0.0

func ready_up() -> void:
	_arcs = ab.looks.bolt_pool(60) # four hands, up to fourteen jumps each
	ctx.on("chain", _on_chain)
	ctx.on("roster", func(_e: Dictionary) -> void:
		for row: Dictionary in ctx.G["players"]:
			if row.has("rush"):
				_shoes(row["id"], row["rush"]["left"]))
	ctx.on("summon", _on_summon)
	ab.moves.landed_slam.connect(_slam_lands)

func begin(s: SpellShow) -> void:
	match s.spell:
		"chain_lightning":
			if s.mine and not s.free:
				ab.sound("chain_lightning_cast")
				var z: ZView = ctx.zombies.get(s.target)
				ab.vfx.whose(true)
				_leaves(ab.hand.tip(), s.d)
				if z:
					_mine_t = ab.clock
					var to: Vector3 = z.pos + Vector3.UP * z.height * 0.6
					ab.vfx.later(0.05, func() -> void: _hop(ab.hand.tip(), to, 1.15)) # the hand has to be up
			if s.free:
				s.over = true
			else:
				s.bag["targets"] = [s.target] if s.target != 0 else []
				_streams.append(s)
		"rush":
			if s.mine and not s.free:
				ab.sound("rush_cast")
				ab.vfx.whose(true)
				_leaves(ab.hand.tip(), Vector3.UP)
		"thunderclap":
			if s.mine and not s.free:
				ab.sound("thunderclap_cast")
				var p = ctx.player
				if not p.on_ground and p.pos.y - ctx.grid.floor_at(p.pos) > 0.6:
					_slam = s
					ab.busy(s, false)
					ab.moves.start(SpellMoves.SLAM, s)
				else:
					_clap(p.pos, s.n("r"), s, true)
		"lightning_sprint":
			s.bag["last"] = ab.feet(s.pid)
			s.bag["t"] = 0.0
			s.bag["loop"] = ab.loop("lightning_sprint_loop", Vector3.INF if s.mine else ab.feet(s.pid), 0.7)
			_runs.append(s)
			if s.mine:
				ab.sound("lightning_sprint_cast")
				ab.moves.fast = s.n("speed_mul", 1.9)
				ab.moves.air_left = ctx.stats.value("air_run", 0.0, AbilityRules.tags("lightning_sprint"))
				ctx.player.rig.fov += 12.0 * float(ctx.setting("shake"))

func heard(s: SpellShow, e: Dictionary) -> void:
	match str(e.get("spell", s.spell if s else "")):
		"thunderclap":
			if e.get("a") == "land" and not (s and s.landed):
				_clap(e["pos"], float(e.get("r", 8.0)), s, ab.mine(e))
		"chain_lightning":
			match str(e.get("a", "")):
				"stream":
					if s and not s.over:
						var ids: Array = e["targets"]
						s.bag["targets"] = ids
						s.target = int(ids[0]) if not ids.is_empty() else 0
				"stream_end", "let_go":
					if s:
						_end_stream(s)
				"ball": _ball_comes(e)
				"hop": _ball_hops(e)
				"end": _ball_goes(int(e.get("id", 0)))
		"rush":
			match str(e.get("a", "")):
				"land": _rush_lands(e)
				"bump": _bump(e)
		"lightning_sprint":
			if e.get("a") == "end" and s:
				_stop_run(s)

func refused(s: SpellShow, why: String) -> void:
	super(s, why)
	_stop_run(s)
	if _slam == s:
		_slam = null
		ab.moves.mode = SpellMoves.NONE

# ---- the held arc ----
func _end_stream(s: SpellShow) -> void:
	_streams.erase(s)
	s.over = true
	if s.bag.get("loop", 0):
		ab.loop_end(s.bag["loop"])
		s.bag.erase("loop")
		ab.sound("chain_lightning_end", Vector3.INF if s.mine else ab.hand_at(s.pid), 0.55)

func _draw_streams() -> void:
	if _streams.is_empty() and _arcs.visible_instance_count == 0:
		return
	var count: int = 0
	for i: int in range(_streams.size() - 1, -1, -1):
		var s: SpellShow = _streams[i]
		if s.over:
			_end_stream(s)
			continue
		if s.t < s.n("pulse"):
			continue
		var q: PView = ctx.players.get(s.pid)
		if not s.mine and q == null:
			continue
		if not s.mine:
			q.cast = "hold"
			q.cast_t = 0.25
		var a: Vector3 = ab.hand_at(s.pid)
		if not a.is_finite():
			continue
		if ctx.audio and s.t >= float(s.bag.get("listen", 0.0)):
			# A guest may walk into earshot after the cast or lose a voice to a louder sound.
			s.bag["listen"] = s.t + 0.25
			if not ctx.audio.level(int(s.bag.get("loop", 0)), 0.8):
				s.bag["loop"] = ab.loop("chain_lightning_loop", Vector3.INF if s.mine else a, 0.8)
		if not s.mine:
			ab.loop_at(int(s.bag.get("loop", 0)), a)
		if not ab.vfx.near(a, 70.0):
			continue
		var first: int = count
		for id: int in s.bag["targets"]:
			var z: ZView = ctx.zombies.get(id)
			if z != null:
				var b: Vector3 = z.pos + Vector3.UP * z.height * 0.6
				count = _arc(count, a, b, 0.040 if count == first else 0.024)
				a = b
		if count == first:
			var d: Vector3 = ab.look() if s.mine else AbilityRules.look(q.yaw, q.pitch)
			var search: Vector3 = (d + Vector3(sin(ab.clock * 7.0), cos(ab.clock * 9.0), sin(ab.clock * 5.0)) * 0.09).normalized()
			count = _arc(count, a, a + search * ctx.grid.ray(a, search, 2.8 + sin(ab.clock * 8.0) * 0.6), 0.03)
	_arcs.visible_instance_count = count

func _arc(i: int, a: Vector3, b: Vector3, width: float) -> int:
	if i >= _arcs.instance_count or a.distance_squared_to(b) < 0.01:
		return i
	var gain: float = float(ctx.setting("flashes"))
	_arcs.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT * maxf(0.001, gain), Vector3.UP, b - a), a))
	_arcs.set_instance_custom_data(i, Color(0.0, (i + 1) * 0.027, width, -1.0))
	_arcs.set_instance_color(i, Color(YELLOW.srgb_to_linear(), 0.75))
	return i + 1

# ---- bolts ----
## Tears itself out of a hand.
func _leaves(at: Vector3, d: Vector3) -> void:
	ab.vfx.glow(at + d * 0.3, 0.5, SHOCK, 0.14, 0.3)
	ab.vfx.sparks(at + d * 0.2, 0.5, SHOCK, 9.0, d, 0.022)

## One jump. big 1 = a cast of mine, less for what runs on or comes from bullets.
func _hop(a: Vector3, b: Vector3, big: float, c: Color = YELLOW, tone: int = SHOCK) -> void:
	var v: SpellVfx = ab.vfx
	ab.looks.bolt(a, b, c, 0.062 * big, 0.32 + 0.12 * big, minf(1.0, big))
	if big > 0.45:
		ab.looks.bolt(a, b, c, 0.026 * big, 0.24, 0.5)
	v.glow(b, 0.5 + 0.5 * big, tone, 0.16, 0.34)
	v.sparks(b, 0.3 + 0.5 * big, tone, 3.0 + 9.0 * big, (b - a).normalized() * 0.5, 0.024 + 0.014 * big)
	if big > 0.45:
		v.lamp(b, tone, 2.8 * big, 6.0, 0.28, 1.3 * big)
		var foot := Vector3(b.x, ctx.grid.floor_at(b), b.z)
		if b.y - foot.y < 2.2:
			v.mark(SpellVfx.Mark.FORK, tone, foot, 0.9 + 0.5 * big, 1.8)
			ab.looks.bolt(b, foot + Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5)), c, 0.04 * big, 0.22)
		v.bit(SpellVfx.SMOKE, 0, b + Vector3.UP * 0.3, Vector3(0, 0.8, 0), 0.15, 0.5, 0.9, 0.3, 1.0, 1.0, Color(0.10, 0.09, 0.12, 0.34), 1.0, 0.08)

func _on_chain(e: Dictionary) -> void:
	var pts: Array = e.get("pts", [])
	var how: String = str(e.get("look", ""))
	var by: int = int(e.get("by", 0))
	if pts.is_empty():
		return
	if how == "" and by == ctx.my_id and ab.clock - _mine_t < 0.6 and pts.size() == 2:
		_mine_t = -9.0
		return # I saw that one already
	if not ab.vfx.near(pts[0], 70.0):
		return
	ab.vfx.whose(by == ctx.my_id or by == 0)
	var big: float = {"spark": 0.42, "ball": 0.7, "storm": 1.5}.get(how, 1.0)
	var c: Color = BLUE if how == "ball" else YELLOW
	var tone: int = BLIP if how == "ball" else SHOCK
	for i: int in pts.size() - 1:
		var a: Vector3 = pts[i]
		if i == 0:
			if how == "" and by != 0:
				var h: Vector3 = ab.hand_at(by)
				a = h if h.is_finite() else a
			elif how == "ball":
				a = _nearest_ball(a)
		if i == 0:
			_hop(a, pts[1], big, c, tone)
		else: # it runs from one to the next, quicker than anybody can count
			ab.vfx.later(i * 0.05, _hop.bind(a, pts[i + 1], big * maxf(0.62, 1.0 - 0.08 * i), c, tone))
	match how:
		"spark": ab.sound("rush_bump", pts[-1], 0.35, randf_range(1.15, 1.4))
		"storm": ab.sound("storm_impact", pts[-1], 0.7)
		"ball": ab.sound("chain_lightning_impact", pts[-1], 0.45, 1.25)
		_: ab.sound("chain_lightning_impact", pts[-1], 0.8)

## Runs over the floor from the middle out.
func crackle(at: Vector3, r: float) -> void:
	var turn: float = randf() * TAU
	for i: int in 6:
		var a: float = turn + i * TAU / 6.0 + randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0.0, sin(a))
		ab.looks.bolt(at + Vector3.UP * 0.12, at + d * r * randf_range(0.7, 1.0) + Vector3.UP * 0.15, YELLOW, 0.05 + 0.008 * r, 0.36, 0.8)
	ab.vfx.mark(SpellVfx.Mark.FORK, SHOCK, at, r, 2.4)
	ab.vfx.glow(at + Vector3.UP * 0.5, r * 1.1, SHOCK, 0.2, 0.6)
	ab.vfx.lamp(at + Vector3.UP, SHOCK, 3.0, r * 2.5 + 2.0, 0.35, 2.0)

# ---- ball lightning ----
func _nearest_ball(p: Vector3) -> Vector3:
	for b: Ball in _balls.values():
		if b.at.distance_to(p) < 2.5:
			return b.at
	return p

func _ball_comes(e: Dictionary) -> void:
	var id: int = int(e.get("id", 0))
	if _balls.has(id):
		return
	var b := Ball.new()
	b.at = e["pos"]
	b.end = ab.clock + float(e.get("secs", 8.0)) + 1.0
	b.mine = ab.mine(e)
	b.orb = ab.looks.orb(BLIP, true)
	ab.vfx.whose(b.mine)
	b.lamp = ab.vfx.lamp(b.at, BLIP, 2.2, 8.0, INF, 1.6)
	if b.lamp:
		b.turn = b.lamp.turn
		b.lamp.flick = 0.35
	b.loop = ab.loop("chain_lightning_loop", b.at, 0.7)
	_balls[id] = b
	ab.vfx.glow(b.at, 1.8, BLIP, 0.25, 0.8)
	ab.vfx.sparks(b.at, 1.2, BLIP, 14.0)
	ab.sound("rush_cast", b.at, 0.8, 1.3)

func _ball_hops(e: Dictionary) -> void:
	var b: Ball = _balls.get(int(e.get("id", 0)))
	if b == null:
		return
	b.from = b.at
	b.to = e["to"]
	b.secs = maxf(0.05, float(e.get("secs", 0.3)))
	b.hop = 0.0
	ab.vfx.whose(b.mine)
	ab.vfx.sparks(b.at, 0.4, BLIP, 6.0, Vector3.UP)
	ab.sound("rush_bump", b.at, 0.5, 0.8)

func _ball_goes(id: int) -> void:
	var b: Ball = _balls.get(id)
	if b == null:
		return
	_balls.erase(id)
	ab.looks.orb_back(b.orb)
	if b.lamp and b.lamp.turn == b.turn:
		ab.vfx.lamp_off(b.lamp)
	ab.loop_end(b.loop)
	ab.vfx.whose(b.mine)
	ab.vfx.glow(b.at, 2.0, BLIP, 0.22, 0.8)
	ab.vfx.sparks(b.at, 1.6, BLIP, 20.0)
	for i: int in 4:
		ab.looks.bolt(b.at, b.at + SpellVfx._ball() * 1.4, BLUE, 0.05, 0.25, 0.5)
	ab.sound("chain_lightning_end", b.at)

func _run_ball(id: int, b: Ball, dt: float) -> void:
	b.t += dt
	if ab.clock > b.end:
		_ball_goes(id)
		return
	var size: float = 0.40 * pop(b.t / 0.3) * (1.0 + 0.10 * sin(b.t * 17.0) * sin(b.t * 7.0))
	var stretch: float = 0.0
	if b.hop >= 0.0:
		b.hop += dt
		var k: float = b.hop / b.secs
		b.at = b.from.lerp(b.to, minf(1.0, k)) + Vector3.UP * sin(minf(1.0, k) * PI) * (0.35 + 0.16 * b.from.distance_to(b.to))
		stretch = 1.0
		if k >= 1.0:
			b.hop = -1.0
			ab.vfx.whose(b.mine)
			ab.vfx.glow(b.at, 1.1, BLIP, 0.14, 0.6)
			ab.vfx.sparks(b.at, 0.6, BLIP, 8.0)
	if b.orb:
		b.orb.position = b.at + Vector3.UP * (0.08 * sin(b.t * 5.0) if b.hop < 0.0 else 0.0)
		b.orb.scale = Vector3.ONE * maxf(0.01, size)
	if b.lamp and b.lamp.turn == b.turn:
		b.lamp.node.position = b.at
	ab.loop_at(b.loop, b.at)
	b.due -= dt
	if b.due <= 0.0 and ab.vfx.near(b.at, 40.0):
		ab.vfx.whose(b.mine)
		b.due = 0.05 if stretch > 0.0 else 0.10
		if stretch > 0.0:
			ab.vfx.bit(SpellVfx.WISP, BLIP, b.at, SpellVfx._ball() * 0.4, 0.20, 0.08, 0.35, 0.0, 1.0, 1.4, Color.WHITE, 0.3)
		else: # it feels for the floor and the walls
			var d: Vector3 = SpellVfx._ball()
			d.y -= 0.35
			d = d.normalized()
			var far: float = ctx.grid.ray(b.at, d, 2.4)
			if far < 2.35:
				ab.looks.bolt(b.at + d * 0.2, b.at + d * far, BLUE, 0.035, 0.20, 0.5)
				ab.vfx.bit(SpellVfx.SPARK, BLIP, b.at + d * (far - 0.05), -d * 1.5 + SpellVfx._ball() * 1.5, 0.03, 0.01, 0.35, -6.0, 1.0, 2.6, Color.WHITE, 0.3)
			else:
				ab.looks.bolt(b.at, b.at + d * randf_range(0.5, 0.9), BLUE, 0.03, 0.16)

# ---- Rush: everybody's shoes are on it ----
func _shoes(pid: int, secs: float) -> void:
	_rush[pid] = {"end": ab.clock + secs, "foot": 1.0, "last": ab.feet(pid), "t": 0.0, "began": ab.clock}

func _rush_lands(e: Dictionary) -> void:
	var at: Vector3 = e["pos"]
	var r: float = float(e.get("r", 8.0))
	var v: SpellVfx = ab.vfx
	v.whose(ab.mine(e))
	v.mark(SpellVfx.Mark.FRONT, SHOCK, at, r, 0.5)
	v.mark(SpellVfx.Mark.FORK, SHOCK, at, r * 0.45, 1.8)
	v.glow(at + Vector3.UP * 0.6, 2.6, SHOCK, 0.22, 0.6)
	v.lamp(at + Vector3.UP * 1.2, SHOCK, 3.2, r * 1.6, 0.4, 2.0)
	v.dust(at + Vector3.UP * 0.1, r * 0.5, Color("cfc3a8"), 10.0)
	for pid: int in e.get("pids", [int(e.get("pid", 0))]):
		var p: Vector3 = ab.feet(pid)
		if not p.is_finite():
			continue
		_shoes(pid, float(e.get("secs", 7.0)))
		if not (pid == ctx.my_id and not ctx.player.free_cam):
			ab.looks.bolt(at + Vector3.UP * 0.4, p + Vector3.UP * 0.9, YELLOW, 0.07, 0.4, 0.7)
			for i: int in 3: # it climbs up them once
				var a: float = randf() * TAU
				ab.looks.bolt(p + Vector3(cos(a) * 0.4, 0.05, sin(a) * 0.4), p + Vector3(-cos(a) * 0.35, 1.7, -sin(a) * 0.35), YELLOW, 0.045, 0.35, 0.6)
	ab.sound("rush_impact", at if not e.get("pids", []).has(ctx.my_id) else Vector3.INF)
	if _rush.has(ctx.my_id) and not ctx.player.free_cam:
		ctx.player.rig.fov += 9.0 * float(ctx.setting("shake"))

func _bump(e: Dictionary) -> void:
	var p: Vector3 = e["pos"]
	ab.vfx.whose(ab.mine(e))
	var mid: Vector3 = p + Vector3.UP * 1.0
	ab.vfx.glow(mid, 1.1, SHOCK, 0.15, 0.7)
	ab.vfx.sparks(mid, 0.8, SHOCK, 12.0)
	for i: int in 3:
		ab.looks.bolt(mid + SpellVfx._ball() * 0.2, mid + SpellVfx._ball() * 0.9, YELLOW, 0.05, 0.24, 0.6)
	ab.sound("rush_bump", p, 0.8, randf_range(0.9, 1.1))

func _run_rush(dt: float) -> void:
	for pid: int in _rush.keys():
		var q: Dictionary = _rush[pid]
		var row: Dictionary = ctx.me if pid == ctx.my_id else ctx.row(pid)
		if row.has("rush") and float((row["rush"] as Dictionary).get("left", 0.0)) > 0.0:
			q["end"] = ab.clock + float(row["rush"]["left"])
		var p: Vector3 = ab.feet(pid)
		if ab.clock > float(q["end"]) or not p.is_finite() or ab.clock - float(q["began"]) > 60.0:
			_rush.erase(pid)
			if pid == ctx.my_id:
				ctx.player.rig.fov_add = 0.0
				ab.sound("lightning_sprint_end", Vector3.INF, 0.6)
			continue
		var own: bool = pid == ctx.my_id and not ctx.player.free_cam
		var last: Vector3 = q["last"]
		var way: Vector3 = p - last
		way.y = 0.0
		ab.vfx.whose(pid == ctx.my_id)
		if way.length() > 0.55:
			q["last"] = p
			if way.length() < 4.0:
				q["foot"] = -float(q["foot"])
				var d: Vector3 = way.normalized()
				var side := Vector3(-d.z, 0.0, d.x) * 0.16 * float(q["foot"])
				var foot: Vector3 = p + side + Vector3.UP * 0.05
				ab.looks.bolt(foot - d * 0.75, foot, YELLOW, 0.045, 0.34, 0.5)
				ab.vfx.mark(SpellVfx.Mark.FORK, SHOCK, foot, 0.42, 1.1)
				if not own:
					ab.vfx.sparks(foot, 0.25, SHOCK, 4.0, -d, 0.026)
				if randf() < 0.5:
					ab.vfx.bit(SpellVfx.SMOKE, 0, foot + Vector3.UP * 0.1, -d * 0.8 + Vector3.UP * 0.4, 0.12, 0.42, 0.7, 0.3, 1.6, 1.0, Color(0.55, 0.50, 0.42, 0.42), 1.0)
		q["t"] = float(q["t"]) - dt
		if float(q["t"]) <= 0.0:
			if own:
				q["t"] = 0.03
				var speed: float = ctx.player.mover.flat_speed()
				if speed > 2.5: # air that rushes past the edge of my view
					var cam: Transform3D = ctx.camera.global_transform
					var a: float = randf() * TAU
					var at: Vector3 = cam * Vector3(cos(a) * randf_range(2.6, 3.6), sin(a) * randf_range(1.5, 2.1), -7.0)
					ab.vfx.bit(SpellVfx.SPARK, SHOCK, at, cam.basis.z * (14.0 + speed), 0.030, 0.016, 0.36, 0.0, 0.1, 7.0, Color(1, 1, 1, 0.8), 0.2)
				if randf() < 0.22:
					var h: Vector3 = ctx.camera.global_transform * Vector3(randf_range(0.18, 0.42), randf_range(-0.36, -0.2), -0.95)
					ab.looks.bolt(h, h + SpellVfx._ball() * 0.22, YELLOW, 0.05, 0.14)
			else: # it runs up and down them
				q["t"] = 0.13
				var a: float = randf() * TAU
				var y: float = randf_range(0.1, 1.3)
				ab.looks.bolt(p + Vector3(cos(a) * 0.32, y, sin(a) * 0.32), p + Vector3(cos(a + 1.6) * 0.32, y + 0.45, sin(a + 1.6) * 0.32), YELLOW, 0.035, 0.18, 0.3)
		if own:
			ctx.player.rig.fov_add = move_toward(ctx.player.rig.fov_add, clampf(ctx.player.mover.flat_speed() * 0.8, 0.0, 8.0) * float(ctx.setting("shake")), dt * 40.0)

# ---- Thunderclap ----
func _slam_lands() -> void:
	if _slam:
		var s: SpellShow = _slam
		_slam = null
		_clap(ctx.player.pos, s.n("r"), s, true)

func _clap(at: Vector3, r: float, s: SpellShow, own: bool) -> void:
	if s:
		s.landed = true
		ab.done(s)
	var pid: int = s.pid if s else ctx.my_id
	var f: Vector3 = AbilityRules.look(ab.yaw_of(pid), 0.0)
	var first: bool = own and not ctx.player.free_cam
	var size: float = 0.95 if first else 1.5
	_claps.append([ab.props.take("palm"), ab.props.take("palm"), 0.0, size, pid, first])
	ab.vfx.whose(own)
	ab.vfx.mark(SpellVfx.Mark.FRONT, SHOCK, at, r, wave_secs(r) + 0.1)
	ab.vfx.dust(at, r * 0.6, Color("cfc3a8"), 12.0)
	crackle(at, r * 0.85)
	ab.words.say(at + f * (2.6 if first else 0.0) + Vector3.UP * (1.7 if first else 2.7), Data.text("spells.clap"), Color("fff1a8"), 1.25, 0.6, "", YELLOW)
	ab.sound("thunderclap_impact", at)
	ab.shake(at, 0.6, 20.0)

func _run_claps(dt: float) -> void:
	var i: int = _claps.size() - 1
	while i >= 0:
		var c: Array = _claps[i]
		c[2] += dt
		var t: float = c[2]
		var p: Vector3 = ab.feet(c[4])
		if t > 0.5 or not p.is_finite():
			ab.props.give(c[0])
			ab.props.give(c[1])
			_claps.remove_at(i)
		else:
			var yaw: float = ab.yaw_of(c[4])
			var b := Basis(Vector3.UP, yaw)
			var gap: float = 0.10 + 0.9 * (1.0 - smooth(t / 0.08)) if t < 0.08 else 0.10 + 0.55 * smooth((t - 0.16) / 0.3)
			var out: float = 2.5 if c[5] else 0.9
			var size: float = c[3] * (1.0 - smooth((t - 0.36) / 0.14))
			for side: int in 2:
				var k: float = -1.0 if side == 0 else 1.0
				var n: Node3D = c[side]
				n.position = p + b * Vector3((gap + (0.28 if c[5] else 0.0)) * k * c[3], (1.35 if c[5] else 2.5), -out)
				n.basis = (b * Basis(Vector3.UP, k * (0.85 if c[5] else PI * 0.5)) * Basis(Vector3.FORWARD, k * (0.3 if c[5] else 0.12))).scaled(Vector3.ONE * maxf(0.01, size))
		i -= 1

# ---- Lightning Sprint ----
func _stop_run(s: SpellShow) -> void:
	if not _runs.has(s):
		return
	_runs.erase(s)
	ab.loop_end(int(s.bag.get("loop", 0)))
	s.over = true
	if s.mine:
		ab.moves.fast = 1.0
		ab.moves.air_left = 0.0
		ctx.player.rig.fov_add = 0.0
		ab.sound("lightning_sprint_end")

func _run(s: SpellShow, dt: float) -> void:
	var p: Vector3 = ab.feet(s.pid)
	if not p.is_finite() or s.t > s.n("secs", 5.0) + 0.3:
		_stop_run(s)
		return
	ab.loop_at(int(s.bag.get("loop", 0)), p)
	s.bag["t"] = float(s.bag["t"]) - dt
	var last: Vector3 = s.bag["last"]
	var way: Vector3 = p - last
	if s.mine:
		ctx.player.rig.fov_add = move_toward(ctx.player.rig.fov_add, clampf(ctx.player.mover.flat_speed() * 0.9, 0.0, 13.0), dt * 60.0)
	if float(s.bag["t"]) > 0.0 or way.length() < 0.5:
		return
	s.bag["t"] = 0.07
	s.bag["last"] = p
	if way.length() > 4.0:
		return
	var side := Vector3(-way.z, 0.0, way.x).normalized()
	for k: float in [-0.28, 0.28]: # two tracks, like a cartoon runner
		ab.looks.bolt(last + side * k + Vector3.UP * 0.1, p + side * k + Vector3.UP * 0.1, YELLOW, 0.07, 0.45)
	if s.mine and not ctx.player.free_cam:
		var cam: Transform3D = ctx.camera.global_transform
		for k: float in [-1.0, 1.0]: # paper lines rushing past the edge of my view
			var at: Vector3 = cam * Vector3(k * randf_range(1.3, 2.0), randf_range(-0.7, 0.9), -4.5)
			ctx.fx.tracer(at, at + cam.basis.z * 2.2, Color("fff1a8"), 0.12)
	else:
		ab.looks.bolt(p + Vector3.UP * 1.2, last + Vector3.UP * randf_range(0.5, 1.5), YELLOW, 0.06, 0.3)

# ---- the storm ----
func _on_summon(e: Dictionary) -> void:
	var id: int = int(e.get("id", 0))
	if str(e.get("a", "")) == "end":
		if _clouds.has(id):
			ab.props.give(_clouds[id][0])
			ctx.fx.smoke(_clouds[id][0].position, Color("5a5f86"), 6, 0.8, 0.8)
			ab.loop_end(_clouds[id][2])
			_clouds.erase(id)
	elif str(e.get("what", "")) == "storm" and not _clouds.has(id):
		_clouds[id] = [ab.props.take("cloud"), int(e.get("pid", 0)), ab.loop("storm_loop", e["pos"], 0.7), 0.0]
		ab.sound("storm_cast", e["pos"])

func _run_cloud(c: Array, dt: float) -> void:
	c[3] += dt
	var p: Vector3 = ab.feet(c[1])
	if not p.is_finite():
		return
	var n: Node3D = c[0]
	var high: float = minf(float((Data.row("progress", "summons").get("storm", {}) as Dictionary).get("high", 5.0)), AbilityRules.headroom(ctx.grid, p, 9.0) - 0.6)
	var to: Vector3 = p + Vector3(sin(ab.clock * 0.7) * 0.5, maxf(2.7, high), cos(ab.clock * 0.6) * 0.5)
	n.position = to if c[3] < 0.05 else n.position.lerp(to, damp(5.0, dt))
	n.scale = Vector3(1.25, 1.1, 1.25) * pop(c[3] / 0.4) * (1.0 + 0.04 * sin(ab.clock * 5.0))
	n.rotation.y = lerp_angle(n.rotation.y, ab.yaw_of(c[1]) + PI, damp(3.0, dt))
	ab.loop_at(c[2], n.position)

# ---- who Chain Lightning would take ----
func _show_lock(dt: float) -> void:
	_lock_t -= dt
	var on: bool = ab.selected == "chain_lightning" and ab.aim == "" and ab.running == null and ab.ready_to_cast() and ab.refuses("chain_lightning") == ""
	if not on:
		_lock_z = null
	elif _lock_t <= 0.0:
		_lock_t = 0.08
		var row: Dictionary = Data.row("spells", "chain_lightning")
		_lock_z = ab.pick_zombie(float(row["cone"]), float(row["range"]))
	if _lock_z and ctx.zombies.has(_lock_z.id):
		if _lock == null:
			_lock = ab.marks.take()
		ab.marks.put(_lock, _lock_z.pos, 0.6 * maxf(1.0, _lock_z.scale), SpellMarks.LIGHT, YELLOW, 1.0, ab.clock * 1.5)
	elif _lock:
		ab.marks.give(_lock)
		_lock = null

func tick(dt: float) -> void:
	_draw_streams()
	for id: int in _balls.keys():
		_run_ball(id, _balls[id], dt)
	_run_rush(dt)
	var i: int = _runs.size() - 1
	while i >= 0:
		_run(_runs[i], dt)
		i -= 1
	_run_claps(dt)
	for id: int in _clouds:
		_run_cloud(_clouds[id], dt)
	_show_lock(dt)
	if _slam and _slam.t > 3.2:
		ab.done(_slam)
		_slam = null

func reset() -> void:
	for s: SpellShow in _streams:
		ab.loop_end(int(s.bag.get("loop", 0)))
	_streams.clear()
	_arcs.visible_instance_count = 0
	for b: Ball in _balls.values():
		ab.looks.orb_back(b.orb)
		ab.loop_end(b.loop)
	_balls.clear()
	_rush.clear()
	while not _runs.is_empty():
		_stop_run(_runs[0])
	for c: Array in _claps:
		ab.props.give(c[0])
		ab.props.give(c[1])
	_claps.clear()
	for id: int in _clouds:
		ab.props.give(_clouds[id][0])
		ab.loop_end(_clouds[id][2])
	_clouds.clear()
	ab.marks.give(_lock)
	_lock = null
	_slam = null
