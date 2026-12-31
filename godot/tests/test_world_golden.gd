extends TestCase
## The delivered maps are the fixtures. Exercise both the physics and nav meaning of each gate.

func test_starting_choices() -> void:
	for id: String in ["classic", "big", "resort"]:
		var g := MapGrid.compile(Data.map(id))
		var start := g.node_room(g.spawn_node)
		var nav := Nav.new()
		nav.setup(g)
		var reached := nav.field(g.spawn_node)
		var cheap: Dictionary = {}
		var schools: Dictionary = {}
		for n: int in g.node_count():
			if reached.dist[n] < INF:
				eq(g.node_room(n), start, id + " reaches only one room")
		for d: Dictionary in g.doors.values():
			if start not in [d.a, d.b]:
				continue
			var other: String = d.b if d.a == start else d.a
			var at: Vector3 = d.pos
			var side: Vector3 = d.dir
			var eye := at + Vector3.UP * 1.45
			eq(g.ray_hit(eye - side, side, 2.0).get("id"), d.id, "shut gate stops the shot")
			ok(g.blocked(at, 0.4), "closed " + d.id)
			g.set_open(d.id)
			nav.refresh()
			ok(not g.blocked(at, 0.4), "open " + d.id)
			ok(g.ray(eye - side, side, 2.0) >= 2.0, "open sight line through " + d.id)
			var route := nav.field(g.spawn_node)
			for s: float in [-1.0, 1.0]:
				var n := g.node_at(at + side * s)
				ok(n >= 0 and route.dist[n] < INF, "bought route through " + d.id)
			if int(d.cost) == 750:
				cheap[other] = true
				for altar: Dictionary in g.items_of("altar"):
					if altar.room == other:
						ok(route.dist[nav.standing(altar.node)] < INF, "first purchase reaches " + altar.school)
						schools[altar.school] = true
			g.set_open(d.id, false)
			nav.refresh()
		eq(cheap.size(), 2, id + " has two distinct 750 exits")
		eq(schools.size(), 2, id + " has one distinct school behind each first exit")
		eq(g.items_of("altar").size(), 6, "six separate altar sites")
		var pegs := g.items_of("grenades")
		eq(pegs.size(), 3, id + " has three grenade pegs")
		for room: String in cheap:
			eq(pegs.filter(func(it: Dictionary) -> bool: return it.room == room).size(), 1, "grenades in " + room)
		for key: String in ["a", "b", "c", "d", "e", "f"]:
			var rolled := Layout.roll(Data.map(id), 1, {"altars": key}).patched()
			var roles: Dictionary = {}
			for it: Dictionary in rolled.items:
				if it.kind == "altar" and cheap.has(it.room):
					roles[it.school in ["fire", "lightning", "toon"]] = true
			eq(roles.size(), 2, "a support and a damage school in " + key)
		eq(g.windows.values().filter(func(w: Dictionary) -> bool: return w.room == start).size(), 4, "four start windows")

func test_doors_name_the_room_ahead() -> void:
	for id: String in ["classic", "big", "resort"]:
		for picks: Dictionary in [{}, {"lift": "open", "closed": "none", "rubble": "clear"}]:
			var g := MapGrid.compile(Data.map(id) if picks.is_empty() else Layout.roll(Data.map(id), 9, picks).patched())
			for d: Dictionary in g.doors.values():
				for sign_from: float in [-1.0, 1.0]:
					var from: Vector3 = d.pos + d.dir * sign_from + Vector3.UP * 0.3
					var room := g.room_at(from)
					ok(room in [d.a, d.b], "%s: %s from %s" % [id, d.id, room])
					var expected: String = g.rooms[d.b if room == d.a else d.a].name
					var board := g.door_destination(d, from)
					eq(board, expected, d.id + " destination from " + room)
					eq(Rules.door_prompt(d, {}, {}, board).vars.name, expected, d.id + " prompt from " + room)

func test_start_boundaries_with_movement_and_holes() -> void:
	for id: String in ["classic", "big", "resort"]:
		var sim := Sim.new().setup({"map": id, "seed": 12, "dev": true})
		var p := sim.join({"name": "Visitor"})
		sim.start()
		var g := sim.grid
		var start := g.node_room(g.spawn_node)
		for d: Dictionary in g.doors.values():
			if start not in [d.a, d.b]:
				continue
			var dir: Vector3 = d.dir
			if g.room_at(d.pos - dir + Vector3.UP * 0.3) != start:
				dir = -dir
			var from: Vector3 = d.pos - dir * 2.0
			var to: Vector3 = d.pos + dir * 2.0
			from.y = g.floor_at(from)
			to.y = g.floor_at(to)
			var yaw := atan2(-dir.x, -dir.z)
			for mode: String in ["jump", "slide", "ice"]:
				var mover := Mover.new()
				mover.grid = g
				mover.stats = Stats.new()
				mover.extra = MapMotion.of(g)
				mover.yaw = yaw
				mover.fwd = 1.0
				mover.want_sprint = true
				mover.place(from)
				mover.vel = dir * 8.0
				mover.hold_slide = mode == "slide"
				if mode == "ice":
					var blocks := IceWallRules.fit(g, from, yaw, 7.0, 3.0, 0.8, 5, [from])
					for block: Dictionary in blocks:
						if IceWallRules.inside(block.pos, yaw, block.w, 0.8, from):
							mover.pos.y = block.pos.y + block.h
				if mode != "slide":
					mover.press_jump()
				for tick: int in 50:
					mover.step(1.0 / 60.0)
					if g.room_at(mover.pos) != start:
						ok(false, "%s crossed %s with %s at %s" % [id, d.id, mode, mover.pos])
						break
			p.pos = from
			var hole: SurfacePatch = sim.surfaces.call("add", "hole", from, {"exit": to, "by": p, "r": 1.5})
			SpellsToon.jump_in(sim.module("abilities") as Abilities, p, hole.id)
			eq(p.pos, from, "closed gate stops Pocket Hole at " + d.id)
			g.set_open(d.id)
			SpellsToon.jump_in(sim.module("abilities") as Abilities, p, hole.id)
			ok(p.pos.distance_to(to) < 0.6, "bought gate accepts Pocket Hole at " + d.id)
			p.cds.erase("hole")
			g.set_open(d.id, false)
		sim.dispose()
