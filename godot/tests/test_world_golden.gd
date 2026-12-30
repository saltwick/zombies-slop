extends TestCase
## The two old maps must answer exactly like the browser game (data/original/golden_*.json, tests/data/golden_nav_*.json).

func test_queries() -> void:
	for id: String in ["classic", "big"]:
		var g := MapGrid.compile(_bare(id))
		var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/original/golden_%s.json" % id))
		var corner: int = 0
		for r: Dictionary in rows:
			var p := Vector3(r["x"], r["y"], r["z"])
			var d := Vector3(r["d"][0], r["d"][1], r["d"][2]).normalized()
			var at: String = "%s %s" % [id, p]
			near(g.floor_at(p), r["h"], 0.001, at + " floor")
			eq(g.node_at(p) < 0, r["solid"], at + " solid")
			eq(g.blocked(p, 0.4), r["blocked"], at + " blocked")
			eq(g.room_at(p), r["room"] if r["room"] != null else "", at + " room")
			var got: float = g.ray(p, d, 40.0)
			# the browser marches .05 m at a time: it stops up to one step late and may skip a corner it only grazes
			if got < r["ray"] - 0.0502:
				corner += 1
				ok(_grazes(g, p + d * got, d), "%s ray %f, browser %f" % [at, got, r["ray"]])
			else:
				ok(got <= r["ray"] + 0.001, "%s ray %f, browser %f" % [at, got, r["ray"]])
		print("      %s: %d of %d rays touched a corner the browser's march skipped" % [id, corner, rows.size()])

## True when the ray leaves the solid thing again within one browser step.
func _grazes(g: MapGrid, p: Vector3, d: Vector3) -> bool:
	return g.ray(p + d * 0.051, d, 1.0) > 0.0

func test_nav() -> void:
	for id: String in ["classic", "big"]:
		var g := MapGrid.compile(_bare(id))
		var nav := Nav.new()
		nav.setup(g)
		var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/golden_nav_%s.json" % id))
		for r: Dictionary in rows:
			for door: String in g.doors:
				g.set_open(door, r["open"].has(door))
			nav.refresh()
			var f: FlowField = nav.field(g.cell_first[int(r["goal"])])
			for cell: String in r["dist"]:
				var want: float = r["dist"][cell]
				var got: float = f.dist[g.cell_first[int(cell)]]
				if want < 0.0:
					ok(got == INF, "%s goal %d cell %s: got %f, want no way" % [id, r["goal"], cell, got])
				else:
					near(got, want, 0.02, "%s goal %d cell %s" % [id, r["goal"], cell])

## The browser game had no solid machines: without their bodies (data/bodies.json) everything must be as it was. test_world_bodies.gd covers the rest.
static func _bare(id: String) -> Dictionary:
	var m: Dictionary = Data.map(id).duplicate()
	m["bodies"] = false
	return m
