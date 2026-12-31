class_name LlamaModule
extends SimModule
## LLAMAGEDDON, the round boss: charge, stomp, candy spit, furious below a third of its health.
## Port of the llama parts of ../server/quest.js. The round cannot end while it is due or alive.

class Charge:
	extends RefCounted
	var dir: Vector3
	var left: float
	var at: float
	var hit: Dictionary[int, bool] = {}

class Mind:
	extends RefCounted
	var next: float = 0.0
	var cast: float = 0.0     # busy with an attack until
	var base: float = 3.2
	var rage: bool = false
	var charge: Charge = null
	var spot: Vector3 = Vector3.INF   # where it was when it last got anywhere
	var spot_t: float = 0.0

const TAGS: PackedStringArray = ["zombie", "charge"]
const LOOT: Array[String] = ["insta", "double", "nuke", "carpenter", "zoomies"]

var due: bool = false         # announced for this round, not here yet
var llama: Zom = null

var _c: Dictionary
var _z: ZombiesModule

func setup() -> void:
	_c = Data.t("ai")["llama"]
	_z = sim.module("zombies") as ZombiesModule
	_z.register("llama", self)

func reset(_phase: String) -> void:
	due = false
	llama = null

func is_llama_round(n: int) -> bool:
	if sim.diff.has_method("llama_round"):
		return sim.diff.call("llama_round", n)
	return n >= int(_c["from_round"]) and n % 5 == int(_c["from_round"]) % 5

func on_round_start(n: int) -> void:
	due = is_llama_round(n)
	if due:
		sim.later(4.0, _due.bind(n))

func _due(n: int) -> void:
	if not due or int(sim.G["round"]) != n or sim.hold_rounds:
		return
	if sim.calm:
		sim.later(1.0, _due.bind(n))
	else:
		spawn()

func pending() -> int: # one more still has to come: the round goes on
	return 1 if due else 0

func spawn() -> Zom:
	var at: Vector3 = spot()
	var z: Zom = sim.add_zombie("llama", at, 2.0)
	if z == null:
		return null
	var hp: float = float(sim.diff.call("llama_hp", maxi(1, int(sim.G["round"])), maxi(1, sim.active().size())))
	z.hp = hp
	z.max_hp = hp
	var m := Mind.new()
	m.next = sim.now + 5.0
	m.base = z.speed
	z.data["mind"] = m
	llama = z
	due = false
	_sync()
	sim.touch_state()
	sim.ev("llama", {"id": z.id, "a": "spawn", "pos": z.pos})
	return z

## Close by foot, but not in anybody's face.
func spot() -> Vector3:
	var map: AiMap = _z.map
	var ps: Array[SimPlayer] = []
	var q := sim.module("quest") as QuestModule
	var arena: bool = q != null and q.fighting()
	for p: SimPlayer in sim.standing():
		if map.away(p.node) == arena:
			ps.append(p)
	var goal: int = ps[sim.rng.randi() % ps.size()].node if not ps.is_empty() else sim.grid.spawn_node
	var good: Array[Vector3] = []
	for r: Dictionary in map.spawn_rows():
		var n: int = r["node"]
		if n >= 0 and map.away(n) == arena and (arena or (map.reachable(n) and map.dist(goal, n) < 16.0)) and _far_from(ps, r["pos"]):
			good.append(r["pos"])
	if not good.is_empty():
		return good[sim.rng.randi() % good.size()]
	var best: Vector3 = sim.player_spawn(0)["pos"]
	for k: int in 300:
		var n: int = map.random_node(sim.rng)
		if map.away(n) == arena and map.reachable(n) and map.dist(goal, n) > 3.0 and map.dist(goal, n) < 18.0:
			best = map.center(n)
			if _far_from(ps, best):
				break
	return best

func _far_from(ps: Array[SimPlayer], at: Vector3) -> bool:
	for p: SimPlayer in ps:
		if AiAttacks.flat(p.pos, at) <= 7.0:
			return false
	return true

func relocate(z: Zom) -> void:
	_z.forget(z)
	_z.map.land(z, spot())
	z.state = E.ZS.SPAWN
	z.rise_t = sim.now + 1.5
	z.stuck_t = sim.now + 2.0
	z.far_t = sim.now + 2.0
	var m: Mind = z.data.get("mind")
	if m != null:
		m.charge = null
		m.cast = 0.0

## The health bar belongs to the big boss whenever he is up.
func _sync() -> void:
	var now_boss: Variant = sim.G.get("boss")
	if now_boss is Dictionary and (now_boss as Dictionary).has("stage"):
		return
	if llama == null or llama.gone:
		llama = null
		for z: Zom in sim.zombies.values():
			if z.ty == "llama" and not z.gone:
				llama = z
	sim.G["boss"] = null if llama == null else {"hp": maxi(0, roundi(llama.hp)), "max": roundi(llama.max_hp), "name": str(Data.row("zombies", "llama").get("name", "LLAMA")), "id": llama.id}
	sim.touch_state(false)

func on_hurt(h: Hit, _dealt: float) -> void:
	if h.z.ty == "llama":
		_sync()

func on_kill(z: Zom, _p: SimPlayer, h: Hit) -> void:
	if z.ty != "llama":
		return
	_sync()
	if h != null and h.quiet:
		return
	for p: SimPlayer in sim.active():
		sim.points(p, int(_c["points"]), "llama")
	var kinds: Array[String] = LOOT.duplicate()
	var loot: Array[String] = ["maxammo"]
	for i: int in 2:
		loot.append(kinds.pop_at(sim.rng.randi() % kinds.size()))
	for i: int in loot.size():
		var at: Vector3 = z.pos + Vector3(cos(i * 2.1), 0.0, sin(i * 2.1)) * 1.8
		sim.drop_at(loot[i], at if sim.grid.node_at(at) >= 0 else z.pos)
	sim.toast_all("llama_dead", {"n": int(_c["points"])})

func _dmg(key: String) -> float:
	return float(_c[key]) * _z.cruelty()

## True = busy with an attack of its own.
func brain(z: Zom, _b: AiBrain, t: SimPlayer, d: float, dt: float) -> bool:
	var now: float = sim.now
	var m: Mind = z.data.get("mind")
	if m == null:
		m = Mind.new()
		m.base = z.speed
		m.next = now + 3.0
		z.data["mind"] = m
	var rage: bool = z.hp < z.max_hp * float(_c["rage_at"])
	if rage and not m.rage:
		m.rage = true
		z.speed = m.base * float(_c["rage_speed"])
		sim.toast_all("llama_rage")
	if d < 7.0 or AiAttacks.flat(z.pos, m.spot) > 1.5:
		m.spot = z.pos
		m.spot_t = now
	elif now - m.spot_t > float(_c["wedged_after"]):   # its attacks keep the ordinary stuck clock at zero
		m.spot_t = now
		_z.relocate(z)
		return true
	if m.charge != null:
		_run(z, m, rage, dt, now)
		return true
	if m.cast > now:
		z.state = E.ZS.ATTACK
		return true
	if now < m.next or not z.atk.is_empty():
		return false
	var can: Array[String] = []
	if d < 7.0:
		can.append_array(["stomp", "stomp"])
	if d < 26.0:
		can.append("spit")
	if d > 4.0 and d < 20.0 and absf(t.pos.y - z.pos.y) < 3.0 and sim.nav.clear(z.pos, t.pos, 0.9):
		can.append_array(["charge", "charge"])
	if can.is_empty():
		return false
	var a: String = can[sim.rng.randi() % can.size()]
	m.next = now + (2.8 if rage else 4.6)
	z.yaw = atan2(t.pos.x - z.pos.x, t.pos.z - z.pos.z)
	z.state = E.ZS.ATTACK
	match a:
		"stomp":
			_say(z, a, z.pos)
			AiAttacks.slam(sim, z.pos, 6.0, 0.95, _dmg("stomp"), z)
			m.cast = now + 1.2
		"spit":
			_say(z, a, t.pos)
			m.cast = now + 1.3
			_volley(z, t)
		"charge":
			var c := Charge.new()
			c.dir = Vector3(t.pos.x - z.pos.x, 0.0, t.pos.z - z.pos.z) / d
			c.left = d + 5.0
			c.at = now + (0.65 if rage else 0.9)
			m.charge = c
			_say(z, a, z.pos + c.dir * c.left)
	return true

func join_events(_p: SimPlayer) -> Array:
	var out: Array = []
	for z: Zom in sim.bodies():
		if z.ty == "llama":
			var m: Mind = z.data.get("mind")
			if m and m.charge:
				var c := m.charge
				out.append({"k": "llama", "a": "charge", "id": z.id, "pos": z.pos + c.dir * c.left, "wait": maxf(0.0, c.at - sim.now)})
	return out

func _say(z: Zom, a: String, at: Vector3) -> void:
	sim.ev("llama", {"id": z.id, "a": a, "pos": at})

func _run(z: Zom, m: Mind, rage: bool, dt: float, now: float) -> void:
	var c: Charge = m.charge
	z.state = E.ZS.ATTACK
	z.yaw = atan2(c.dir.x, c.dir.z)
	if now < c.at:
		return
	var step: float = minf(c.left, (18.0 if rage else 15.0) * dt)
	var before: Vector3 = z.pos
	_z.map.keep_in(z, c.dir * step, 0.6)
	_z.map.fit(z, 0.95, dt)
	c.left -= step
	for p: SimPlayer in sim.standing().duplicate():
		if not c.hit.has(p.id) and AiAttacks.flat(p.pos, z.pos) < 2.3 and absf(p.pos.y - z.pos.y) < 2.5:
			c.hit[p.id] = true
			sim.damage_player(p, _dmg("charge"), z.pos, TAGS)
	if c.left <= 0.01 or (z.pos - before).dot(c.dir) < step * 0.4:
		m.charge = null
		m.cast = now + 0.7
		z.aim_t = 0.0

func _volley(z: Zom, t: SimPlayer) -> void:
	var ps: Array[SimPlayer] = []
	for p: SimPlayer in sim.standing():
		if sim.targetable(p, z) and AiAttacks.flat(p.pos, z.pos) < 28.0:
			ps.append(p)
	for k: int in 5:
		sim.later(0.35 + k * 0.16, func() -> void:
			if z.gone:
				return
			var p: SimPlayer = ps[k % ps.size()] if not ps.is_empty() else t
			var o: float = 0.0 if k < ps.size() else 5.0
			var at: Vector3 = p.pos + Vector3((sim.rng.randf() - 0.5) * o, 0.0, (sim.rng.randf() - 0.5) * o)
			AiAttacks.spit(sim, z, at, _dmg("spit"), 3.9, 2.0))

func dev(_p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "llama":
		return false
	spawn()
	return true
