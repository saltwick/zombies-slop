class_name SpellShow
extends RefCounted
## One cast as this machine shows it. Mine starts before the sim has heard of it: id is -1 until its `cast` event comes back.

var id: int = -1
var pid: int
var spell: String
var school: String
var row: Dictionary               # numbers with the caster's upgrades as far as this machine knows them
var o: Vector3
var d: Vector3
var at: Vector3 = Vector3.INF
var target: int = 0
var mine: bool = false
var free: bool = false            # made by an effect: no hands, no cost
var t: float = 0.0                # seconds since it began
var over: bool = false
var landed: bool = false          # its end was already shown
var bag: Dictionary = {}          # whatever the school remembers

func n(key: String, fallback: float = 0.0) -> float:
	return float(row.get(key, fallback))

func flat() -> Vector3:
	var f := Vector3(d.x, 0.0, d.z)
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD
