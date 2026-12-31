extends TestCase
## Machines, stalls, altars and claw machines are solid (data/bodies.json): on every map, for people, zombies and shots.

const MAPS: Array[String] = ["classic", "big", "resort"]

func test_solid_and_usable() -> void:
	for id: String in MAPS:
		var g := MapGrid.compile(Data.map(id))
		var nav := Nav.new()
		for d: String in g.doors:
			g.set_open(d)
		nav.setup(g)
		var n: int = 0
		for it: Dictionary in g.items.values():
			var b: Dictionary = MapRows.bodies().get(it["kind"], {})
			var stand: Vector3 = it["stand"]
			ok(not g.blocked(stand, 0.4), "%s %s: you can stand in front of it" % [id, it["id"]])
			ok(stand.distance_to(it["pos"]) < 4.0, "%s %s: in reach" % [id, it["id"]])
			if b.is_empty() or b.get("shots_only", false):
				continue
			n += 1
			ok(g.blocked(it["pos"], 0.2) and g.blocked(it["pos"] + Vector3.UP * 2.6, 0.3) != b.get("stand", false), "%s %s is solid, on top too unless you may stand there" % [id, it["id"]])
			var eye: Vector3 = stand + Vector3.UP * minf(1.2, float(b["h"]) - 0.1)
			ok(g.ray(eye, -it["facing"], 5.0) < stand.distance_to(it["pos"]), "%s %s stops a shot" % [id, it["id"]])
			if not g.rooms[it["room"]].get("apart", false):
				var goal: int = nav._alias[it["node"]]
				ok(goal != it["node"], "%s %s: zombies do not walk through it" % [id, it["id"]])
				ok(not g.pair_edge.has(goal * g.node_count() + int(it["node"])), "%s %s: and do not come for you behind the wall" % [id, it["id"]])
		ok(n > 15, "%s: %d bodies" % [id, n])

## A shut door is a gate, also where a machine or a post stands in the same cell: once bought, zombies come through it.
func test_doors_next_to_things() -> void:
	for id: String in MAPS:
		for seed_: int in 4:
			var m: Dictionary = Layout.roll(MapLoader.read(id), seed_ + 1).patched()
			var shut := MapGrid.compile(m)
			var nav := Nav.new()
			nav.setup(shut)
			var free := MapGrid.compile(m)
			for d: String in free.doors:
				free.set_open(d)
				shut.set_open(d)
			nav.refresh()
			var want := Nav.new()
			want.setup(free)
			eq(nav._cost, want._cost, "%s %d: built with shut doors, then opened = built open" % [id, seed_ + 1])

## The old maps: what a body stands on is the only thing that is different from the browser game.
func test_old_maps_change_only_there() -> void:
	for id: String in ["classic", "big"]:
		var bare: Dictionary = Data.map(id).duplicate()
		bare["bodies"] = false
		var a := MapGrid.compile(bare)
		var b := MapGrid.compile(Data.map(id))
		var under: Dictionary = {}
		for it: Dictionary in b.items.values():
			if MapRows.bodies().has(it["kind"]):
				under[Vector2i(floori(it["pos"].x * 0.5), floori(it["pos"].z * 0.5))] = it["id"]
				under[Vector2i(floori(it["stand"].x * 0.5), floori(it["stand"].z * 0.5))] = it["id"]
		var other: int = 0
		for n: int in a.node_count():
			var c: Vector3 = a.node_center(n)
			if a.blocked(c, 0.3) != b.blocked(c, 0.3) and not under.has(Vector2i(floori(c.x * 0.5), floori(c.z * 0.5))):
				other += 1
		eq(other, 0, id + ": other cells changed")

func test_claw_machine_moves() -> void:
	var g := MapGrid.compile(Data.map("resort"))
	eq(g.show_boxes({"box": {"at": "box0"}, "sale": {}}).size(), 0, "all were solid at first")
	ok(g.blocked(g.items["box0"]["pos"], 0.2) and not g.blocked(g.items["box1"]["pos"], 0.2), "solid where it stands, free where it does not")
	eq(g.show_boxes({"box": {"at": "box1"}, "sale": {"box3": {}}}), ["box1", "box3"] as Array[String], "says where one landed")
	ok(not g.blocked(g.items["box0"]["pos"], 0.2) and g.blocked(g.items["box1"]["pos"], 0.2) and g.blocked(g.items["box3"]["pos"], 0.2), "moved")

func test_it_lands_on_somebody() -> void:
	var sim := Sim.new().setup({"map": "resort", "seed": 3, "dev": true})
	var p: SimPlayer = sim.join({"t": "join", "name": "Under", "color": 0, "token": ""})
	sim.start()
	var to: String = "box3" if sim.G["box"]["at"] != "box3" else "box4"
	p.pos = sim.grid.items[to]["pos"]
	ok(not sim.grid.blocked(p.pos, 0.35), "an empty spot is free")
	sim.G["box"]["at"] = to
	sim.module("box").call("_solid")
	ok(sim.grid.blocked(sim.grid.items[to]["pos"], 0.35), "it stands there now")
	ok(not sim.grid.blocked(p.pos, 0.35) and p.pos.distance_to(sim.grid.items[to]["pos"]) < 2.5, "and I stand next to it: %s" % p.pos)
	sim.dispose()

## A crowd that has to go round a machine arrives.
func test_zombies_walk_round() -> void:
	var m: Dictionary = SimRig.flat_map()
	m["items"] = [{"id": "m", "kind": "machine", "room": "hall", "cx": 20, "cz": 16, "fx": 0, "fz": 1}]
	var r := SimRig.new()
	r.sim.grid = MapGrid.compile(m)
	r.sim.nav.setup(r.sim.grid)
	r.p.pos = Vector3(41, 0, 41)
	r.p.god = true
	r.sim.module("players").call("set_node", r.p)
	var all: Array[Zom] = []
	for ty: String in ["runner", "runner", "brute", "hound"]:
		all.append(r.sim.add_zombie(ty, Vector3(41 + all.size() * 0.4 - 0.6, 0, 24), 0.0))
	r.run(9.0)
	for z: Zom in all:
		ok(z.pos.distance_to(r.p.pos) < 4.0, "%s got to %s" % [z.ty, z.pos])
	r.sim.dispose()

func test_resort_controls_take_bullet_marks() -> void:
	var g := MapGrid.compile(Data.map("resort"))
	for id: String in ["wave", "steam"]:
		var it: Dictionary = g.items[id]
		ok(not g.blocked(it.stand, 0.4), id + " still has room to use it")
		var eye: Vector3 = it.stand + Vector3.UP * 1.5
		var aim: Vector3 = it.pos + Vector3.UP * (0.68 if id == "wave" else 1.02)
		var hit := g.ray_hit(eye, eye.direction_to(aim), 5.0)
		eq(hit.get("kind"), "prop", id + " is hit before the wall")
		ok(float(hit.get("dist", INF)) < eye.distance_to(aim), id + " stops the bullet")
		ok((hit.get("normal", Vector3.ZERO) as Vector3).dot(it.facing) > 0.99, id + " has a face for the mark")
