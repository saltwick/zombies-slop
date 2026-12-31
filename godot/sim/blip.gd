class_name Blip
extends SimModule
## Blip: everybody has it from the start. The client has already moved when it says {t:'blip', from, to, o, d} (feet, landing,
## eye and look); the sim checks that a body can stand there
## and that the way was open, and puts a cheater or a badly lagged player back. {t:'blip', back: true} undoes the last one (glow-up `blip_return`).
## Event blip{pid, from, to, n, back}. Refused: `nocast{spell: "blip"}` and, when the client is somewhere it cannot be, `tp`.

# A position packet can overtake the cast. Keep the last feet we saw before
# the jump so Undo Button and landing effects still know where it began.
func before_message(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("t") == "i" and m.get("pos") is Vector3 and p.pos.distance_to(m["pos"]) > float(SpellLedger.net()["blip_from"]):
		p.mem["blip_step"] = {"pos": p.pos, "t": sim.now}
	return false

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "blip":
		return false
	if p.alive() and sim.bucket(p, "blip", 8.0, 6.0):
		if m.get("back", false) == true:
			_back(p)
		else:
			_go(p, m)
	return true

func _magic() -> Abilities:
	return sim.module("abilities")

func _go(p: SimPlayer, m: Dictionary) -> void:
	var to: Variant = m.get("to")
	if not SpellKit.ok(to):
		return
	var net: Dictionary = SpellLedger.net()
	var origin: Vector3 = p.pos
	var step: Dictionary = p.mem.get("blip_step", {})
	p.mem.erase("blip_step")
	if not step.is_empty() and sim.now - step.t <= float(net["cd_slack"]) and p.pos.distance_to(to) <= float(net["blip_fix"]):
		origin = step.pos
	var from: Vector3 = origin
	if SpellKit.ok(m.get("from")) and (m["from"] as Vector3).distance_to(from) <= float(net["blip_from"]) and _reach(from, m["from"]):
		from = m["from"]
	var tags: PackedStringArray = AbilityRules.tags("blip")
	var cost: float = AbilityRules.mana_cost(p.stats, "blip", p.airborne(), sim.fx_on("zoomies"))
	var why: String = "busy" if _held(p) else _magic().ledger(p).refuses(sim, p, "blip", cost)
	if why != "":
		_no(p, why, origin)
		return
	var row: Dictionary = AbilityRules.numbers(p.stats, "blip")
	var reach: float = float(row["range"])
	var at: Vector3 = looked(from, to, m.get("o"), m.get("d"), reach)
	if not at.is_finite():
		at = land(from, to, reach, float(net["blip_fix"]))
	if not at.is_finite():
		_no(p, "aim", origin)
		return
	var l: SpellLedger = _magic().ledger(p)
	var bill: Dictionary = {"spell": "blip", "mana": l.charge(sim, p, "blip", cost), "back": 0.0, "kills": 0}
	l.note(bill)
	var secs: float = p.stats.ask("blip_return", 0.0)
	if secs > 0.0:
		p.mem["blip_back"] = {"pos": from, "yaw": p.yaw, "hp": p.hp, "end": sim.now + secs + float(net["cd_slack"])}
	_arrive(p, from, at, at.distance_to(to) > 0.6)
	Hooks.fire(sim, "blip", p, {"pos": at, "from": from, "n": from.distance_to(at), "mana": bill["mana"], "cast": bill, "tags": tags, "spell": "blip"})

## The same search the client made, with the same eye and look: an honest client always lands. INF = that look leads somewhere else.
func looked(from: Vector3, to: Vector3, o: Variant, d: Variant, reach: float) -> Vector3:
	if not SpellKit.ok(o) or not SpellKit.ok(d):
		return Vector3.INF
	var q: Dictionary = AbilityRules.blip_target(sim.grid, AbilityRules.blip_eye(from, (o as Vector3).y), d, reach)
	return q["pos"] if q["ok"] and (q["pos"] as Vector3).distance_to(to) < 0.6 else Vector3.INF

## Without a look, or with one that does not fit: where a Blip to this spot really ends: there, or close by when it does not quite fit. INF = not at all.
func land(from: Vector3, to: Vector3, reach: float, fix: float) -> Vector3:
	var at: Vector3 = AbilityRules.floor_under(sim.grid, to + Vector3.UP * 0.3, 1.0)
	if at.is_finite() and AbilityRules.blip_fair(sim.grid, from, at, reach):
		return at
	var eye: Vector3 = AbilityRules.blip_eye(from, from.y + 1.65)
	for up: float in [0.1, 0.9, -0.4]: # the client's look, as well as we can know it
		var way: Vector3 = to + Vector3.UP * up - eye
		if way.length_squared() < 0.25:
			continue
		var q: Dictionary = AbilityRules.blip_target(sim.grid, eye, way.normalized(), minf(reach, way.length() + 0.4))
		if q["ok"] and (q["pos"] as Vector3).distance_to(to) <= fix:
			return q["pos"]
	return Vector3.INF

## No wall between where the sim thinks somebody is and where they say they started.
func _reach(a: Vector3, b: Vector3) -> bool:
	return SpellKit.open(_magic(), a + Vector3.UP * 1.0, b + Vector3.UP * 1.0) and sim.grid.node_at(b) >= 0

func _held(p: SimPlayer) -> bool:
	var silly: SimModule = sim.module("silly")
	return silly != null and bool(silly.call("seated", p))

func _no(p: SimPlayer, why: String, origin: Vector3) -> void:
	sim.ev_to(p, "nocast", {"pid": p.id, "spell": "blip", "why": why, "mana": snappedf(_magic().ledger(p).mana, 0.1)})
	sim.teleport(p, origin, p.yaw)

## fix = the client stands somewhere else than it thinks.
func _arrive(p: SimPlayer, from: Vector3, at: Vector3, fix: bool, back: bool = false) -> void:
	_magic().interrupt_channel(p)
	if fix or back:
		sim.teleport(p, at, p.yaw)
	else:
		p.pos = at
		p.vel = Vector3.ZERO
		p.cds["input"] = sim.now
		p.tp_t = sim.now + 0.5 # inputs from before the jump are still on their way
		sim.module("players").call("set_node", p)
	sim.ev("blip", {"pid": p.id, "from": from, "to": at, "n": snappedf(from.distance_to(at), 0.1), "back": back})

func _back(p: SimPlayer) -> void:
	var b: Dictionary = p.mem.get("blip_back", {})
	p.mem.erase("blip_back")
	if b.is_empty() or sim.now > float(b["end"]) or _held(p):
		return
	var from: Vector3 = p.pos
	if float(b["hp"]) > p.hp:
		p.hp = minf(p.max_hp, float(b["hp"]))
		sim.touch_state(false)
	_arrive(p, from, b["pos"], true, true)

func on_down(p: SimPlayer) -> void:
	p.mem.erase("blip_back")

func on_teleport(p: SimPlayer, _to: Vector3) -> void:
	p.mem.erase("blip_step")
	p.mem.erase("blip_back")

func player_row(p: SimPlayer, row: Dictionary) -> void:
	var b: Dictionary = p.mem.get("blip_back", {})
	if not b.is_empty() and sim.now < float(b["end"]):
		row["blip_back"] = snappedf(float(b["end"]) - sim.now, 0.1)
