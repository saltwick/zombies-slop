extends SimModule
## Bin Lid of Justice: who threw it, what it hits, who caught it, and the block while it is on the arm.
## The flight itself is core/lid_rules.gd. Port of ../server/shield.js.
## Wire: ev 'lid' {v: [[pid, throw number, corner kind, ms, from, to, ms to get there, zombie id], ...]},
## CAUGHT and GONE rows stop after ms. One event per tick for all lids together.

const WEAPON := "shield"

var fly: Dictionary = {}   # pid -> LidRules.Lid
var out: Array = []
var _meta: Dictionary = {} # pid -> {n, boss: damage already dealt to big ones}

func reset(_phase: String) -> void:
	fly.clear()
	_meta.clear()
	out.clear()

func is_out(p: SimPlayer) -> bool:
	return fly.has(p.id)

func _weapon(p: SimPlayer) -> Dictionary:
	for w: Dictionary in p.weapons:
		if w["id"] == WEAPON:
			return w
	return {}

func _cfg(key: String) -> Dictionary:
	return Data.t("lid")[key]

func _arm(p: SimPlayer) -> Vector3:
	return p.pos + Vector3(0.0, float(_cfg("arm")["hand"]), 0.0)

func _flush(pid: int, s: LidRules.Lid) -> void:
	var n: int = _meta[pid]["n"]
	for c: Array in s.out:
		out.append([pid, n, c[0], roundi(float(c[1]) * 1000.0), c[2], c[3], roundi(float(c[4]) * 1000.0), c[5]])
	if not s.out.is_empty():
		_meta[pid]["leg"] = out.back()
	s.out.clear()

func join_events(_p: SimPlayer) -> Array:
	var rows: Array = []
	for pid: int in fly:
		var leg: Array = _meta[pid]["leg"]
		rows.append(leg + [roundi(fly[pid].t * 1000.0)])
	return [] if rows.is_empty() else [{"k": "lid", "v": rows}]

func _done(pid: int, kind: int) -> void:
	var s: LidRules.Lid = fly[pid]
	out.append([pid, _meta[pid]["n"], kind, roundi(s.t * 1000.0)])
	fly.erase(pid)
	_meta.erase(pid)

## Gone at once and back on the arm: down, dead, left, moved to another place.
func end(p: SimPlayer) -> void:
	if fly.has(p.id):
		_done(p.id, LidRules.V.GONE)

func on_teleport(p: SimPlayer, _to: Vector3) -> void:
	end(p)

## The boss is no target while nothing can hurt him, but the lid still bounces off.
func _bodies() -> Array:
	var list: Array = []
	var boss: Variant = sim.G.get("boss")
	var shielded: bool = boss is Dictionary and bool((boss as Dictionary).get("inv", false))
	var shrunk: float = float(Data.t("gum")["rules"]["tiny"])
	for z: Zom in sim.zombies.values():
		if z.ty == "boss" and z.state == E.ZS.SPAWN:
			continue
		var k: float = shrunk if z.tiny else 1.0
		list.append(LidRules.Body.make(z.id, z.pos, z.radius * k, z.height * k, z.ty == "boss" and shielded))
	return list

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "shield":
		return false
	if sim.G["phase"] != "play" or p.dead or p.down:
		return true
	var a: String = str(m.get("a", ""))
	var s: LidRules.Lid = fly.get(p.id)
	if a == "back":
		if s != null and s.back.is_empty() and sim.bucket(p, "lidback", 5.0, 5.0):
			LidRules.turn_back(s, _arm(p))
			_flush(p.id, s)
		return true
	if a == "throw" and sim.bucket(p, "lid", 4.0, 5.0):
		_throw(p, m)
	return true

func _throw(p: SimPlayer, m: Dictionary) -> void:
	var w: Dictionary = _weapon(p)
	var n: int = (int(m["n"]) & 1023) if m.get("n") is int else 0
	var o: Variant = m.get("o")
	var d: Variant = m.get("d")
	var fine: bool = not w.is_empty() and o is Vector3 and d is Vector3 and (o as Vector3).is_finite() and (d as Vector3).is_finite()
	if fine:
		var l: float = (d as Vector3).length()
		fine = l >= 0.9 and l <= 1.1
	var s: LidRules.Lid = fly.get(p.id)
	if fine and s != null:
		fine = not s.back.is_empty() and float(s.back["at"]) + float(s.back["dur"]) - s.t <= float(_cfg("arm")["catch_window"])
	if not fine:
		sim.ev_to(p, "lid", {"v": [[p.id, n, LidRules.V.GONE, 0]]})
		return
	if s != null:
		_done(p.id, LidRules.V.CAUGHT) # as good as caught
	var eye: Vector3 = p.pos + Vector3(0.0, float(_cfg("arm")["eye"]), 0.0)
	var from: Vector3 = o # it leaves from where you are, not from where you say you are
	var gap: Vector3 = from - eye
	var dist: float = gap.length()
	var g: MapGrid = sim.grid
	var off_map: bool = g.width > 0 and (from.x <= 0.0 or from.z <= 0.0 or from.x >= g.width * MapGrid.CELL or from.z >= g.depth * MapGrid.CELL)
	if dist > float(_cfg("arm")["reach"]) or off_map or (dist > 0.05 and g.ray(eye, gap / dist, dist) < dist):
		from = eye
	s = LidRules.new_lid(from, d, bool(w.get("pap", false)))
	fly[p.id] = s
	_meta[p.id] = {"n": n, "boss": 0.0, "hits": 0}
	Hooks.shot(sim, p, w)
	LidRules.corner(sim.grid, s, LidRules.V.THROW, _bodies())
	_flush(p.id, s)

func _strike(q: LidRules.Body, s: LidRules.Lid, p: SimPlayer) -> void:
	var z: Zom = sim.zombies.get(q.id)
	if z == null:
		q.dead = true
		return
	var w: Dictionary = _weapon(p)
	var c: Dictionary = _cfg("damage")
	var full: float = float(Guns.def(WEAPON)["dmg"]) * (1.0 + int(sim.G["round"]) * float(c["per_round"]))
	var d: float = full
	var heavy: bool = z.ty == "boss" or z.ty == "llama"
	if heavy: # one throw only takes so much out of a big one
		var meta: Dictionary = _meta[p.id]
		d = minf(full * float(c["heavy"]), full * float(c["boss_cap"]) - float(meta["boss"]))
		if d <= 0.0:
			return
		meta["boss"] = float(meta["boss"]) + d
	elif z.ty == "brute":
		d *= float(c["brute"])
	var dir := Vector3(s.dir.x, 0.0, s.dir.z).normalized()
	var hit: Hit = Hit.make(z, p, d, Guns.tags(w), "shield")
	hit.weapon = w
	hit.dir = dir
	hit.nth = int(_meta[p.id]["hits"])
	_meta[p.id]["hits"] = hit.nth + 1
	if not sim.hit(hit) and not z.big and z.ty != "brute" and z.climb.is_empty():
		sim.shove(z, dir, float(c["knock"]), float(c["knock_time"]), float(c["stun"]))
	if z.gone:
		q.dead = true

func tick(dt: float) -> void:
	if not fly.is_empty():
		var list: Array = _bodies()
		for pid: int in fly.keys():
			var p: SimPlayer = sim.players.get(pid)
			if p == null or not p.online or p.down or p.dead or _weapon(p).is_empty():
				_done(pid, LidRules.V.GONE)
				continue
			for q: LidRules.Body in list:
				if not sim.zombies.has(q.id):
					q.dead = true
			var s: LidRules.Lid = fly[pid]
			var home: bool = LidRules.step(sim.grid, s, dt, list, _arm(p), _strike.bind(p))
			if not fly.has(pid):
				continue
			_flush(pid, s)
			if home:
				_done(pid, LidRules.V.CAUGHT)
	if not out.is_empty():
		sim.ev("lid", {"v": out})
		out = []

## Held up in front of you: blocking, with the lid on the arm and in the hands.
func guarding(p: SimPlayer) -> bool:
	return p.flags & int(E.F["BLOCK"]) != 0 and not p.down and not p.kout and str(p.weapon().get("id", "")) == WEAPON and not is_out(p)

## What is left of a zombie's swing. Decided here from your yaw and flag, never by the client.
func on_player_damage(p: SimPlayer, amount: float, from: Vector3, tags: PackedStringArray) -> float:
	if not tags.has("melee") or not guarding(p):
		return amount
	var c: Dictionary = _cfg("block")
	var to := Vector2(from.x - p.pos.x, from.z - p.pos.z)
	var d: float = to.length()
	if d > 0.05 and Vector2(-sin(p.yaw), -cos(p.yaw)).dot(to / d) < float(c["cone"]):
		return amount
	sim.ev("block", {"pid": p.id})
	return amount * (1.0 - float(c["cut"]))
