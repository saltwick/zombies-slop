extends SimModule
## Ice Slide: who is riding, where the ice lies, what it does to zombies. The path is simply where the rider has been.
## Port of ../server/ice.js. sim/abilities_ice.gd calls start() and end(); the client steers with core/ice_rules.gd.
## A friend who runs or jumps onto the ribbon behind a rider is carried along it (`guests`), until they jump off or the ice ends. It need not be ridden any more.

var rides: Dictionary = {}   # pid -> {strip, end}
var guests: Dictionary = {}  # pid -> {by, strip}: carried along on somebody else's ribbon
var strips: Array = []       # [{pid, pts: [[pos, time], ...], life, ice}]
var _off: Dictionary = {}    # pid -> earliest time they may be picked up again
var _next: float = 0.0
var _cold: Dictionary = {}   # zombie id -> earliest time it may be frozen again

func _cfg() -> Dictionary:
	return Data.t("ice_ride")["server"]

func reset(_phase: String) -> void:
	rides.clear()
	guests.clear()
	_off.clear()
	strips.clear()
	_cold.clear()
	_next = 0.0

func riding(p: SimPlayer) -> bool:
	return rides.has(p.id)

## more: id (of the cast), stay (seconds the ribbon stays longer), ice (seconds of ice for whoever steps on it).
func start(p: SimPlayer, seconds: float = -1.0, more: Dictionary = {}) -> void:
	end(p)
	_leave(p.id)
	var c: Dictionary = _cfg()
	var dur: float = seconds if seconds > 0.0 else float(c["dur"])
	var strip: Dictionary = {"pid": p.id, "pts": [[p.pos, sim.now]], "stay": float(more.get("stay", 0.0)), "ice": float(more.get("ice", 0.0))}
	strips.append(strip)
	rides[p.id] = {"strip": strip, "end": sim.now + dur + float(c["slack"])} # a little slack: the rider's own clock ends it
	sim.ev("ice", {"a": "start", "pid": p.id, "dur": dur, "id": int(more.get("id", 0)), "stay": strip["stay"]})

func end(p: SimPlayer) -> void:
	_end(p.id)

func _end(pid: int) -> void:
	if rides.erase(pid):
		sim.ev("ice", {"a": "end", "pid": pid})

func _leave(pid: int) -> void:
	if guests.erase(pid):
		_off[pid] = sim.now + float(_cfg()["guest_again"])
		sim.ev("ice", {"a": "off", "pid": pid})

## Friends on somebody else's ribbon, ridden or left behind: carried along when they came running, sliding or jumping, not when they only cross it.
func _guests(now: float) -> void:
	var c: Dictionary = _cfg()
	for pid: int in guests.keys():
		var q: SimPlayer = sim.players.get(pid)
		if q == null or not q.alive() or not strips.has(guests[pid]["strip"]) or _seated(q):
			_leave(pid)
	var wide: float = pow(float(Data.t("ice_ride")["ride"]["half"]) + 0.15, 2.0)
	for s: Dictionary in strips:
		var pid: int = s["pid"]
		var pts: Array = s["pts"]
		var ridden: bool = rides.has(pid) and is_same(rides[pid]["strip"], s)
		for q: SimPlayer in sim.standing():
			if q.id == pid or q.bot or rides.has(q.id) or guests.has(q.id) or now < float(_off.get(q.id, 0.0)) or q.flags & (int(E.F["SPRINT"]) | int(E.F["AIR"]) | int(E.F["SLIDE"])) == 0 or _seated(q):
				continue
			for i: int in maxi(0, pts.size() - 3): # not right behind the rider: they are only standing together
				if q.pos.distance_squared_to(pts[i][0]) < wide:
					var way: Vector3 = pts[i + 1][0] - pts[i][0]
					if not ridden and Vector2(way.x, way.z).normalized().dot(Vector2(-sin(q.yaw), -cos(q.yaw))) < 0.5: # they only cross what somebody left
						break
					guests[q.id] = {"by": pid, "strip": s}
					sim.ev("ice", {"a": "guest", "pid": q.id, "by": pid})
					break

## {t:'ice', off:true}: the rider hopped off.
func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "ice":
		return false
	if m.get("off", false):
		end(p)
		_leave(p.id)
	return true

func on_down(p: SimPlayer) -> void:
	end(p)
	_leave(p.id)

func on_leave(p: SimPlayer) -> void:
	end(p)
	_leave(p.id)

func on_teleport(p: SimPlayer, _to: Vector3) -> void:
	end(p)
	_leave(p.id)

func _seated(p: SimPlayer) -> bool:
	var silly: SimModule = sim.module("silly")
	return silly != null and silly.has_method("seated") and bool(silly.call("seated", p))

func _track(now: float) -> void:
	var c: Dictionary = _cfg()
	for pid: int in rides.keys():
		var r: Dictionary = rides[pid]
		var p: SimPlayer = sim.players.get(pid)
		if p == null or not p.online or p.down or p.dead or now > float(r["end"]) or _seated(p):
			_end(pid)
			continue
		var pts: Array = r["strip"]["pts"]
		if pts.is_empty(): # stood still until the whole path melted
			pts.append([p.pos, now])
		var d: float = p.pos.distance_to(pts[-1][0])
		if d > float(c["break_dist"]):
			_end(pid)
		elif d > float(c["point_gap"]):
			pts.append([p.pos, now])

func tick(_dt: float) -> void:
	var now: float = sim.now
	_track(now)
	if not strips.is_empty() or not guests.is_empty():
		_guests(now)
	var c: Dictionary = _cfg()
	if now < _next or (strips.is_empty() and rides.is_empty()):
		return
	_next = now + float(c["every"])
	var ride: Dictionary = Data.t("ice_ride")["ride"]
	var life: float = float(ride["life"])
	for i: int in range(strips.size() - 1, -1, -1):
		var s: Dictionary = strips[i]
		var pts: Array = s["pts"]
		while not pts.is_empty() and float(pts[0][1]) < now - life - float(s["stay"]):
			pts.pop_front()
		var held: bool = rides.has(s["pid"]) and is_same(rides[s["pid"]]["strip"], s)
		if pts.is_empty() and not held:
			strips.remove_at(i)
	if strips.is_empty() or sim.status == null:
		return
	var half: float = float(ride["half"])
	var freezing: bool = strips.any(func(s: Dictionary) -> bool: return float(s["ice"]) > 0.0)
	for z: Zom in sim.zombies.values():
		if z.gone or z.ty == "heart" or z.state == E.ZS.SPAWN or z.outside():
			continue
		_aura(z, c, now)
		var icy: bool = freezing and now > float(_cold.get(z.id, 0.0))
		if not icy and z.status.has("chilled") and float(z.status["chilled"]["end"]) > now + float(c["keep_chill"]):
			continue
		var reach: float = half + z.radius
		for s: Dictionary in strips:
			var on: bool = false
			for q: Array in s["pts"]:
				var at: Vector3 = q[0]
				if absf(at.x - z.pos.x) < reach and absf(at.z - z.pos.z) < reach and at.y > z.pos.y - float(c["strip_down"]) and at.y < z.pos.y + z.height:
					on = true
					break
			if on and icy and float(s["ice"]) > 0.0: # the ribbon that stays freezes who steps on it
				_cold[z.id] = now + float(c["freeze_cd"])
				sim.status.call("add", z, "iced", float(s["ice"]), 1.0, sim.players.get(s["pid"]))
				break
			if on:
				sim.status.call("add", z, "chilled", float(c["strip_chill_big"] if z.big else c["strip_chill"]), 1.0, sim.players.get(s["pid"]))
				break

## Around the rider: chill everything near, freeze what gets brushed.
func _aura(z: Zom, c: Dictionary, now: float) -> void:
	for pid: int in rides:
		var p: SimPlayer = sim.players[pid]
		var d: float = Vector2(z.pos.x - p.pos.x, z.pos.z - p.pos.z).length() - z.radius
		var dy: float = p.pos.y - z.pos.y
		if d > float(c["aura_r"]) or dy > float(c["aura_up"]) or dy < -float(c["aura_down"]):
			continue
		sim.status.call("add", z, "chilled", float(c["chill_big"] if z.big else c["chill"]), 1.0, p)
		if not z.big and z.climb.is_empty() and d < float(c["freeze_r"]) and dy < float(c["freeze_dy"]) and now > float(_cold.get(z.id, 0.0)):
			sim.status.call("add", z, "frozen", float(c["freeze"]), 1.0, p)
			_cold[z.id] = now + float(c["freeze_cd"])
			z.atk = {}
			z.knock_t = 0.0

func on_spawn(z: Zom) -> void:
	_cold.erase(z.id) # ids are reused

## Somebody joined halfway: everything that is lying around, with its age.
func join_events(_p: SimPlayer) -> Array:
	var list: Array = []
	for s: Dictionary in strips:
		if (s["pts"] as Array).size() > 1:
			var q: Array = []
			for pt: Array in s["pts"]:
				q.append([pt[0], snappedf(sim.now - float(pt[1]), 0.01)])
			list.append({"pid": s["pid"], "q": q, "stay": s["stay"]})
	var out: Array = []
	if not list.is_empty():
		out.append({"k": "ice", "a": "now", "strips": list})
	for pid: int in rides:
		out.append({"k": "ice", "a": "start", "pid": pid, "dur": maxf(0.0, float(rides[pid]["end"]) - sim.now - float(_cfg()["slack"])), "id": 0, "stay": rides[pid]["strip"]["stay"]})
	return out
