class_name AiMoves
extends RefCounted
## Ways in and up that are not plain walking: tearing at a window and vaulting it, climbing ledges, map links.

var sim: Sim
var map: AiMap
var _z: ZombiesModule
var _c: Dictionary
var _tear: float
var _busy: float
var _hop: float
var _win_reach: float
var _win_rate: float
var _win_dmg: float
var _up: float
var _over: float
var _give_up: float

func setup(z: ZombiesModule, conf: Dictionary) -> void:
	_z = z
	sim = z.sim
	map = z.map
	_c = conf
	var w: Dictionary = conf["window"]
	_tear = float(w["tear"])
	_busy = float(w["busy"])
	_hop = float(w["hop"])
	_win_reach = float(w["reach"])
	_win_rate = float(w["rate"])
	_win_dmg = float(w["dmg"])
	var c: Dictionary = conf["climb"]
	_up = float(c["up"])
	_over = float(c["over"])
	_give_up = float(c["give_up"])

# ---- windows ----
func window(z: Zom, b: AiBrain, now: float) -> void:
	var w: AiMap.Win = b.win
	if w == null:
		w = map.window(str(z.win["id"]))
		b.win = w
	z.state = E.ZS.WINDOW
	z.yaw = w.yaw
	var boards: Dictionary = sim.G["boards"]
	var left: int = int(boards.get(w.id, 0))
	if left <= 0:
		if now >= w.busy_t:
			w.busy_t = now + _busy
			z.hop = {"t": 0.0, "id": w.id}
		return
	if now >= w.tear_t:
		if w.tear_t > 0.0:
			boards[w.id] = left - 1
			sim.ev("board", {"id": w.id, "n": left - 1, "by": 0})
			sim.touch_state()
		w.tear_t = now + _tear
	if z.tiny or now < z.atk_t:
		return
	for p: SimPlayer in sim.standing():
		if Vector2(p.pos.x - w.pos.x, p.pos.z - w.pos.z).length_squared() < _win_reach * _win_reach and absf(p.pos.y - w.pos.y) < 1.5 and sim.targetable(p, z):
			z.atk_t = now + _win_rate
			sim.damage_player(p, z.dmg * _win_dmg, z.pos, ZombiesModule.SWING)
			break

func vault(z: Zom, b: AiBrain, dt: float) -> void:
	var w: AiMap.Win = b.win
	var t: float = float(z.hop["t"]) + dt
	z.hop["t"] = t
	var u: float = minf(1.0, t / _hop)
	z.state = E.ZS.CLIMB
	z.pos = w.outside.lerp(w.inside, u)
	z.pos.y += sin(u * PI) * 1.1
	z.yaw = w.yaw
	if u >= 1.0:
		z.hop = {}
		z.win = {}
		b.win = null
		z.state = E.ZS.CHASE
		map.land(z, w.inside)
		z.stuck_t = sim.now # tearing took a while, that was not being stuck
		z.far_t = sim.now
		_z.notice(b, sim.now)

# ---- ledges and links ----
func start_climb(z: Zom, b: AiBrain, n: int) -> bool:
	if n < 0:
		return false
	var at: Vector3 = map.closest(n, z.pos)
	if Vector2(at.x - z.pos.x, at.z - z.pos.z).length() > b.rad + 0.25 or at.y <= z.pos.y + AiSteer.STEP:
		return false
	z.climb = {"h": at.y, "n": n, "t": 0.0}
	z.state = E.ZS.CLIMB
	return true

func climb(z: Zom, b: AiBrain, dt: float) -> void:
	var c: Dictionary = z.climb
	var h: float = c["h"]
	var n: int = c["n"]
	var t: float = float(c["t"]) + dt
	c["t"] = t
	z.state = E.ZS.CLIMB
	if z.pos.y < h:
		z.pos.y = minf(h, z.pos.y + _up * dt)
	var mid: Vector3 = map.center(n)
	var way := Vector2(mid.x - z.pos.x, mid.z - z.pos.z)
	ZombiesModule.turn(z, atan2(way.x, way.y), dt)
	if z.pos.y >= h - 0.01:
		var d: float = way.length()
		if d > 0.001:
			way *= minf(d, _over * dt) / d
			z.pos.x += way.x
			z.pos.z += way.y
		if map.inside(n, z.pos):
			z.pos.y = maxf(z.pos.y, map.height(n, z.pos.x, z.pos.z))
			if d < 0.75:
				map.land(z, z.pos, n)
				_end_climb(z, b)
				return
	if t > _give_up:
		_end_climb(z, b)

func _end_climb(z: Zom, b: AiBrain) -> void:
	z.climb = {}
	z.state = E.ZS.CHASE
	z.aim_t = 0.0
	b.has_spot = false

## Ladders, vaults, pipes and drops from the map file: a fixed path, one after the other.
func start_link(z: Zom, b: AiBrain, from: int, to: int, now: float) -> bool:
	var l: AiMap.Way = map.link(from, to)
	if l == null:
		return false
	if l.kind == "slide":
		return (sim.module("slides") as Slides).enter(z, b, l, from, now)
	if now < l.busy_t:
		z.state = E.ZS.CHASE
		z.stuck_t = now
		return true # wait in line
	var conf: Dictionary = _c["link"]
	l.busy_t = now + float(conf["busy"])
	var a: Vector3 = z.pos
	var e: Vector3 = l.to
	z.climb = {"link": l.kind, "a": a, "b": e, "n": to, "t": 0.0, "secs": maxf(0.35, l.secs)}
	z.state = E.ZS.CLIMB
	return true

func link(z: Zom, b: AiBrain, dt: float) -> void:
	var c: Dictionary = z.climb
	var t: float = float(c["t"]) + dt
	c["t"] = t
	var u: float = minf(1.0, t / float(c["secs"]))
	var a: Vector3 = c["a"]
	var e: Vector3 = c["b"]
	z.state = E.ZS.CLIMB
	match str(c["link"]):
		"ladder": # up first, then over the edge
			var up: float = clampf(u / 0.8, 0.0, 1.0) if e.y > a.y else clampf((u - 0.2) / 0.8, 0.0, 1.0)
			var over: float = clampf((u - 0.8) / 0.2, 0.0, 1.0) if e.y > a.y else clampf(u / 0.2, 0.0, 1.0)
			z.pos = Vector3(lerpf(a.x, e.x, over), lerpf(a.y, e.y, up), lerpf(a.z, e.z, over))
		"pipe":
			z.pos = a.lerp(e, u)
		_: # vault and drop: an arc
			z.pos = Vector3(lerpf(a.x, e.x, u), lerpf(a.y, e.y, u * u if e.y < a.y else u) + sin(u * PI) * float(c.get("up", 0.6)), lerpf(a.z, e.z, u))
	ZombiesModule.turn(z, atan2(e.x - a.x, e.z - a.z), dt)
	if u >= 1.0:
		map.land(z, e, int(c["n"]))
		_end_climb(z, b)
		if c.has("stun"): # in a heap at the end of a slide
			z.stun_t = maxf(z.stun_t, sim.now + float(c["stun"]))

## Tiny or blinded: about in circles, hurting nobody.
func wander(z: Zom, b: AiBrain, dt: float, now: float) -> void:
	z.state = E.ZS.CHASE
	z.atk = {}
	z.stuck_t = now
	z.far_t = now
	if now >= b.wander_t:
		b.wander_t = now + 0.67
		b.wander += 2.4 + sim.rng.randf()
	var k: float = float(_c["wander"]["tiny" if z.tiny else "blinded"]) * dt
	z.pos.x += sin(b.wander) * k
	z.pos.z += cos(b.wander) * k
	ZombiesModule.turn(z, b.wander, dt)
