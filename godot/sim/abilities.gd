class_name Abilities
extends SimModule
## Spells: who may cast what, and everything that is on its way because of it. What each one does: abilities_{fire,ice,lightning,holy,toon,luck,shield,ward}.gd,
## walls of ice: ice_walls.gd. What a player carries: loadout.gd.
## Messages {t:'cast', spell, a:'press'|'hold'|'release'|'off', o, d, at, id, turn}, {t:'hole', id}, {t:'spell', spell}. Events and rows: docs/SIM.md, "Abilities".
## Numbers: data/spells.json with the player's upgrades (core/ability_rules.gd), the forgiving part in data/abilities.json.


const TOLD: Array[String] = ["r", "range", "speed", "secs", "delay", "ttl", "len", "charge", "grow", "width", "height", "front", "hits", "yaw"] # numbers everybody gets with `cast`

var scripts: Dictionary = {}     # spell -> the file of its school
var runs: Array[SpellRun] = []
var flights: Array[SpellKit.Flight] = []
var chosen: Dictionary[int, String] = {}   # player id -> the spell on their button, others see it in the hand
var last_usec: int = 0

func setup() -> void:
	var files: Dictionary = {"fire": SpellsFire, "ice": SpellsIce, "lightning": SpellsLightning, "holy": SpellsHoly, "toon": SpellsToon, "shield": SpellsShield}
	var own: Dictionary = {"toon_trouble": SpellsLuck, "ward": SpellsWard} # too much for the file of their school
	for id: String in Data.t("spells"):
		var school: String = str(Data.row("spells", id).get("school", ""))
		if files.has(school):
			scripts[id] = own.get(id, files[school])

func dispose() -> void:
	# Active SpellRuns keep their owning module alive even after the room closes.
	reset("")

func reset(_phase: String) -> void:
	for r: SpellRun in runs:
		if r.busy and r.c.row.get("channel", false):
			r.c.p.mem.erase("channel")
		if r is SpellsLightning.Rush:
			for q: SimPlayer in r.with:
				q.mem.erase("rush") # each runner also holds the spell
	runs.clear()
	flights.clear()
	chosen.clear()

func net() -> Dictionary:
	return SpellLedger.net()

func ledger(p: SimPlayer) -> SpellLedger:
	return SpellLedger.of(sim, p)

## The spell of this kind the player has running, null = none.
func run_of(p: SimPlayer, spell: String) -> SpellRun:
	for r: SpellRun in runs:
		if r.c.p == p and r.c.spell == spell and not r.c.linked:
			return r
	return null

func start(r: SpellRun) -> void:
	if r.busy and r.c.row.get("channel", false):
		runs.push_front(r) # hold/release must reach the hand before a lingering ball
	else:
		runs.append(r)

func interrupt_channel(p: SimPlayer) -> void:
	if not p.mem.has("channel"):
		return
	var r: SpellRun = run_of(p, p.mem["channel"])
	if r != null:
		r.release({})

func _busy(p: SimPlayer) -> bool:
	for r: SpellRun in runs:
		if r.busy and r.c.p == p:
			return true
	return false

func _seated(p: SimPlayer) -> bool:
	return sim.module("silly") != null and bool(sim.module("silly").call("seated", p))

# ---- messages ----
func before_message(p: SimPlayer, m: Dictionary) -> bool:
	return p.mem.has("channel") and m.get("t") in ["fire", "hit", "melee"]

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	match str(m.get("t", "")):
		"cast":
			_cast(p, m)
		"hole":
			if m.get("id") is int and p.alive() and sim.bucket(p, "hole", 2.0, 3.0):
				SpellsToon.jump_in(self, p, m["id"])
		"spell":
			if m.get("spell") is String and AbilityRules.knows(p.spells, m["spell"]) and sim.bucket(p, "spell", 5.0, 10.0):
				chosen[p.id] = m["spell"]
				sim.touch_state(false)
		_:
			return false
	return true

func _cast(p: SimPlayer, msg: Dictionary) -> void:
	var spell: String = msg["spell"] if msg.get("spell") is String else ""
	if not scripts.has(spell):
		return
	var a: String = msg["a"] if msg.get("a") is String else "press"
	var r: SpellRun = run_of(p, spell)
	if a != "press":
		if r != null and sim.bucket(p, "hold", float(net()["holds"]), 30.0):
			_aim(p, r.c, msg)
			if a == "hold":
				r.hold(msg)
			else:
				r.release(msg)
		return
	if not sim.bucket(p, "cast", float(net()["casts"]), float(net()["casts"])):
		return
	if r != null:
		var c: SpellCast = _make(p, spell)
		_aim(p, c, msg)
		r.c.o = c.o
		r.c.d = c.d
		msg["at"] = c.at
		if r.press(msg):
			return
	var why: String = refuses(p, spell)
	if why == "":
		why = _go(p, spell, msg)
	if why != "":
		sim.ev_to(p, "nocast", {"pid": p.id, "spell": spell, "why": why, "mana": snappedf(ledger(p).mana, 0.1)})

## "" or: unknown, down, busy, cooldown, mana.
func refuses(p: SimPlayer, spell: String) -> String:
	if not AbilityRules.knows(p.spells, spell):
		return "unknown"
	if not p.alive():
		return "down"
	if _busy(p) or _seated(p) or run_of(p, spell) is SpellsIce.Slide:
		return "busy"
	return ledger(p).refuses(sim, p, spell, cost(p, spell))

func cost(p: SimPlayer, spell: String) -> float:
	return AbilityRules.mana_cost(p.stats, spell, p.airborne(), sim.fx_on("zoomies"))

func _go(p: SimPlayer, spell: String, msg: Dictionary) -> String:
	var c: SpellCast = _make(p, spell)
	_aim(p, c, msg)
	if c.row.get("channel", false):
		c.row["seek"] = msg.get("seek") == true
	var why: String = scripts[spell].check(self, c)
	if why != "":
		return why
	var l: SpellLedger = ledger(p)
	c.bill = {"spell": spell, "mana": 0.0, "back": 0.0, "kills": 0}
	c.bill["mana"] = l.charge(sim, p, spell, cost(p, spell), not c.row.get("cd_from_end", false))
	l.note(c.bill)
	chosen[p.id] = spell
	tell(c)
	scripts[spell].begin(self, c)
	if not c.row.get("late", false): # begin() set it: this one only counts when it goes off, and calls paid() itself
		paid(c)
	return ""

## `cast` for the effects of the caster. Once per cast that was paid for.
func paid(c: SpellCast) -> void:
	if not c.linked:
		Hooks.fire(sim, "cast", c.p, {"pos": c.p.pos, "at": c.at if c.at.is_finite() else c.p.pos, "tags": c.tags, "spell": c.spell, "mana": c.bill["mana"], "cast": c.bill})

func tell(c: SpellCast) -> void:
	sim.ev("cast", _cast_row(c))

func _cast_row(c: SpellCast) -> Dictionary:
	var e: Dictionary = {"id": c.id, "pid": c.p.id, "school": c.row["school"], "spell": c.spell, "free": c.linked, "a": "start", "o": c.o, "d": c.d}
	if c.at.is_finite():
		e["at"] = c.at
	if c.target != 0:
		e["target"] = c.target
	for k: String in TOLD:
		if c.row.has(k):
			e[k] = snappedf(c.n(k), 0.01)
	if c.row.has("spike_k"):
		e["spikes"] = true
	return e

func _make(p: SimPlayer, spell: String) -> SpellCast:
	var c := SpellCast.new()
	c.id = sim.new_id()
	c.p = p
	c.spell = spell
	c.row = AbilityRules.numbers(p.stats, spell)
	c.tags = AbilityRules.tags(spell)
	return c

## Hand, direction and spot as the client says, as far as they are possible.
func _aim(p: SimPlayer, c: SpellCast, msg: Dictionary) -> void:
	var eye: Vector3 = SpellKit.eye(p)
	var o: Variant = msg.get("o")
	c.o = eye
	if SpellKit.ok(o) and (o as Vector3).distance_to(eye) <= float(net()["origin"]) and SpellKit.open(self, eye, o):
		c.o = o
	var d: Variant = msg.get("d")
	c.d = (d as Vector3).normalized() if SpellKit.ok(d) and (d as Vector3).length_squared() > 0.25 else AbilityRules.look(p.yaw, p.pitch)
	c.at = msg["at"] if SpellKit.ok(msg.get("at")) else Vector3.INF
	c.target = msg["id"] if msg.get("id") is int else 0
	c.turn = msg.get("turn") == true

## A place on a floor the caster can see, at most reach away: the one the client named, else where the aim goes. INF = none.
func spot(c: SpellCast, reach: float, from: Vector3 = Vector3.INF) -> Vector3:
	var g: MapGrid = sim.grid
	if c.at.is_finite():
		var at: Vector3 = AbilityRules.floor_under(g, c.at + Vector3.UP * 0.2, 3.0)
		var start: Vector3 = from if from.is_finite() else c.p.pos
		if at.is_finite() and g.room_at(at) != "" and Vector2(at.x - start.x, at.z - start.z).length() <= reach + float(net()["reach_slack"]):
			if SpellKit.open(self, c.o, at + Vector3.UP * 0.4) or SpellKit.open(self, c.o, at + Vector3.UP * 1.5) or SpellKit.open(self, SpellKit.eye(c.p), at + Vector3.UP * 0.4):
				return at
	var q: Dictionary = AbilityRules.aim_spot(g, c.o, c.d, reach)
	return q["pos"] if q["ok"] else Vector3.INF

# ---- for effects, sim/actions.gd ----
## The spell once more for nothing: no mana, no cooldown, no `cast` event, its damage is linked. aim: "it" = where the event was (ctx.z, ctx.pos), a Vector3 or a Zom.
func free_cast(p: SimPlayer, spell: String, mul: float = 1.0, aim: Variant = "it", ctx: Dictionary = {}) -> void:
	if spell == "same":
		spell = str(ctx.get("spell", ""))
	if not scripts.has(spell) or p == null or not p.alive():
		return
	var c: SpellCast = _make(p, spell)
	c.linked = true
	c.mul = mul
	c.o = SpellKit.eye(p)
	var z: Zom = aim if aim is Zom else ctx.get("z")
	var to: Vector3 = aim if aim is Vector3 else z.pos if z != null else ctx.get("at", ctx.get("pos", p.pos))
	c.target = z.id if z != null else 0
	c.at = Vector3(to.x, sim.grid.floor_at(to), to.z)
	var way: Vector3 = (z.chest() if SpellKit.fair(z) else to + Vector3.UP * 0.8) - c.o
	c.d = way.normalized() if way.length_squared() > 0.5 else AbilityRules.look(p.yaw, p.pitch)
	if scripts[spell].check(self, c) == "":
		tell(c)
		scripts[spell].begin(self, c)

## It left the slot: what is held stops, what lies in the world stays.
func dropped(p: SimPlayer, spell: String) -> void:
	if chosen.get(p.id, "") == spell:
		chosen.erase(p.id)
	for r: SpellRun in runs.duplicate():
		if r.busy and r.c.p == p and r.c.spell == spell:
			runs.erase(r)
			r.stop("moved")

## A patch made by a spell is over, see surfaces.gd end().
func patch_over(s: SurfacePatch, how: String) -> void:
	var c: SpellCast = s.cast
	if s.is_dome():
		SpellsShield.bubble_over(self, s, how)
	if not c.linked:
		Hooks.fire(sim, "expire", c.p, {"pos": s.pos, "tags": c.tags, "spell": c.spell, "n": s.swallowed, "kills": int(c.bill.get("kills", 0)), "cast": c.bill})

## Tells the caster that a cooldown starts now, or is shorter than normal.
func cool(p: SimPlayer, spell: String, secs: float = -1.0) -> void:
	ledger(p).cool(sim, p, spell, secs)
	sim.ev_to(p, "cd", {"pid": p.id, "spell": spell, "secs": snappedf(secs if secs >= 0.0 else AbilityRules.cooldown(p.stats, spell), 0.01)})

# ---- every tick ----
func tick(dt: float) -> void:
	var t0: int = Time.get_ticks_usec()
	if not runs.is_empty():
		var list: Array[SpellRun] = runs.duplicate()
		for r: SpellRun in list:
			if runs.has(r) and not r.tick(dt):
				runs.erase(r)
	if not flights.is_empty():
		var up: Array[SpellKit.Flight] = flights
		flights = []
		for f: SpellKit.Flight in up:
			if SpellKit.fly(self, f):
				flights.append(f)
	last_usec = Time.get_ticks_usec() - t0

func _stop_all(p: SimPlayer, why: String) -> void:
	for r: SpellRun in runs.duplicate():
		if r.c.p == p:
			runs.erase(r)
			r.stop(why)

func on_player_death(p: SimPlayer) -> void:
	interrupt_channel(p)

func on_down(p: SimPlayer) -> void:
	_stop_all(p, "down")

func on_leave(p: SimPlayer) -> void:
	_stop_all(p, "leave")

func on_teleport(p: SimPlayer, _to: Vector3) -> void:
	for r: SpellRun in runs.duplicate():
		if r.c.p == p and r.busy:
			runs.erase(r)
			r.stop("moved")

# ---- blows that do nothing ----
func on_player_damage(p: SimPlayer, amount: float, from: Vector3, tags: PackedStringArray) -> float:
	if tags.has("self") or tags.has("fall"):
		return amount
	for r: SpellRun in runs:
		if r.c.p == p and r.guard(amount, from, tags):
			return 0.0
	if SpellsWard.stands_between(self, p, amount, from, tags) or SpellsShield.dome_takes(self, p, amount, from, tags):
		return 0.0
	return amount if not SpellsHoly.halo_saves(self, p, amount, from) and not SpellsHoly.angel_saves(self, p, amount, from) else 0.0

## Something flies from there at somebody: does a ward or a wall of ice stop it?
func stops(from: Vector3, p: SimPlayer, n: float) -> bool:
	if SpellsWard.between(self, from, p.pos, n):
		return true
	return sim.module("ice_walls") != null and bool(sim.module("ice_walls").call("between", from, p.pos + Vector3.UP * 1.1))

func on_kill(z: Zom, p: SimPlayer, _h: Hit) -> void:
	if z.status_bits != 0 and z.status.has("iced"):
		SpellsIce.shatter(self, z)
	if p != null and p.mem.has("rush"):
		SpellsLightning.rush_on(self, p)

func on_join(p: SimPlayer, back: bool) -> void:
	if back and p.mem.has("magic"):
		var l: SpellLedger = p.mem["magic"]
		for spell: String in l.ready.merged(l.spare):
			var left: float = maxf(0.0, float(l.ready.get(spell, 0.0)) - sim.now)
			var e := {"pid": p.id, "spell": spell, "secs": left}
			if l.spare.has(spell):
				l.spares(sim, p, spell)
				var s: Array = l.spare[spell]
				if s[0] > 0:
					e["spare"] = [s[0], s[1] - sim.now]
			if left > 0.0 or e.has("spare"):
				sim.ev_to(p, "cd", e)
	for r: SpellRun in runs:
		if r.busy or r is SpellsLightning.Sprint or r is SpellsIce.Roll:
			var e := _cast_row(r.c)
			e["age"] = sim.now - r.born
			if r is SpellsIce.Roll:
				e["rolling"] = r.pos
			elif r is SpellsShield.Stance:
				e["blocked"] = r.hits
			sim.ev_to(p, "cast", e)
		r.catch_up(p)

func player_row(p: SimPlayer, row: Dictionary) -> void:
	if chosen.has(p.id):
		row["spell"] = chosen[p.id]
	for r: SpellRun in runs:
		if r.c.p == p:
			r.row(row)
	if p.mem.has("rush"):
		row["rush"] = {"left": snappedf(maxf(0.0, float(p.mem["rush"]["end"]) - sim.now), 0.1), "mul": p.mem["rush"]["mul"]}
	var angel: float = SpellsHoly.angel_left(self, p)
	if angel > 0.0:
		row["angel"] = snappedf(angel, 0.1)

func dev(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "cast": # {spell, mul}: free, at what you look at
		return false
	free_cast(p, str(m.get("spell", "fireball")), float(m.get("mul", 1.0)), p.pos + AbilityRules.look(p.yaw, 0.0) * 6.0)
	return true
