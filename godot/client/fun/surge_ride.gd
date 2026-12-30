class_name SurgeRide
extends RefCounted
## What a wave does to the one it hits: where it drags me and when my eyes are under water. Pure, tests run it with a Mover. A new one for every wave.

var pull := Vector2.ZERO        # m/s
var wet: bool = false           # eyes under water
var been: float = 0.0           # seconds under water so far: nobody is kept down longer than data/surges.json says
var hit: bool = false           # it has reached me

var _drag: float = 0.0          # seconds it has been carrying me

func step(z: SurgeZone, p: Vector3, t: float, dt: float, eye: float) -> void:
	var me: Dictionary = z.row["me"]
	var since: float = t - z.along(p) / float(z.row["speed"])
	var deep: float = z.level(since) - (p.y - z.y) if z.holds(p, float(z.row["crest"])) else 0.0
	hit = hit or deep > 0.4
	wet = deep > eye and been < float(me["under"])
	been += dt if wet else 0.0
	pull = Vector2.ZERO
	if deep > 0.4 and _drag < float(me["secs"]):
		_drag += dt
		var side: float = sin(_drag * 5.0 + p.x) * 0.35 # it shuffles you about
		pull = (z.dir + Vector2(-z.dir.y, z.dir.x) * side) * float(me["drag"]) * (1.0 - _drag / float(me["secs"]))
