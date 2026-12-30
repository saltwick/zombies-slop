class_name SpellCast
extends RefCounted
## One spell on its way: who, which, with what numbers. Made by sim/abilities.gd, carried around by the spell scripts until everything it started is over.

var id: int
var p: SimPlayer
var spell: String
var row: Dictionary           # numbers after the caster's upgrades (AbilityRules.numbers)
var tags: PackedStringArray
var mul: float = 1.0          # damage factor
var linked: bool = false      # free cast or made by an effect: pays kills, sets off nothing
var bill: Dictionary = {}     # {spell, mana, back, kills}: goes into every hit, sim/hooks.gd counts kills and refunds in it. {} for free ones
var o: Vector3                # hand or eye
var d: Vector3                # aim, length 1
var at: Vector3 = Vector3.INF # aimed spot on the floor
var turn: bool = false        # a wall across the aim, or along it
var target: int = 0           # zombie or player id the caster meant
var seen: Dictionary = {}     # zombie id -> last time this cast touched it

func n(key: String, fallback: float = 0.0) -> float:
	return float(row.get(key, fallback))

## The same cast with another strength: extra shots and pillars.
func part(share: float) -> SpellCast:
	var c := SpellCast.new()
	c.id = id
	c.p = p
	c.spell = spell
	c.row = row
	c.tags = tags
	c.mul = mul * share
	c.linked = linked
	c.bill = bill
	c.o = o
	c.d = d
	c.at = at
	c.turn = turn
	c.seen = seen
	return c

## Flat direction of the aim.
func flat() -> Vector3:
	var f := Vector3(d.x, 0.0, d.z)
	return f.normalized() if f.length_squared() > 0.0001 else Vector3(-sin(p.yaw), 0.0, -cos(p.yaw))
