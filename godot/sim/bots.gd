extends SimModule
## Fake players for load and balance tests. They live on the server, walk the nav fields and use the same messages as a client,
## so everything a bot does goes through the normal checks. Not clever: roam, keep away, shoot the nearest, pick up friends.

const NAMES: Array[String] = ["Bot Barry", "Bot Brenda", "Bot Colin", "Bot Doris", "Bot Eddie", "Bot Flo", "Bot Gus", "Bot Hilda"]
const WALK := 5.2
const RUN := 7.6

class Brain extends RefCounted:
	var goal: int = -1
	var goal_t: float = 0.0
	var shot_t: float = 0.0
	var mag: int = 0
	var gun: String = ""
	var use_t: float = 0.0
	var stab_t: float = 0.0
	var stuck: float = 0.0
	var magic: BotMagic

var brains: Dictionary[int, Brain] = {}
var aim: float = 0.7            # share of shots that hit
var heads: float = 0.25         # share of hits on the head
var buys: bool = true
var alone: bool = false         # keep the game running when only bots are left

func reset(_phase: String) -> void:
	brains.clear()

func add_bot() -> SimPlayer:
	if sim.active().size() >= Sim.MAX_PLAYERS:
		return null
	var ps: SimModule = sim.module("players")
	var p: SimPlayer = ps.call("_new_player", true)
	p.online = true
	p.name = ps.call("unique_name", NAMES[p.id % NAMES.size()], p)
	p.color = ps.call("free_color", p.id, p)
	sim.touch_standing()
	sim.ev("join", {"pid": p.id, "name": p.name})
	if sim.G["phase"] == "play":
		ps.call("_join_running", p, false)
	return p

func tick(dt: float) -> void:
	for p: SimPlayer in sim.active():
		if p.bot and not p.dead:
			var b: Brain = brains.get(p.id)
			if b == null:
				b = Brain.new()
				b.magic = BotMagic.new(sim, p)
				brains[p.id] = b
			_live(p, b, dt)

func _live(p: SimPlayer, b: Brain, dt: float) -> void:
	var foe: Zom = null
	var fd: float = 24.0
	# Feet inside range imply the body is too. Avoid materialising all nearby bodies.
	var eye: Vector3 = p.pos + Vector3.UP * 1.6
	var blocked: Dictionary[String, AABB] = {}
	for list: Array in sim.near_lists(p.pos, fd):
		for z: Zom in list:
			var d: float = z.pos.distance_to(p.pos)
			if d >= fd or z.state == E.ZS.SPAWN or z.gone:
				continue
			# A whole queue can stand behind the same wall. Only reuse a definite miss.
			var win: String = z.win.get("id", "")
			if blocked.has(win):
				var chest: Vector3 = z.chest()
				if eye.distance_to(chest) >= 0.1 and blocked[win].intersects_segment(eye, chest) != null:
					continue
			if sim.sees(eye, z):
				fd = d
				foe = z
			elif win != "":
				var box: AABB = sim.grid.last_occluder()
				if box.has_volume():
					blocked[win] = box
	if foe != null:
		var to: Vector3 = foe.chest() - (p.pos + Vector3.UP * 1.6)
		p.yaw = atan2(-to.x, -to.z)
		p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	if not b.magic.tick(foe) and foe != null:
		_attack(p, b, foe, fd)
	if p.down:
		return
	_walk(p, b, foe, fd, dt)
	if buys and foe == null and sim.now > b.use_t:
		b.use_t = sim.now + 1.0 + sim.rng.randf()
		_shop(p)

func _attack(p: SimPlayer, b: Brain, foe: Zom, d: float) -> void:
	var w: Dictionary = p.weapon()
	var g: Dictionary = Guns.def(w["id"])
	if g.get("kind") == "cards":
		if int(w.get("n", 0)) == 0:
			_switch(p)
		elif sim.now >= b.shot_t and not p.down:
			b.shot_t = sim.now + 60.0 / float(g.rpm)
			sim.module("cards").call("bot_play", p)
		return
	if g.get("kind") != "hitscan" and g.get("kind") != "projectile":
		_switch(p)
		return
	if b.gun != w["id"]:
		b.gun = w["id"]
		b.mag = Guns.mag(w)
	if d > 6.0 and d < 18.0 and sim.now >= b.shot_t and int(p.mem.get("grenades", 0)) > 0 and sim.near(foe.pos, 4.0).size() >= 4:
		var target: Vector3 = foe.pos
		sim.message(p, {"t": "nade", "o": p.pos, "d": p.pos.direction_to(target)})
		sim.later(float(Data.row("combat", "grenade").fuse), func() -> void: sim.message(p, {"t": "boom", "w": "grenade", "pos": target}))
		b.shot_t = sim.now + 0.6
		return
	if d < 2.6 and sim.now > b.stab_t:
		b.stab_t = sim.now + 0.7
		sim.message(p, {"t": "melee", "ids": [foe.id]})
	if sim.now < b.shot_t or d > float(g["range"]):
		return
	b.shot_t = sim.now + maxf(60.0 / float(g["rpm"]), 0.05) * (1.0 if g.get("auto", false) else 1.6)
	b.mag -= 1
	if b.mag <= 0:
		b.mag = Guns.mag(w)
		b.shot_t = sim.now + p.stats.value("reload_time", float(g["reload"]))
	var from: Vector3 = p.pos + Vector3.UP * 1.5
	var dir: Vector3 = (foe.chest() - from).normalized()
	sim.message(p, {"t": "fire", "w": w["id"], "o": from, "d": [dir]})
	if sim.rng.randf() > aim:
		return
	if g["kind"] == "projectile":
		sim.message(p, {"t": "boom", "w": w["id"], "pos": foe.chest()})
		return
	var list: Array = []
	for i: int in maxi(1, int(int(g["pellets"]) * 0.7)):
		list.append([foe.id, sim.rng.randf() < heads])
	sim.message(p, {"t": "hit", "w": w["id"], "h": list})

func _switch(p: SimPlayer) -> void:
	for i: int in p.weapons.size():
		if Guns.def(p.weapons[i]["id"]).get("kind") in ["hitscan", "projectile"]:
			sim.message(p, {"t": "cur", "i": i})

func _walk(p: SimPlayer, b: Brain, foe: Zom, d: float, dt: float) -> void:
	var slides := sim.module("slides") as Slides
	if slides.in_tube(p):
		_input(p, slides.carry(p, -1, dt))
		return
	var friend: SimPlayer = _friend(p)
	var step: Vector3 = Vector3.ZERO
	var speed: float = p.stats.value("move_speed", WALK)
	if friend != null and (foe == null or d > 5.0 or friend.rev > 0.5):
		if _flat(friend.pos, p.pos) < 1.8:
			if p.reviving != friend.id:
				sim.message(p, {"t": "revive", "id": friend.id, "on": true})
			_input(p, p.pos)
			return
		b.goal = friend.node
	elif foe != null and d < 6.0:
		step = _away(p) * RUN * dt
		speed = RUN
	if step == Vector3.ZERO:
		if b.goal < 0 or b.goal == p.node or sim.now > b.goal_t:
			b.goal = _random_node(p)
			b.goal_t = sim.now + 12.0
		var n: int = sim.nav.next(b.goal, p.node) if b.goal >= 0 and p.node >= 0 else -1
		if n < 0:
			b.goal = -1
			_input(p, p.pos)
			return
		var ride: Vector3 = (sim.module("slides") as Slides).carry(p, n, dt)
		if ride.is_finite():
			_input(p, ride)
			return
		var to: Vector3 = sim.grid.node_center(n) - p.pos
		to.y = 0.0
		step = to.normalized() * minf(speed * dt, to.length()) if to.length() > 0.01 else Vector3.ZERO
	var at: Vector3 = p.pos
	for try: Vector3 in [step, Vector3(step.x, 0.0, 0.0), Vector3(0.0, 0.0, step.z)]:
		var next: Vector3 = p.pos + try
		if not sim.grid.blocked(next, 0.3, 1.8, 1.2):
			at = next
			break
	b.stuck = b.stuck + dt if at.distance_to(p.pos) < 0.5 * step.length() else 0.0
	if b.stuck > 1.0 and p.node >= 0:
		at = sim.grid.node_center(sim.nav.standing(p.node)) # not inside the machine you got stuck at
		b.goal = -1
		b.stuck = 0.0
	at.y = sim.grid.floor_at(at, 1.2)
	_input(p, at)

func _input(p: SimPlayer, at: Vector3) -> void:
	sim.message(p, {"t": "i", "pos": at, "yaw": p.yaw, "pitch": p.pitch, "f": 0})

## Away from everybody close, weighted by how close.
func _away(p: SimPlayer) -> Vector3:
	var sum := Vector3.ZERO
	for z: Zom in sim.near(p.pos, 7.0):
		var d: Vector3 = p.pos - z.pos
		d.y = 0.0
		sum += d / maxf(0.2, d.length_squared())
	return sum.normalized()

func _friend(p: SimPlayer) -> SimPlayer:
	for q: SimPlayer in sim.active():
		if q != p and q.down and q.pos.distance_to(p.pos) < 40.0:
			return q
	return null

func _random_node(p: SimPlayer) -> int:
	for i: int in 24:
		var n: int = sim.rng.randi() % maxi(1, sim.grid.node_count())
		if sim.nav.reachable(n) and not sim.grid.in_arena(sim.grid.node_center(n)) and sim.nav.dist(n, p.node) < 40.0:
			return n
	return -1

## Presses F on whatever is close and affordable: doors, guns on the wall, machines.
func _shop(p: SimPlayer) -> void:
	for table: Dictionary in [sim.grid.items, sim.grid.doors]:
		for id: String in table:
			var it: Dictionary = table[id]
			var at: Vector3 = WorldState.vec(it.get("pos", it))
			if _flat(at, p.pos) < 4.0 and absf(at.y - p.pos.y) < 3.0 and str(it.get("kind", "door")) in ["door", "wallbuy", "grenades", "perk", "box", "power", "machine", "pap"]:
				sim.message(p, {"t": "use", "id": id})
				return
			if Spots.sells(it) and it["kind"] in ["bench", "altar"] and _spot(p, it):
				return

## A better gun first, then a mod: one press like everybody else. At an altar whatever fits into an empty hand.
func _spot(p: SimPlayer, it: Dictionary) -> bool:
	var st: Stations = sim.module("stations") as Stations
	if st == null or not st.near(p, it):
		return false
	var list: Array[Dictionary] = Spots.of(it, sim.G, st.me_of(p), p.stats)
	if it["kind"] == "altar" and not p.spells.has(""):
		return false
	var order: Array = [1, 2] if it["kind"] == "bench" else [0, 1] if sim.chance(0.5) else [1, 0]
	for i: int in order:
		if i < list.size() and list[i]["ok"] and not list[i].has("swap"):
			return st.buy(p, it, i, str(list[i]["id"]))
	return false

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func dev(_p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "bot":
		return false
	for i: int in clampi(int(m.get("n", 1)), 1, 7):
		add_bot()
	return true
