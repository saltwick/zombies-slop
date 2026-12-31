class_name SpellLedger
extends RefCounted
## The sim's own idea of a player's mana, cooldowns and spare casts. The client owns the real numbers and draws them; this one only stops
## what cannot be, and forgives what the network does (data/abilities.json net). It lives in p.mem["magic"], so a new game empties it.

var mana: float
var at: float                 # when mana was right
var last_cast: Dictionary = {} # one activation per spell per tick, even with instant resets
var ready: Dictionary = {}    # spell -> time it is ready again
var spare: Dictionary = {}    # spell -> [used, time the next one is back]
var gifts: float = 0.0        # mana the client may claim from effects, fills up slowly
var _of: Array = []           # the hook tables that _does was read from
var _does: Dictionary = {}
var bills: Array[Dictionary] = []   # last casts: refunds arrive in them

static func net() -> Dictionary:
	return Data.row("abilities", "net")

static func of(sim: Sim, p: SimPlayer) -> SpellLedger:
	var l: SpellLedger = p.mem.get("magic")
	if l == null:
		l = SpellLedger.new()
		l.mana = AbilityRules.mana_max(p.stats)
		l.at = sim.now
		p.mem["magic"] = l
	l._catch_up(sim, p)
	if p.mem.has("unlimited"):
		l.mana = AbilityRules.mana_max(p.stats)
		l.ready.clear()
		l.last_cast.clear()
		l.spare.clear()
	return l

func _catch_up(sim: Sim, p: SimPlayer) -> void:
	var gap: float = sim.now - at
	at = sim.now
	var most: float = AbilityRules.mana_max(p.stats)
	if not p.mem.has("warding") and not p.mem.has("channel"):
		mana += AbilityRules.mana_regen(p.stats) * float(net()["regen_slack"]) * gap
	for b: Dictionary in bills:
		mana += float(b.get("back", 0.0)) - float(b.get("got", 0.0))
		b["got"] = float(b.get("back", 0.0))
	if not p.mem.has("channel") and does(p, "mana"): # those arrive at the client as `boon`; it says what it has, we believe as much as the limits allow
		gifts = minf(float(SimActions.limits()["mana_burst"]), gifts + gap * float(SimActions.limits()["mana"]))
		var more: float = clampf(p.mana - mana, 0.0, gifts)
		mana += more
		gifts -= more
	mana = minf(mana, most)

## Does any effect of this player do that? Looked up once per set of upgrades: Stats.rebuild() makes a new `hooks` every time.
func does(p: SimPlayer, action: String) -> bool:
	var same: bool = _of.size() == p.wstats.size() + 1 and is_same(_of[0], p.stats.hooks)
	var i: int = 1
	for st: Stats in p.wstats.values():
		same = same and is_same(_of[i], st.hooks)
		i += 1
	if not same:
		_of = [p.stats.hooks]
		for st: Stats in p.wstats.values():
			_of.append(st.hooks)
		_does = {"mana": _find(p, "mana")}
	return _does[action]

static func _find(p: SimPlayer, action: String) -> bool:
	for st: Stats in [p.stats] + p.wstats.values():
		for event: String in st.hooks:
			for row: Dictionary in st.hooks[event]:
				if row["e"].get("do", "") == action:
					return true
	return false

## "" = go ahead, else what is missing: "mana" or "cooldown".
func refuses(sim: Sim, p: SimPlayer, id: String, cost: float) -> String:
	if p.mem.has("unlimited"):
		return ""
	if last_cast.get(id, -1) == sim.ticks:
		return "cooldown"
	if not rested(sim, p, id):
		return "" if spares(sim, p, id) > 0 else "cooldown"
	if mana + float(net()["mana_slack"]) < cost and spares(sim, p, id) <= 0:
		return "mana"
	return ""

func rested(sim: Sim, p: SimPlayer, id: String) -> bool:
	var cd: float = AbilityRules.cooldown(p.stats, id)
	var early: float = minf(float(net()["cd_slack"]), cd * 0.5)
	if id == "blip":
		early = sim.dt # only tick rounding, even with spell-only cooldown perks
	return sim.now >= float(ready.get(id, -99.0)) - early - 0.0001

func spares(sim: Sim, p: SimPlayer, id: String) -> int:
	var c: Dictionary = AbilityRules.charges(p.stats, id)
	if int(c["n"]) <= 0:
		return 0
	var s: Array = spare.get_or_add(id, [0, 0.0])
	var early: float = sim.dt if id == "blip" else float(net()["cd_slack"])
	while int(s[0]) > 0 and sim.now >= float(s[1]) - early:
		s[0] = int(s[0]) - 1
		s[1] = float(s[1]) + float(c["secs"])
	return int(c["n"]) - int(s[0])

## Takes mana and starts the cooldown; a spare cast costs neither. Returns the mana it took.
func charge(sim: Sim, p: SimPlayer, id: String, cost: float, start_cd: bool = true) -> float:
	if p.mem.has("unlimited"):
		return 0.0
	last_cast[id] = sim.ticks
	var free_spell: bool = not rested(sim, p, id) or mana + float(net()["mana_slack"]) < cost
	if spares(sim, p, id) > 0 and (free_spell or cost > 0.0):
		var s: Array = spare[id]
		if int(s[0]) == 0:
			s[1] = sim.now + float(AbilityRules.charges(p.stats, id)["secs"])
		s[0] = int(s[0]) + 1
		return 0.0
	take(cost)
	if start_cd:
		cool(sim, p, id)
	return cost

## False = not enough. For spells that go on costing.
func take(n: float) -> bool:
	if mana + float(net()["mana_slack"]) < n:
		return false
	mana = maxf(mana - n, -float(net()["mana_slack"]))
	return true

func give(p: SimPlayer, n: float) -> void:
	mana = minf(mana + n, AbilityRules.mana_max(p.stats))

## secs < 0: the normal time. A little early counts from when it was ready, so nobody gains by always being early.
func cool(sim: Sim, p: SimPlayer, id: String, secs: float = -1.0) -> void:
	var from: float = maxf(sim.now, float(ready.get(id, 0.0))) if secs < 0.0 else sim.now
	ready[id] = from + (secs if secs >= 0.0 else AbilityRules.cooldown(p.stats, id))

func note(bill: Dictionary) -> void:
	bills.append(bill)
	if bills.size() > 6:
		bills.pop_front()
