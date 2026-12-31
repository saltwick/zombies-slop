extends SimModule
## The carousel and rivers move bodies before the brains decide where to walk.
## Players ride locally in client/fun/map_motion.gd. Tuning in data/attractions.json.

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
	if sim.grid.carousel and sim.G["power"]:
		sim.G["power_at"] = sim.now

func on_event(k: String, _data: Dictionary) -> void:
	if k == "poweron" and sim.grid.carousel:
		sim.G["power_at"] = sim.now

func _turn(deck: Carousel, dt: float) -> void:
	var turn: float = deck.angle(sim.G, sim.now) - deck.angle(sim.G, sim.now - dt)
	for p: SimPlayer in sim.active():
		if p.bot and not p.dead and deck.holds(p.pos):
			p.pos = deck.turn(p.pos, turn)
			p.yaw = wrapf(p.yaw + turn, -PI, PI)
			p.node = sim.grid.node_at(p.pos)
	for z: Zom in sim.bodies():
		if not z.gone and AiCrowd.loose(z) and deck.holds(z.pos):
			z.pos = deck.turn(z.pos, turn)
			z.yaw = wrapf(z.yaw + turn, -PI, PI)
			z.vel = z.vel.rotated(Vector3.UP, turn)
			z.node = sim.grid.node_at(z.pos)

func tick(dt: float) -> void:
	moved = 0
	if sim.grid.carousel and sim.G["power"]:
		_turn(sim.grid.carousel, dt)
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
