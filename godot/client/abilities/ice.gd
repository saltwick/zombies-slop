extends SpellSchool
## Ice. A breath of frost that lies down as a long strip of ice, the ribbon it flows into, a wall of blocks. Everything has facets and stands up from the floor.
## The snowball and the icicle further down belong to spells nobody can buy any more.

const PALE := Color("bff1ff")

var breath: FrostBreath
var wall := IceWallView.new()
var ride := SpellRide.new()
var _rolls: Array[SpellShow] = []
var _lances: Array = []           # [prop, from, to, seconds]

func ready_up() -> void:
	breath = FrostBreath.new(ab)
	add_child(wall)
	wall.setup(ab)
	add_child(ride)
	ride.setup(ab)

func begin(s: SpellShow) -> void:
	match s.spell:
		"frost_shot":
			if s.mine:
				breath.start(s, breath.way(ab.feet(s.pid), s.flat(), s.n("len", 11.0)), s.n("width", s.n("wide", 3.5)), s.n("sweep", 0.45), false)
				ab.sound("frost_shot_cast")
				ab.sound("freeze_cast", Vector3.INF, 0.8)
				ctx.player.kick(0.35)
		"snowball": _start_roll(s)
		"ice_lance":
			if s.mine and not s.free:
				ab.sound("ice_lance_cast")
				_lance(s, s.o + s.d * ctx.grid.ray(s.o, s.d, s.n("range")))
		"slip_n_slay":
			if s.mine:
				ab.sound("thin_ice_cast")
				ride.start(ctx.my_id, s.n("secs", 7.0))
			s.over = true

func heard(s: SpellShow, e: Dictionary) -> void:
	match [str(e.get("spell", s.spell if s else "")), str(e.get("a", ""))]:
		["frost_shot", "land"]:
			if s == null:
				return
			var pts: Array = e.get("pts", [])
			if pts.size() > 1:
				breath.start(s, pts, float(e.get("width", 3.5)), float(e.get("secs", 0.45)), e.get("solid", false))
			elif e.get("pos") is Vector3: # a burst of cold, from an effect that has no hand
				cold_burst(e["pos"], float(e.get("r", s.n("r", 2.0))))
			if not s.mine:
				ab.sound("frost_shot_cast", e["pos"])
			ab.sound("frost_shot_impact", pts[-1] if pts.size() > 1 else e["pos"], 0.8)
		["frost_shot", "shards"], ["ice_wall", "shards"]: shatter(e["pos"], float(e["r"]))
		["snowball", "at"]:
			if s:
				s.bag["to"] = e["pos"]
				s.bag["half"] = float(e["r"])
				s.bag["heard"] = 0.0
		["snowball", "land"]:
			_burst(e["pos"], float(e["r"]))
			_stop_roll(s)
		["ice_lance", "land"]:
			if not (s and s.landed) and s:
				_lance(s, e["pos"])
		["ice_lance", "shards"]:
			shatter(e["pos"], float(e["r"]))

func refused(s: SpellShow, why: String) -> void:
	super(s, why)
	_stop_roll(s)
	breath.stop(s)
	if s.spell == "slip_n_slay":
		ride._get_off(0.0, false)
		ride.stop(ctx.my_id)

## Called by reactions.gd too.
func spikes(at: Vector3, r: float, stay: float = 0.8) -> void:
	ab.looks.spikes(at, r, stay)

## Cold that bursts on the spot, r metres wide.
func cold_burst(at: Vector3, r: float) -> void:
	var v: SpellVfx = ab.vfx
	v.whose(true)
	var y: float = ctx.grid.floor_at(at + Vector3.UP * 0.2)
	v.glow(at, r * 1.4, SpellVfx.Pal8.FROST, 0.2, 0.6)
	v.lamp(at + Vector3.UP * 0.5, SpellVfx.Pal8.FROST, 2.2, r * 3.0, 0.4, 1.5)
	v.blaze(at, r * 0.8, SpellVfx.Pal8.FROST, 6.0 + r * 3.0, 0.4, 0.1)
	v.smoke(at + Vector3.UP * 0.2, r * 0.8, Color("b9dcee"), 5.0 + r * 2.0, 1.4, 0.05)
	v.chips(at, r, Color("bfeaff"), 8.0 + r * 4.0, 0.09, 0.35, 1.8)
	if at.y - y < 1.6:
		ab.looks.spikes(Vector3(at.x, y, at.z), r * 0.75, 0.5)
		v.mark(SpellVfx.Mark.FROST, SpellVfx.Pal8.FROST, Vector3(at.x, y, at.z), r * 1.1, 6.0)
	for i: int in v.count(10.0 + r * 4.0):
		v.bit(SpellVfx.FLAKE, 1, at + SpellVfx._ball() * r * 0.3, SpellVfx._ball() * r * 1.8 + Vector3.UP, 0.04, 0.07, randf_range(0.8, 1.6), -1.4, 1.8, 1.0, Color(0.85, 0.97, 1.1), 1.0)

## Somebody made of ice flies to bits and takes the neighbours along.
func shatter(at: Vector3, r: float) -> void:
	cold_burst(at + Vector3.UP * 0.9, r * 0.8)
	var v: SpellVfx = ab.vfx
	for i: int in v.count(20.0):
		var d: Vector3 = SpellVfx._ball()
		d.y = absf(d.y) * 0.45
		v.chip(at + Vector3.UP * randf_range(0.4, 1.5), d * randf_range(5.0, 9.0) + Vector3.UP * 2.0, randf_range(0.08, 0.2), Color("bfeaff"), randf_range(0.7, 1.3), at.y, 2.2, 0.4)
	ab.sound("react_shatter", at)
	ab.shake(at, 0.2, 9.0)

# ---- the snowball ----
func _start_roll(s: SpellShow) -> void:
	var p: Vector3 = ab.feet(s.pid)
	if not p.is_finite():
		p = s.o - Vector3.UP * 1.6
	var d: Vector3 = s.flat()
	s.bag["pos"] = p + d * clampf(ctx.grid.ray(p + Vector3.UP * 0.6, d, 0.8) - 0.05, 0.0, 0.8)
	if s.row.has("rolling"):
		s.bag["pos"] = s.row["rolling"]
	s.bag["prop"] = ab.props.take("snow")
	s.bag["half"] = s.n("size", 0.5) * 0.5
	s.bag["show"] = 0.05
	s.bag["heard"] = 0.0
	s.bag["puff"] = 0.0
	s.bag["loop"] = ab.loop("snowball_loop", s.bag["pos"], 0.8)
	_rolls.append(s)
	if s.mine:
		ab.sound("snowball_cast")

func _stop_roll(s: SpellShow) -> void:
	if s and _rolls.has(s):
		_rolls.erase(s)
		ab.props.give(s.bag["prop"])
		ab.loop_end(int(s.bag["loop"]))
		s.over = true

func _roll(s: SpellShow, dt: float) -> void:
	var d: Vector3 = s.flat()
	var pos: Vector3 = s.bag["pos"]
	var v: float = s.n("speed", 9.0)
	s.bag["heard"] = float(s.bag["heard"]) + dt
	if s.bag.has("to"): # the sim's place, moved on by what has passed since
		var to: Vector3 = (s.bag["to"] as Vector3) + d * v * minf(float(s.bag["heard"]), 0.15)
		pos = pos.lerp(to, damp(12.0, dt))
	else:
		var free: float = ctx.grid.ray(pos + Vector3.UP * 0.65, d, 1.0)
		if free > 0.5:
			pos += d * v * dt
			var y: float = ctx.grid.floor_at(pos + Vector3.UP * 0.6, 0.0)
			pos.y = maxf(y, pos.y - 9.0 * dt)
	var half: float = lerpf(float(s.bag["show"]), float(s.bag["half"]), damp(8.0, dt))
	s.bag["show"] = half
	var step: float = pos.distance_to(s.bag["pos"])
	s.bag["pos"] = pos
	var n: Node3D = s.bag["prop"]
	s.bag["turn"] = float(s.bag.get("turn", 0.0)) + step / maxf(half, 0.2)
	n.transform = Transform3D((Basis(Vector3.UP, atan2(-d.x, -d.z)) * Basis(Vector3.RIGHT, -float(s.bag["turn"]))).scaled(Vector3.ONE * half), pos + Vector3.UP * half)
	ab.loop_at(int(s.bag["loop"]), pos)
	s.bag["puff"] = float(s.bag["puff"]) - dt
	if float(s.bag["puff"]) <= 0.0:
		s.bag["puff"] = 0.06
		ctx.fx.burst(pos - d * half * 0.6 + Vector3.UP * 0.1, Color("eef9ff"), 2, 2.0, 0.08)
	if s.t > 6.0 or float(s.bag["heard"]) > 1.5:
		_stop_roll(s)

func _burst(at: Vector3, r: float) -> void:
	ab.looks.burst(at + Vector3.UP * 0.6, r * 0.8, 1, 0.45)
	ab.looks.spikes(at, r * 0.7, 0.5)
	ctx.fx.ring(at, r, PALE, 0.4)
	ctx.fx.burst(at + Vector3.UP * 0.6, Color("ffffff"), 24, r * 2.6, 0.13)
	ctx.fx.burst(at + Vector3.UP * 0.7, Color("ff8a2e"), 1, 5.0, 0.16) # the carrot
	ab.sound("snowball_impact", at)
	ab.shake(at, 0.35, 13.0)

# ---- the icicle ----
func _lance(s: SpellShow, to: Vector3) -> void:
	s.landed = true
	s.over = true
	var from: Vector3 = ab.hand_at(s.pid)
	if not from.is_finite():
		from = s.o
	_lances.append([ab.props.take("spear"), from, to, 0.0])
	ctx.fx.beam(from, to, PALE, 0.05)
	ctx.fx.burst(to, Color("dff8ff"), 14, 5.0, 0.08)
	ab.sound("ice_lance_impact", to, 0.7)

func _run_lances(dt: float) -> void:
	var i: int = _lances.size() - 1
	while i >= 0:
		var l: Array = _lances[i]
		l[3] += dt
		var a: Vector3 = l[1]
		var b: Vector3 = l[2]
		var fly: float = clampf(a.distance_to(b) / 130.0, 0.03, 0.25)
		var n: Node3D = l[0]
		var k: float = minf(1.0, l[3] / fly)
		var d: Vector3 = (b - a).normalized() if a.distance_to(b) > 0.1 else Vector3.FORWARD
		n.position = a.lerp(b - d * 0.5, k)
		n.basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT).scaled(Vector3.ONE * (1.0 - smooth((l[3] - fly - 0.7) / 0.3)) + Vector3.ONE * 0.001)
		if k >= 1.0 and l[3] < fly + 0.25: # it sticks and trembles
			n.rotation.x += sin(l[3] * 90.0) * 0.05 * (fly + 0.25 - l[3]) * 4.0
		if l[3] > fly + 1.0:
			ab.props.give(n)
			_lances.remove_at(i)
		i -= 1

func tick(dt: float) -> void:
	breath.tick(dt)
	wall.tick(dt)
	var i: int = _rolls.size() - 1
	while i >= 0:
		_roll(_rolls[i], dt)
		i -= 1
	_run_lances(dt)
	ride.tick(dt)

func reset() -> void:
	breath.reset()
	wall.reset()
	while not _rolls.is_empty():
		_stop_roll(_rolls[0])
	for l: Array in _lances:
		ab.props.give(l[0])
	_lances.clear()
	ride.reset()
