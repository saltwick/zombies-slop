class_name SurfacePatch
extends RefCounted
## One patch on the ground: a circle, or a line with round ends when len > 0. Made and owned by sim/surfaces.gd.
## `wall`: a line on something else than a floor, from a to b in space. It gets whoever touches it, and with `gate` everybody who walks through that doorway.

var id: int
var kind: String
var def: Dictionary
var pos: Vector3              # middle, on the floor
var r: float
var r0: float                 # size when it was laid: reactions may let it grow, not without end
var len: float = 0.0
var yaw: float = 0.0          # direction of a line, forward as for players
var a: Vector3                # ends of the line, both = pos for a circle
var b: Vector3
var wall: bool = false
var n: Vector3 = Vector3.UP   # normal of what it sticks to
var gate: Array = []          # [foot, foot] of the doorway whose frame burns, [] = none
var door: String = ""         # sticks to this closed door: over when it opens
var end: float
var ttl: float
var next: float = 0.0
var by: SimPlayer             # null = the map's own
var power: float = 1.0        # damage factor
var tags: PackedStringArray = []  # of the spell that made it, on top of the kind's own
var linked: bool = false      # made by an effect or a free cast: its kills set off nothing
var boss: float = 0.002       # most it takes from a big one per second, share of its full health
var exit: Vector3 = Vector3.INF   # holes: where things come out
var react_t: float = 0.0      # no reaction before this
var up: float = 1.3           # feet this far above and below pos.y still count
var low: float = 1.3
var home: String = ""         # the map's own patch: what it turns back into, it never ends
var clip := Rect2()           # in a pool: only inside this rectangle (x, z)
var pool: int = -1            # number of that pool in grid.waters, -1 = dry land
var gives: bool = false       # heals or strengthens whoever stands in it
var hit_tags: PackedStringArray = []   # all tags of its damage
var lasts: Array = []         # its statuses with the owner's upgrades: [id, seconds, power, longest], see surfaces.gd _ready_up()
var ix: int = 0                # number of its kind
var dome: bool = false
var flat: bool = false        # an ordinary patch: zombies find it by the cell they stand in
var cells: PackedInt32Array = []  # where Surfaces.cells knows it
var nodes: PackedInt32Array = []  # nav nodes it covers, only for kinds zombies avoid

# what the owner's upgrades give everybody who stands in it
var speed: float = 0.0        # added to the walking speed factor
var damage: float = 1.0
var reload: float = 1.0
var heal: float = 0.0         # hp per second on top of the kind's own
var revive: float = 0.0       # seconds in which it gets downed friends up, 0 = it does not

# holes
var swallowed: int = 0
var stuck: Dictionary = {}               # heavy ones that had a leg in it
var most: int = 0             # 0 = what the kind says
var heavy_too: bool = false   # Big Lads fall in as well
var heavy_mul: float = 1.0
var wait: float = 0.0         # seconds down there, 0 = what the kind says

# domes
var full_hits: int = 0
var hits: int = 0             # blows it still takes, 0 = it cannot pop
var follow: SimPlayer = null  # hamster ball: it is always where this one is
var strip: Dictionary = {}    # {id, i, n, wide}: one piece of an Ice Patch that follows the floor
var slope: float = 0.0        # metres up per metre along its yaw
var pull: float = 0.0         # hole: drags them in from this far, at `pull_v` m/s
var pull_v: float = 0.0
var save: Dictionary = {}     # halo: {hp, safe}, keeps people in it from going down
var saved: Dictionary = {}    # player id -> true, once each
var spikes: bool = false      # dome: gives every blow back
var cast: SpellCast = null    # told when it is over

const TALL := 1.75            # what of a zombie can touch a burning wall
const GATE := 0.75            # half as deep as a burning doorway: zombies look down only four times a second

func shape() -> void:
	if wall:
		pos = (a + b) * 0.5
		len = a.distance_to(b)
		return
	var half: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw)) * len * 0.5
	a = pos - half
	b = pos + half

## Flat distance from a point to the edge, below 0 inside. On a wall: distance in space.
func edge(p: Vector3) -> float:
	if wall:
		return p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b) if len > 0.01 else a) - r
	var dx: float = p.x - a.x
	var dz: float = p.z - a.z
	if len > 0.0:
		var ex: float = b.x - a.x
		var ez: float = b.z - a.z
		var t: float = clampf((dx * ex + dz * ez) / (ex * ex + ez * ez), 0.0, 1.0)
		dx -= ex * t
		dz -= ez * t
	var d: float = sqrt(dx * dx + dz * dz) - r
	if pool >= 0:
		d = maxf(d, maxf(maxf(clip.position.x - p.x, p.x - clip.end.x), maxf(clip.position.y - p.z, p.z - clip.end.y)))
	return d

## The spot of its line (or its middle) that is closest to p.
func near_point(p: Vector3) -> Vector3:
	return Geometry3D.get_closest_point_to_segment(p, a, b) if a.distance_squared_to(b) > 0.01 else pos

func holds(p: Vector3, extra: float = 0.0) -> bool:
	if wall:
		return touches(p, extra)
	return p.y - pos.y < up and pos.y - p.y < low and edge(p) <= extra

## Somebody whose feet are here brushes the burning wall, or walks through the doorway it frames.
func touches(p: Vector3, extra: float = 0.0) -> bool:
	if not gate.is_empty():
		var g: Vector3 = gate[0]
		if absf(p.y - g.y) < 1.0:
			var q: Vector3 = Geometry3D.get_closest_point_to_segment(Vector3(p.x, g.y, p.z), g, gate[1])
			if Vector2(q.x - p.x, q.z - p.z).length() <= GATE + extra:
				return true
	if minf(a.y, b.y) - r > p.y + TALL or maxf(a.y, b.y) + r < p.y:
		return false
	var two: PackedVector3Array = Geometry3D.get_closest_points_between_segments(p, p + Vector3.UP * TALL, a, b if len > 0.01 else a + Vector3.UP * 0.01)
	return two[0].distance_to(two[1]) <= r + 0.15 + extra

## Is something at this height on the same floor (or in the same water)?
func level(y: float) -> bool:
	return y - pos.y < up and pos.y - y < low

## Do two patches overlap?
func meets(o: SurfacePatch) -> bool:
	if wall or o.wall: # the circle or line of the other one against points of the line on the wall
		var w: SurfacePatch = self if wall else o
		var f: SurfacePatch = o if wall else self
		for t: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var p: Vector3 = w.a.lerp(w.b, t)
			if (f.wall or f.level(p.y)) and f.edge(p) <= w.r:
				return true
		return false
	if not o.level(pos.y) and not level(o.pos.y):
		return false
	if len <= 0.0:
		return o.edge(pos) <= r
	for t: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		if o.edge(a.lerp(b, t)) <= r:
			return true
	return false

func is_dome() -> bool:
	return dome or def["zombies"].has("repel")

## Under the roof of a dome: a flat ball, 3 m high at the most.
func covers(p: Vector3, height: float = 3.0) -> bool:
	var y: float = p.y - pos.y
	return y > -0.7 and y < height and edge(p) <= 0.0

func row() -> Dictionary:
	var out: Dictionary = {"id": id, "kind": kind, "pos": pos, "r": r, "by": by.id if by != null else 0, "ttl": ttl if is_finite(ttl) else -1.0, "power": power}
	if wall:
		out["n"] = n
		out["way"] = b - a # from one end to the other; the ends are pos -+ half of it
		if not gate.is_empty():
			out["gate"] = gate
	elif len > 0.0:
		out["len"] = len
		out["yaw"] = yaw
	if pool >= 0:
		out["pool"] = pool
		out["clip"] = clip
	if not strip.is_empty():
		out["strip"] = strip
		out["slope"] = slope
	if pull > 0.0:
		out["pull"] = pull
	if not save.is_empty():
		out["save"] = true
	if spikes:
		out["spikes"] = true
	if exit.is_finite():
		out["exit"] = exit
	if follow != null:
		out["follow"] = follow.id
	if hits > 0:
		out["hits"] = hits
		out["full"] = full_hits
	if speed != 0.0:
		out["speed"] = speed
	if damage != 1.0:
		out["damage"] = damage
	if reload != 1.0:
		out["reload"] = reload
	if heal != 0.0:
		out["heal"] = heal
	if revive > 0.0:
		out["revive"] = revive
	return out
