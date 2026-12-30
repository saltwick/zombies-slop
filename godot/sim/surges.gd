extends SimModule
## Buttons that clear a whole room: the giant wave of the wave pool, the steam room. Items of kind `surge`, numbers in data/surges.json, the room and the
## shape of the water in core/surge_zone.gd. The lesser zombies die, heavy ones are pushed, players are never killed by the wave and only the steam hurts.
## G.surges[item id] = {s: ready|warn|run|rest, left: rounds}. Event surge{id, a: warn|go|end, t: seconds since then, pid, n: killed}.

class Live:
	extends RefCounted
	var z: SurgeZone
	var s: String = "ready"
	var at: float = 0.0                # when this state began
	var round: int = 0                 # ready again from this round on
	var by: SimPlayer
	var got: Dictionary[int, float] = {}    # zombie id -> when it was caught, or how long it has been in the steam
	var doomed: Array[Zom] = []
	var die: PackedFloat32Array = []
	var killed: int = 0
	var paid: int = 0
	var next: float = 0.0
	var ice: Array[Dictionary] = []    # the map's own patches, they freeze over again

var lives: Dictionary[String, Live] = {}
var last_usec: int = 0

func reset(_phase: String) -> void:
	lives.clear()
	var rows: Dictionary = {}
	for z: SurgeZone in SurgeZone.all(sim.grid):
		var l := Live.new()
		l.z = z
		lives[z.id] = l
		rows[z.id] = {"s": "ready", "left": 0}
	sim.G["surges"] = rows

func on_round_start(n: int) -> void:
	for l: Live in lives.values():
		if l.s == "rest":
			_turn(l, "rest" if l.round > n else "ready")

func join_events(_p: SimPlayer) -> Array:
	var out: Array = []
	for l: Live in lives.values():
		if l.s == "warn" or l.s == "run":
			out.append({"k": "surge", "id": l.z.id, "a": "warn" if l.s == "warn" else "go", "dur": sim.now - l.at, "pid": l.by.id if l.by else 0})
	return out

func _turn(l: Live, s: String) -> void:
	if l.s != s:
		l.s = s
		l.at = sim.now
	sim.G["surges"][l.z.id] = {"s": s, "left": maxi(0, l.round - int(sim.G["round"]))}
	sim.touch_state()

func on_use(p: SimPlayer, item: Dictionary) -> bool:
	if item.get("kind") != "surge" or not lives.has(str(item["id"])):
		return false
	fire(lives[str(item["id"])], p)
	return true

func fire(l: Live, p: SimPlayer) -> void:
	l.by = p
	l.got.clear()
	l.doomed.clear()
	l.die.clear()
	l.killed = 0
	l.paid = 0
	l.next = 0.0
	_turn(l, "warn")
	sim.ev("surge", {"id": l.z.id, "a": "warn", "dur": 0.0, "pid": p.id if p != null else 0})

func tick(dt: float) -> void:
	last_usec = 0
	for l: Live in lives.values():
		if l.s != "warn" and l.s != "run":
			continue
		var t0: int = Time.get_ticks_usec()
		var t: float = sim.now - l.at
		if l.s == "warn":
			if t >= float(l.z.row["warn"]):
				_turn(l, "run")
				sim.ev("surge", {"id": l.z.id, "a": "go", "dur": 0.0, "pid": l.by.id if l.by else 0})
		elif l.z.row["shape"] == "wave":
			_wave(l, t, dt)
		else:
			_cloud(l, t, dt)
		if l.s == "run":
			_bury(l)
			if t >= l.z.total():
				_over(l)
		last_usec += Time.get_ticks_usec() - t0

func _over(l: Live) -> void:
	for z: Zom in l.doomed:
		_kill(l, z)
	l.doomed.clear()
	l.round = int(sim.G["round"]) + int(l.z.row["rest"])
	_turn(l, "rest")
	sim.ev("surge", {"id": l.z.id, "a": "end", "dur": 0.0, "pid": 0, "n": l.killed})
	l.by = null
	if not l.ice.is_empty():
		var ice: Array[Dictionary] = l.ice
		l.ice = []
		sim.later(float(l.z.row.get("refreeze", 20.0)), func() -> void:
			if sim.G["phase"] == "play":
				for r: Dictionary in ice:
					sim.surfaces.add(r["kind"], r["pos"], r["opts"]))

# ---- the wave
func _wave(l: Live, t: float, dt: float) -> void:
	var r: Dictionary = l.z.row
	var speed: float = r["speed"]
	var front: float = t * speed
	_wash(l, front)
	var body: float = r["body"]
	var push := Vector3(l.z.dir.x, 0.0, l.z.dir.y)
	for z: Zom in sim.bodies():
		if z.gone or l.got.has(z.id) or not l.z.holds(z.pos, float(r["reach"])):
			continue
		var u: float = l.z.along(z.pos)
		if u > front or u < front - body - speed * dt or z.outside():
			continue
		l.got[z.id] = sim.now
		if z.big or z.heavy:
			_stagger(l, z, push)
		else:
			_doom(l, z, sim.rng.randf_range(float(r["carry_min"]), float(r["carry_max"])))
	for z: Zom in l.doomed: # along with the water until it is over for them
		if not z.gone and z.state != E.ZS.SPAWN:
			z.climb = {}
			z.atk = {}
			z.knock_v = push * speed * float(r["sweep"])
			z.knock_t = 0.12
			z.stun_t = maxf(z.stun_t, sim.now + 0.15)

func _doom(l: Live, z: Zom, secs: float) -> void:
	l.doomed.append(z)
	l.die.append(sim.now + secs)

func _stagger(l: Live, z: Zom, push: Vector3) -> void:
	var h: Dictionary = l.z.row["big" if z.big else "heavy"]
	if not z.big and float(h.get("push", 0.0)) > 0.0:
		sim.shove(z, push, float(h["push"]), float(h["secs"]), float(h["stun"]))
	elif float(h["stun"]) > 0.0 and z.speed > 0.0:
		z.stun_t = maxf(z.stun_t, sim.now + float(h["stun"]))
	_hurt(z, float(h["hurt"]))

## Big ones only lose a share of what they have, and never the rest of it.
func _hurt(z: Zom, share: float) -> void:
	var n: float = minf(share * z.max_hp, z.hp - 1.0)
	if n > 0.0:
		var h: Hit = Hit.make(z, null, n, ["water"], "wave")
		h.raw = true
		sim.hit(h)

## Puts fires out and takes everything off the floor. The map's own ice comes back later.
func _wash(l: Live, front: float) -> void:
	var what: Variant = l.z.row.get("wash", [])
	for s: SurfacePatch in sim.surfaces.patches.values():
		if s.is_dome() or s.kind == "hole" or not l.z.holds(s.pos, float(l.z.row.get("reach", 3.0))) or l.z.along(s.pos) > front:
			continue
		if what is Array and not (what as Array).has(s.kind):
			continue
		if s.home != "" or s.by == null and is_inf(s.end):
			l.ice.append({"kind": s.home if s.home != "" else s.kind, "pos": s.pos, "opts": {"r": s.r0, "len": s.len, "yaw": s.yaw, "quiet": true, "fixed": true}})
		sim.surfaces.end(s.id, "washed")

# ---- the steam
func _cloud(l: Live, t: float, dt: float) -> void:
	var r: Dictionary = l.z.row
	_wash(l, INF)
	var beat: bool = t >= l.next
	if beat:
		l.next += float(r["every"])
	for z: Zom in sim.bodies():
		if z.gone or z.outside() or not l.z.holds(z.pos, 2.5):
			continue
		var been: float = l.got.get(z.id, 0.0)
		l.got[z.id] = been + dt
		if z.big or z.heavy:
			if beat:
				_hurt(z, float(r["big" if z.big else "heavy"]["hurt"]) * float(r["every"]) / float(r["secs"]))
		elif been == 0.0 and l.doomed.size() + l.killed < int(r["most"]):
			_doom(l, z, sim.rng.randf_range(float(r["cook_min"]), float(r["cook_max"])))
	if beat and l.next <= float(r["secs"]) + 0.01:
		for p: SimPlayer in sim.standing():
			if l.z.holds(p.pos, 2.5):
				_scald(l, p, float(r["player"]) * p.max_hp * float(r["every"]) / float(r["secs"]))

## Somebody has to be left who can pick you up: the last one standing gets away with their life.
func _scald(l: Live, p: SimPlayer, amount: float) -> void:
	if sim.standing().size() <= 1:
		var most: float = p.hp - float(l.z.row["alone"]) * p.max_hp
		amount = minf(amount, most / maxf(1.0, p.stats.ask("damage_taken", 1.0, ["steam"])))
	if amount >= 1.0:
		sim.damage_player(p, amount, p.pos, ["steam"])

# ---- the end of them
## A few per tick: sixty at once would be one big hitch and one big noise.
func _bury(l: Live) -> void:
	var most: int = l.z.row["per_tick"]
	var i: int = 0
	while i < l.doomed.size():
		if sim.now >= l.die[i] and most > 0:
			_kill(l, l.doomed[i])
			most -= 1
			l.doomed[i] = l.doomed[-1]
			l.die[i] = l.die[-1]
			l.doomed.pop_back()
			l.die.remove_at(l.die.size() - 1)
		else:
			i += 1

func _kill(l: Live, z: Zom) -> void:
	if z.gone:
		return
	var h: Hit = Hit.make(z, null, z.hp, ["water"], str(l.z.item["surge"])) # no owner: no kill bonus, no effect of a card or a gun
	h.raw = true
	h.instakill = true
	h.dir = Vector3(l.z.dir.x, 0.0, l.z.dir.y)
	if not sim.hit(h):
		return
	l.killed += 1
	if l.by == null or not l.by.online:
		return
	l.by.kills += 1
	var n: int = mini(int(l.z.row["points"]), int(l.z.row["points_max"]) - l.paid)
	if n > 0:
		l.paid += n
		sim.points(l.by, n, "kill", true)

## {cmd: "surge", id: "wave", go: true}: ready again, or right away.
func dev(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "surge":
		return false
	for l: Live in lives.values():
		if str(m.get("id", l.z.id)) != l.z.id or l.s == "warn" or l.s == "run":
			continue
		l.round = 0
		_turn(l, "ready")
		if m.get("go", false):
			fire(l, p)
	return true
