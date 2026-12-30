class_name BotMagic
extends RefCounted
## When a bot reaches for magic, and how it holds the key: the same messages as a client. A grenade, not a gun: only for crowds, or in need.
## Numbers per spell: data/abilities.json, "bots": crowd = how many must be there, r = how wide around the target, near and far = how far away it may be,
## hurt = or when health is under this share, hold = seconds the key stays down, at = me | foe | friend.

var sim: Sim
var p: SimPlayer
var next: float = 0.0
var spell: String = ""          # what I hold
var until: float = 0.0
var turn: float = 0.0           # a wall is drawn sideways

func _init(s: Sim, who: SimPlayer) -> void:
	sim = s
	p = who

## True = my hands are busy: no shooting.
func tick(foe: Zom) -> bool:
	if spell != "":
		return _hold(foe)
	if sim.now < next or not p.alive() or sim.zombies.is_empty():
		return false
	next = sim.now + float(Data.row("abilities", "bots")["every"]) * sim.rng.randf_range(0.7, 1.3)
	for id: String in p.spells:
		if id != "" and _wants(id, foe):
			_press(id, foe)
			return true
	return false

func _rule(id: String) -> Dictionary:
	return (Data.row("abilities", "bots")["spells"] as Dictionary).get(id, {})

func _wants(id: String, foe: Zom) -> bool:
	var rule: Dictionary = _rule(id)
	var magic: Abilities = sim.module("abilities") as Abilities
	if rule.is_empty() or magic == null or magic.ledger(p).mana < AbilityRules.mana_cost(p.stats, id) or not magic.ledger(p).rested(sim, p, id):
		return false
	var hurt: bool = p.hp < p.max_hp * float(rule.get("hurt", 0.0))
	if str(rule["at"]) == "friend":
		return hurt or _friend(id) != null
	if foe == null:
		return false
	var d: float = foe.pos.distance_to(p.pos)
	if d < float(rule.get("near", 0.0)) or d > float(rule.get("far", 99.0)):
		return false
	return hurt or _crowd(foe.pos if str(rule["at"]) == "foe" else p.pos, float(rule["r"])) >= int(rule["crowd"])

func _crowd(at: Vector3, r: float) -> int:
	var n: int = 0
	for z: Zom in sim.near(at + Vector3.UP * 0.9, r):
		n += int(not z.outside() and z.state != E.ZS.SPAWN)
	return n

func _friend(id: String) -> SimPlayer:
	for q: SimPlayer in sim.active():
		if q != p and q.pos.distance_to(p.pos) < float(_rule(id)["r"]) and (q.down or q.hp < q.max_hp * 0.4):
			return q
	return null

func _press(id: String, foe: Zom) -> void:
	var rule: Dictionary = _rule(id)
	var at: Vector3 = p.pos
	if rule["at"] == "friend":
		var q: SimPlayer = _friend(id)
		at = q.pos if q != null else p.pos
	elif rule["at"] == "foe":
		at = foe.pos
	at.y = sim.grid.floor_at(at)
	turn = 0.0
	_say(id, "press", foe.chest() if foe != null else at, {"at": at, "id": foe.id if foe != null else 0})
	spell = id
	until = sim.now + float(rule.get("hold", 0.0))

func _hold(foe: Zom) -> bool:
	turn += float(_rule(spell).get("sweep", 0.0))
	var o: Vector3 = SpellKit.eye(p)
	var to: Vector3 = o + ((foe.chest() - o) if foe != null else AbilityRules.look(p.yaw, 0.0) * 5.0).rotated(Vector3.UP, turn)
	if sim.now < until and p.alive():
		_say(spell, "hold", to)
		return true
	_say(spell, "release", to)
	spell = ""
	return false

func _say(id: String, a: String, to: Vector3, more: Dictionary = {}) -> void:
	var o: Vector3 = SpellKit.eye(p)
	var way: Vector3 = to - o
	sim.message(p, {"t": "cast", "spell": id, "a": a, "o": o, "d": way.normalized() if way.length_squared() > 0.01 else AbilityRules.look(p.yaw, 0.0)}.merged(more))
