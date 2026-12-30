extends SimModule
## Rivers take zombies along: whoever stands in flowing water drifts a little every tick, before the brains decide where to walk. Water never stops
## anybody: the part of the current that works against a zombie's way is only a share of its own speed. Players are carried by their own machine
## (client/fun/map_motion.gd). The water itself: world/water_flow.gd, numbers: data/attractions.json "current".

var flow := WaterFlow.new()
var on: bool = true                   # tests compare with still water
var moved: int = 0                    # zombies in the current this tick

var _against: float
var _big: float
var _ice: Array[SurfacePatch] = []
var _seen: int = -1

func setup() -> void:
	var c: Dictionary = Data.row("attractions", "current")
	_against = float(c["against"])
	_big = float(c["big"])

func reset(_phase: String) -> void:
	flow = WaterFlow.read(sim.grid)

func tick(dt: float) -> void:
	moved = 0
	if flow.empty() or not on:
		return
	_find_ice()
	var wet: PackedByteArray = flow.wet
	for z: Zom in sim.bodies():
		if z.node < 0 or z.node >= wet.size() or wet[z.node] == 0 or z.gone or z.held or not AiCrowd.loose(z):
			continue
		var v: Vector2 = flow.push(z.node, z.pos)
		if v == Vector2.ZERO or _on_ice(z.pos):
			continue
		if z.big:
			v *= _big
		var way: float = v.x * z.vel.x + v.y * z.vel.z
		if way < 0.0: # against it: slower, but it always gets there
			var most: float = _against * z.speed
			if -way > most:
				v -= Vector2(z.vel.x, z.vel.z) * (way + most) / maxf(z.vel.x * z.vel.x + z.vel.z * z.vel.z, 0.01)
		z.pos.x += v.x * dt
		z.pos.z += v.y * dt
		moved += 1

## Frozen water stands still, and so does whoever is on it.
func _find_ice() -> void:
	_ice.clear()
	if sim.surfaces == null:
		return
	for s: SurfacePatch in sim.surfaces.patches.values():
		if s.kind == "ice":
			_ice.append(s)

func _on_ice(p: Vector3) -> bool:
	for s: SurfacePatch in _ice:
		if s.holds(p):
			return true
	return false
