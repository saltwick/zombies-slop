extends SpellSchool
## Holy: light that falls out of the ceiling in a pillar, a curtain of it round safe ground, feathers and plush angels. Round, warm and slow where
## lightning is all corners.

const CREAM := Color("fff0b8")
const GOLD := Color("ffce55")

class Angel:
	var node: Node3D
	var pid: int
	var t: float = 0.0
	var secs: float = 20.0
	var from: Vector3
	var state: int = 0            # 0 with somebody, 1 saving, 2 leaving
	var at: Vector3

var _angels: Array[Angel] = []
const HOLY := SpellVfx.Pal8.HOLY

## Holy ground, as long as its patch is there.
class Zone:
	var hoop: Node3D
	var veil: SpellLooks.Thing
	var pos: Vector3
	var r: float
	var t: float = 0.0
	var end: float = 0.0
	var save: bool = false
	var due: float = 0.0
	var mine: bool = false

var _zones: Dictionary[int, Zone] = {}
var _rings: Array = []            # thrown halos: [ring, from, to, seconds]

func ready_up() -> void:
	ctx.on("angel", _on_angel)
	ctx.on("roster", func(_e: Dictionary) -> void:
		for row: Dictionary in ctx.G["players"]:
			if row.has("angel"):
				_on_angel({"a": "on", "pid": row["id"], "secs": row["angel"], "resume": true}))
	ctx.on("surf", _on_surf)

func begin(s: SpellShow) -> void:
	match s.spell:
		"smite":
			if s.mine:
				ab.sound("smite_cast")
				if not s.free:
					s.bag["told"] = true
					_tell(s.at, s.n("r"), s.n("delay", 0.6) + 0.06, 12.0, true)
		"halo":
			if s.mine:
				ab.sound("halo_cast")
			if s.at.is_finite():
				_rings.append([ab.props.take("hoop"), ab.hand_at(s.pid), s.at, 0.0])
		"guardian_angel":
			if s.mine:
				ab.sound("guardian_angel_cast")

func heard(s: SpellShow, e: Dictionary) -> void:
	match [str(e.get("spell", "")), str(e.get("a", ""))]:
		["smite", "tell"]:
			if s and s.bag.get("told", false):
				s.bag["told"] = false
			else:
				_tell(e["pos"], float(e["r"]), float(e["secs"]), float(e.get("top", e["pos"].y + 12.0)) - e["pos"].y, ab.mine(e))
		["smite", "land"]: _pillar(e["pos"], float(e["r"]), float(e.get("top", e["pos"].y + 12.0)), int(e.get("step", 0)), ab.mine(e))
		["halo", "land"]: _zone_lands(e["pos"], float(e["r"]), ab.mine(e))

# ---- Holy Beam ----
var _crosses: Array = []          # [where, which way up, until]: the one that lands lies exactly on the one that warned

## A big crusader's cross on the floor, upright for whoever looks at it.
func _cross(at: Vector3, r: float, life: float, opens: bool) -> void:
	_crosses = _crosses.filter(func(c: Array) -> bool: return c[2] > ab.clock)
	var turn: float = INF
	for c: Array in _crosses:
		if (c[0] as Vector3).distance_squared_to(at) < 0.25:
			turn = c[1]
	if turn == INF:
		var d: Vector3 = at - ctx.camera.global_position
		turn = atan2(-d.x, -d.z) if Vector2(d.x, d.z).length() > 0.6 else ctx.camera.global_rotation.y
		_crosses.append([at, turn, ab.clock + life])
	ab.vfx.mark(SpellVfx.Mark.RUNE, HOLY, at, r, life, Vector3.UP, Color.WHITE if opens else Color.BLACK, 0.0, turn)

## A cross opens on the floor and thin rays gather in it: here it comes.
func _tell(at: Vector3, r: float, secs: float, high: float, mine: bool) -> void:
	var v: SpellVfx = ab.vfx
	v.whose(mine)
	_cross(at, r, secs + 0.5, true)
	ab.looks.column(at, clampf(high, 2.5, 14.0), r, 4, secs, HOLY, 0.9)
	for i: int in v.count(9.0):
		var a: float = randf() * TAU
		var out := Vector3(cos(a), 0.0, sin(a))
		v.bit(SpellVfx.WISP, HOLY, at + out * r * randf_range(0.8, 1.1) + Vector3.UP * 0.1, -out * r * 0.7 + Vector3.UP * 0.6, 0.10, 0.16, secs, 0.6, 0.6, 1.6, Color.WHITE, 0.3, randf() * secs * 0.4)

func _pillar(at: Vector3, r: float, top: float, step: int, mine: bool) -> void:
	var v: SpellVfx = ab.vfx
	v.whose(mine)
	var high: float = maxf(2.5, top - at.y)
	var big: float = 1.0 if step == 0 else 0.8
	ab.looks.column(at, high, r, 0, 0.95, HOLY, 1.25 * big)
	v.glow(at + Vector3.UP * 0.6, r * 1.5, HOLY, 0.24, 0.7)
	v.lamp(at + Vector3.UP * minf(2.2, high * 0.5), HOLY, 5.0 * big, r * 3.5 + 3.0, 0.7, 2.5)
	v.mark(SpellVfx.Mark.FRONT, HOLY, at, r * 1.35, 0.42)
	_cross(at, r, 2.4, false)
	v.mark(SpellVfx.Mark.SHINE, HOLY, at, r * 1.9, 0.9)
	v.dust(at + Vector3.UP * 0.05, r * 0.9, Color("e8d6ac"), 7.0 + 2.0 * r)
	v.sparks(at + Vector3.UP * 0.2, r * 0.7, HOLY, 12.0 + 4.0 * r, Vector3.UP, 0.04)
	for i: int in v.count(12.0): # what is left of it floats up again
		var a: float = randf() * TAU
		var far: float = sqrt(randf()) * r
		v.bit(SpellVfx.WISP, HOLY, at + Vector3(cos(a) * far, randf() * 1.2, sin(a) * far), Vector3(0, randf_range(0.7, 1.8), 0), 0.08, 0.18, randf_range(0.8, 1.6), 0.5, 0.5, 1.5, Color.WHITE, 0.25, 0.15 + randf() * 0.5)
	ab.sound("smite_impact", at, big, 1.0 + 0.06 * step)
	ab.shake(at, 0.42 * big, 14.0)

# ---- Healing Halo: a hoop comes down, a curtain of light stands round it ----
func _zone_lands(at: Vector3, r: float, mine: bool) -> void:
	var v: SpellVfx = ab.vfx
	v.whose(mine)
	v.mark(SpellVfx.Mark.FRONT, HOLY, at, r * 1.1, 0.5)
	v.glow(at + Vector3.UP * 0.5, r * 1.1, HOLY, 0.35, 0.55)
	v.lamp(at + Vector3.UP * 1.4, HOLY, 3.0, r * 2.4 + 2.0, 0.8, 1.6)
	v.stars(at + Vector3.UP * 0.4, r * 0.7, HOLY, 9.0, 0.10)
	ab.sound("halo_impact", at)

func _on_surf(e: Dictionary) -> void:
	match str(e.get("a", "")):
		"add":
			if str(e.get("kind", "")) == "holy":
				_stand(e)
		"morph":
			if _zones.has(int(e.get("id", 0))) and str(e.get("kind", "")) != "holy":
				_leave(int(e["id"]))
		"end":
			for id: Variant in e.get("ids", []):
				_leave(int(id))
		"list":
			for id: int in _zones.keys():
				_leave(id)
			for row: Dictionary in e.get("list", []):
				if str(row.get("kind", "")) == "holy":
					_stand(row)

func _stand(e: Dictionary) -> void:
	var id: int = int(e.get("id", 0))
	if _zones.has(id):
		return
	var z := Zone.new()
	z.pos = e["pos"]
	z.r = float(e.get("r", 3.0))
	z.save = e.get("save", false)
	z.mine = int(e.get("by", 0)) == ctx.my_id
	var ttl: float = float(e.get("ttl", 8.0))
	z.end = ab.clock + (ttl if ttl >= 0.0 else 9999.0)
	z.hoop = ab.props.take("hoop")
	z.veil = ab.looks.column(z.pos, 2.0 if z.save else 1.35, z.r, 2, minf(ttl if ttl >= 0.0 else 9999.0, 9999.0), HOLY, (1.25 if z.save else 0.9) * (1.0 if z.mine else 0.8))
	_zones[id] = z

func _leave(id: int) -> void:
	var z: Zone = _zones.get(id)
	if z == null:
		return
	_zones.erase(id)
	ab.props.give(z.hoop)
	if z.veil and z.veil.life - z.veil.t > 0.4: # taken away early: it still fades
		z.veil.life = z.veil.t + 0.4
		(z.veil.node as GeometryInstance3D).set_instance_shader_parameter("life", z.veil.life)

func _run_zones(dt: float) -> void:
	for id: int in _zones.keys():
		var z: Zone = _zones[id]
		z.t += dt
		var left: float = z.end - ab.clock
		if left <= 0.0:
			_leave(id)
			continue
		var high: float = minf(2.75, AbilityRules.headroom(ctx.grid, z.pos, 4.0) - 0.3)
		z.hoop.position = z.pos + Vector3.UP * (high * smooth(z.t / 0.5) + 0.07 * sin(ab.clock * 1.7))
		z.hoop.scale = Vector3(1.0, 0.8, 1.0) * maxf(0.01, z.r * 0.42 * pop(z.t / 0.5) * smooth(left / 0.35))
		z.hoop.rotation = Vector3(0.09 * sin(ab.clock * 1.1), ab.clock * 0.5, 0.09 * cos(ab.clock * 0.9))
		z.due -= dt
		if z.due > 0.0 or not ab.vfx.near(z.pos, 35.0):
			continue
		ab.vfx.whose(z.mine)
		z.due = (0.055 if z.save else 0.09) / maxf(0.4, ab.vfx.many)
		var a: float = randf() * TAU
		var far: float = sqrt(randf()) * z.r * 0.96
		var at: Vector3 = z.pos + Vector3(cos(a) * far, 0.05, sin(a) * far)
		if randf() < 0.55:
			ab.vfx.bit(SpellVfx.WISP, HOLY, at, Vector3(0, randf_range(0.5, 1.0), 0), 0.05, 0.13, randf_range(1.0, 1.8), 0.2, 0.3, 1.5, Color.WHITE, 0.25)
		else:
			ab.vfx.bit(SpellVfx.STAR, HOLY, at, Vector3(0, randf_range(0.6, 1.3), 0), 0.025, 0.06, randf_range(0.9, 1.5), 0.0, 0.4, 1.0, Color(1, 1, 1, 0.9), 0.6)
		if z.save and randf() < 0.22: # feathers: somebody up there means it
			feather(z.pos + Vector3(cos(a) * far, high, sin(a) * far), Vector3(0, -0.5, 0))
	var i: int = _rings.size() - 1
	while i >= 0:
		var g: Array = _rings[i]
		g[3] += dt
		var k: float = g[3] / 0.28
		if k >= 1.0 or not (g[1] as Vector3).is_finite():
			ab.props.give(g[0])
			_rings.remove_at(i)
		else:
			(g[0] as Node3D).position = (g[1] as Vector3).lerp(g[2], k) + Vector3.UP * sin(k * PI) * 1.4
			(g[0] as Node3D).scale = Vector3.ONE * lerpf(0.1, 0.9, k)
			(g[0] as Node3D).rotation = Vector3(0.5, g[3] * 14.0, 0.0)
		i -= 1

func feather(at: Vector3, speed: Vector3) -> void:
	ab.vfx.bit(SpellVfx.FEATHER, HOLY, at, speed, 0.10, 0.12, randf_range(1.6, 2.6), -0.25, 0.8, 1.0, Color(1.0, 0.97, 0.90), 1.0)

## Up again, or never down: a pillar over one person, wings of light and a lot of feathers.
func _blessing(p: Vector3, mine: bool, wings: bool) -> void:
	var v: SpellVfx = ab.vfx
	v.whose(mine)
	ab.looks.column(p, minf(8.0, AbilityRules.headroom(ctx.grid, p, 8.0)), 1.15, 0, 1.3, HOLY, 1.0)
	_cross(p, 1.7, 2.4, true)
	v.mark(SpellVfx.Mark.FRONT, HOLY, p, 2.8, 0.5)
	v.lamp(p + Vector3.UP * 1.6, HOLY, 4.0, 8.0, 1.0, 2.5)
	v.stars(p + Vector3.UP * 0.9, 1.3, HOLY, 14.0, 0.11)
	for i: int in v.count(16.0 if wings else 9.0):
		var d: Vector3 = SpellVfx._ball()
		feather(p + Vector3.UP * 1.2 + d * 0.3, Vector3(d.x * 2.4, absf(d.y) * 2.2 + 0.6, d.z * 2.4))

# ---- Emotional Support Angel ----
func _of(pid: int) -> Angel:
	for a: Angel in _angels:
		if a.pid == pid and a.state == 0:
			return a
	return null

func _on_angel(e: Dictionary) -> void:
	var pid: int = int(e.get("pid", 0))
	var a: Angel = _of(pid)
	match str(e.get("a", "")):
		"on":
			if a == null:
				a = Angel.new()
				a.node = ab.props.take("angel")
				_angels.append(a)
			a.pid = pid
			a.t = 0.0
			a.secs = float(e.get("secs", 20.0))
			a.from = ab.hand_at(int(e.get("by", pid)))
			a.at = a.from if a.from.is_finite() else e.get("pos", ctx.player.pos)
			if e.get("resume", false):
				return
			ab.sound("guardian_angel_impact", ab.feet(pid) if pid != ctx.my_id else Vector3.INF, 0.8)
		"off":
			if a:
				a.state = 2
				a.t = 0.0
		"save":
			var p: Vector3 = e.get("pos", ab.feet(pid))
			if a == null: # it comes from the holy ground, just for this
				a = Angel.new()
				a.node = ab.props.take("angel")
				a.pid = pid
				a.at = p + Vector3.UP * 3.4
				_angels.append(a)
			a.state = 1
			a.t = 0.0
			_blessing(p, pid == ctx.my_id, true)
			var ahead: Vector3 = AbilityRules.look(ctx.player.yaw, 0.0) * 2.2 if pid == ctx.my_id else Vector3.ZERO
			ab.words.say(p + ahead + Vector3.UP * 1.9, Data.text("spells.saved"), CREAM, 1.2, 1.3, "", GOLD)
			ab.sound("guardian_angel_end", p)
		"up":
			var p: Vector3 = e.get("pos", ab.feet(pid))
			_blessing(p, pid == ctx.my_id, false)
			ab.words.say(p + Vector3.UP * 2.0, Data.text("spells.up_you_get"), CREAM, 1.1, 1.3, "", GOLD)
			ab.sound("guardian_angel_impact", p)

func _run_angels(dt: float) -> void:
	var i: int = _angels.size() - 1
	while i >= 0:
		var a: Angel = _angels[i]
		a.t += dt
		var p: Vector3 = ab.feet(a.pid)
		var over: bool = not p.is_finite()
		if not over:
			var yaw: float = ab.yaw_of(a.pid)
			var own: bool = a.pid == ctx.my_id and not ctx.player.free_cam
			var size: float = 2.1
			var to: Vector3
			if own:
				to = ctx.camera.global_transform * Vector3(-1.05, 0.42 + 0.04 * sin(ab.clock * 2.4), -1.9)
				size = 1.15
			else:
				to = p + Basis(Vector3.UP, yaw) * Vector3(-0.55, 1.72 + 0.06 * sin(ab.clock * 2.4), 0.15)
			match a.state:
				0:
					var k: float = smooth(a.t / 0.5)
					a.at = a.from.lerp(to, k) + Vector3.UP * sin(k * PI) * 0.8 if k < 1.0 and a.from.is_finite() else a.at.lerp(to, damp(14.0, dt))
					if a.t > a.secs - 3.0: # it is getting tired
						size *= 0.9 + 0.1 * sin(ab.clock * 9.0)
				1:
					a.at = a.at.lerp(p + Vector3.UP * 2.3, damp(9.0, dt))
					size *= 1.0 + 1.6 * sin(clampf(a.t / 0.9, 0.0, 1.0) * PI)
					over = a.t > 0.9
				2:
					a.at += Vector3.UP * dt * (1.0 + 5.0 * a.t)
					size *= 1.0 - smooth(a.t / 0.7)
					over = a.t > 0.7
			a.node.position = a.at - Vector3.UP * 0.08 * size
			a.node.scale = Vector3.ONE * maxf(0.01, size)
			a.node.rotation = Vector3(0.0, (ctx.camera.global_rotation.y if own else yaw + PI) + 0.25 * sin(ab.clock * 1.3), 0.12 * sin(ab.clock * 8.0))
		if over:
			ab.props.give(a.node)
			_angels.remove_at(i)
		i -= 1

func tick(dt: float) -> void:
	_run_zones(dt)
	_run_angels(dt)

func reset() -> void:
	for a: Angel in _angels:
		ab.props.give(a.node)
	_angels.clear()
	for id: int in _zones.keys():
		_leave(id)
	for z: Array in _rings:
		ab.props.give(z[0])
	_rings.clear()
