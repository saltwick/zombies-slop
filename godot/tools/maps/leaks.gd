extends Node
## Ways past shut doors: godot --headless --path . res://tools/maps/leaks.tscn -- <map> [--reach=14] [--group=option]
## Every door shut. Prints which areas a player gets into without paying: over a rail, by dropping, or with a Blip. Each one should be meant.

const JUMP := 1.2                     # what a player gets over: data/movement.json, 6.4 up against 18

func _ready() -> void:
	var id: String = "resort"
	var reach: float = 14.0
	var picks: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--reach="):
			reach = float(a.get_slice("=", 1))
		elif a.begins_with("--"):
			picks[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			id = a
	for line: String in find(Layout.roll(MapLoader.read(id), 1, picks).patched(), reach):
		print(line)
	get_tree().quit()

## Areas = what is connected on foot (or for zombies) while every door is shut.
static func find(m: Dictionary, reach: float) -> PackedStringArray:
	var g := MapGrid.compile(m)
	for d: String in g.doors:
		g.set_open(d, false)
	for b: String in g.block_ids:
		if b.begins_with("body:"):
			g.set_open(b)
	var nav := Nav.new()
	nav.setup(g)
	var n: int = g.node_count()
	var area: PackedInt32Array = []
	area.resize(n)
	area.fill(-1)
	var names: Array[Dictionary] = []
	for s: int in n:
		if area[s] >= 0 or nav.standing(s) != s or g.rooms[g.node_room(s)].get("apart", false):
			continue
		var f: FlowField = nav.field(s)             # who gets to s: zombies climb and drop, so that is the area
		names.append({})
		for k: int in n:
			if area[k] < 0 and f.dist[k] < INF and nav.standing(k) == k and nav.dist(k, s) < INF:
				area[k] = names.size() - 1
				names[-1][g.node_room(k)] = true
	var out: PackedStringArray = []
	var seen: Dictionary = {}
	for a: int in n:
		if area[a] < 0:
			continue
		var p: Vector3 = g.node_center(a)
		var x: int = g.span_cell[a] % g.width
		var z: int = g.span_cell[a] / g.width
		var r: int = ceili(reach * 0.5) + 1
		for dz: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if x + dx < 0 or z + dz < 0 or x + dx >= g.width or z + dz >= g.depth:
					continue
				var i: int = (z + dz) * g.width + x + dx
				for b: int in range(g.cell_first[i], g.cell_first[i] + g.cell_count[i]):
					if area[b] < 0 or area[b] == area[a]:
						continue
					var key: Vector2i = Vector2i(area[a], area[b])
					var q: Vector3 = g.node_center(b)
					var how: String = ""
					if absi(dx) + absi(dz) == 1 and g.pair_edge.has(a * n + b) and g.pair_edge[a * n + b][0] == MapGrid.K_RAIL and q.y < p.y + 1.0 and not g.blocked(Vector3((p.x + q.x) * 0.5, maxf(p.y, q.y), (p.z + q.z) * 0.5), 0.3, 1.8, JUMP):
						how = "over the rail"
					elif AbilityRules.blip_fair(g, p, q, reach) and AbilityRules.blip_fair(g, p + Vector3(0.23, 0, 0.11), q, reach):   # twice: a ray through the very corner of two walls slips past both
						how = "Blip"
					if how != "" and (not seen.has(key) or how == "over the rail" and seen[key] != how):
						seen[key] = how
						out.append("%s: %s -> %s  %s to %s" % [how, ",".join(names[area[a]].keys().slice(0, 4)), ",".join(names[area[b]].keys().slice(0, 4)), p, q])
	return out
