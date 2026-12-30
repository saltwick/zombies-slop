class_name SurfacePull
extends RefCounted
## Pocket Hole with the vortex: drags them in along the floor, round corners and through open doorways, as far as the way is no longer than its reach.
## Whoever is on the way is held (`pulled`), so the brains leave them alone. sim/surface_work.gd calls it every tick.

static func run(m: Surfaces, s: SurfacePatch) -> void:
	var sim: Sim = m.sim
	var goal: int = sim.grid.node_at(s.pos + Vector3.UP * 0.2)
	var left: int = (s.most if s.most > 0 else int(m.kinds["hole"]["zombies"]["swallow"]["most"])) - s.swallowed
	if goal < 0 or left <= 0 or s.end - sim.now < 0.2:
		return
	var field: FlowField = sim.nav.field(goal)
	var list: Array[Zom] = sim.near(s.pos + Vector3.UP * 0.6, s.pull)
	list.sort_custom(func(a: Zom, b: Zom) -> bool: return a.pos.distance_squared_to(s.pos) < b.pos.distance_squared_to(s.pos))
	for z: Zom in list:
		if left <= 0:
			return
		if z.big or (z.heavy and not s.heavy_too) or z.outside() or z.state == E.ZS.SPAWN or not z.climb.is_empty() or z.node < 0 or field.dist[z.node] * MapGrid.CELL > s.pull + 2.5:
			continue
		var to: Vector3 = s.pos
		var way := Vector3(to.x - z.pos.x, 0.0, to.z - z.pos.z)
		var l: float = way.length()
		if z.node != goal and field.next[z.node] >= 0 and sim.grid.ray(Vector3(z.pos.x, z.pos.y + 0.7, z.pos.z), way / maxf(l, 0.01), l) < l - 0.05:
			to = sim.grid.node_center(field.next[z.node]) # not in sight: the way everybody walks
			way = Vector3(to.x - z.pos.x, 0.0, to.z - z.pos.z)
		left -= 1
		sim.status.call("add", z, "pulled", 0.25, 1.0, s.by, true)
		var v: float = s.pull_v * lerpf(1.3, 0.6, clampf(z.pos.distance_to(s.pos) / s.pull, 0.0, 1.0)) * (0.6 if z.heavy else 1.0)
		var at: Vector3 = sim.grid.slide(z.pos, way.limit_length(v * sim.dt), minf(z.radius, 0.35), minf(z.height, 1.9))
		var n: int = sim.grid.node_at(at)
		if n < 0:
			continue
		var y: float = sim.grid.node_floor(n, at.x, at.z)
		z.pos = Vector3(at.x, maxf(y, at.y - 9.0 * sim.dt), at.z)
		z.node = n
		z.ok_pos = z.pos
