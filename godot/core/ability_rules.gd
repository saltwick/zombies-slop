class_name AbilityRules
extends RefCounted
## The maths of abilities that client and sim must agree on: what a spell costs and reaches with your upgrades, where a Blip lands,
## where an aimed spell comes down, what an altar sells. Pure and stateless. Tables: spells, schools, blip, abilities.
## `st` = the Stats of the player (null = without upgrades), `carried` = p.spells / the row's `spells`: one id per slot, "" = empty.

const RADIUS := 0.42            # a little fatter than the body, so you never land touching
const HEIGHT := 1.8
const EYE_LOW := 0.9
const EYE_HIGH := 1.75

## field of a spell -> [stat, lowest and highest as a share of the base, highest value]
const NUMBERS := {
	"r": ["ability_radius", 0.5, 2.0, 99.0],
	"range": ["ability_range", 0.5, 9.0, 40.0],
	"len": ["ability_length", 0.5, 9.0, 20.0],
	"ttl": ["ability_secs", 0.3, 2.5, 99.0],
	"charge": ["charge_time", 0.1, 3.0, 99.0],
	"hits": ["bubble_hits", 0.5, 9.0, 40.0],
	"k_max": ["return_max", 0.5, 9.0, 3.0],
	"jump": ["ability_jump", 0.5, 9.0, 12.0],
	"width": ["ability_width", 0.5, 2.5, 9.0],
}
## what "how many" is called in each spell, and the most it can be. `extra` = more of the same at `extra_power`
const COUNTS := {
	"chain_lightning": ["n", 14], "snowball": ["carry", 20], "shove_it": ["carry", 20], "pocket_hole": ["most", 24],
	"fireball": ["extra", 4], "smite": ["extra", 4], "guardian_angel": ["extra", 2],
}
const RUNNING: Array[String] = ["mana_per_m", "mana_more", "slide_mana", "mana_s", "mana_w"] # what a spell costs while it goes on
const TIMED: Array[String] = ["lightning_sprint", "guardian_angel", "return_to_sender", "slip_n_slay"] # their `secs` is how long the spell lasts, not a status
const DELAYED: Array[String] = ["smite", "anvil", "toon_trouble"]

static var _tags: Dictionary[String, PackedStringArray] = {}

## Build on the main thread before opening any rooms. Unknown tags are computed
## locally, so neither a guest nor a developer action can mutate a shared cache.
static func prepare_tags() -> void:
	_tags.clear()
	for id: String in Data.t("spells"):
		_tags[id] = _make_tags(id)

# ---- one spell ----
static func tags(id: String) -> PackedStringArray:
	if id == "blip":
		return PackedStringArray(["blip"])
	if _tags.has(id):
		return (_tags[id] as PackedStringArray).duplicate() # callers may add to theirs
	return _make_tags(id)

static func _make_tags(id: String) -> PackedStringArray:
	var d: Dictionary = Data.row("spells", id)
	var out := PackedStringArray(["ability", str(d.get("school", "")), id])
	for t: String in d.get("tags", []):
		if not out.has(t):
			out.append(t)
	return out

static func _v(st: Stats, stat: String, base: float, tg: PackedStringArray) -> float:
	return st.value(stat, base, tg) if st != null else base

## The spell's row with this player's numbers in it. Use it for the text too.
static func numbers(st: Stats, id: String) -> Dictionary:
	var d: Dictionary = (Data.row("blip", "base") if id == "blip" else Data.row("spells", id)).duplicate()
	if d.is_empty() or st == null:
		return d
	var tg: PackedStringArray = tags(id)
	var with: Dictionary = d.get("with", {})
	for t: String in with: # what its glow-ups change: another behaviour, or other numbers
		if trick(st, id, t):
			d.merge(with[t], true)
	for f: String in NUMBERS:
		if d.has(f):
			var n: Array = NUMBERS[f]
			var base: float = float(d[f])
			var most: float = 26.0 if id == "blip" and f == "range" else float(n[3])
			d[f] = minf(clampf(st.value(n[0], base, tg), base * float(n[1]), base * float(n[2])), maxf(most, base))
	if d.has("slide_after") or (id == "fireball" and d.has("charge")):
		d["cd_from_end"] = true
	if d.has("charge"):
		d["charge"] = maxf(1.0, float(d["charge"]))
	if TIMED.has(id):
		d["secs"] = clampf(st.value("ability_secs", float(d["secs"]), tg), 0.5, float(d["secs"]) * 2.5)
	if DELAYED.has(id):
		d["delay"] = maxf(0.3, st.value("ability_delay", float(d["delay"]), tg))
	if COUNTS.has(id):
		var c: Array = COUNTS[id]
		d[c[0]] = clampi(int(st.value("ability_count", float(d.get(c[0], 0)), tg)), 0, int(c[1]))
		d["extra_power"] = clampf(st.value("extra_power", 0.0, tg), 0.0, 1.0)
	d["mana"] = float(d["mana"]) * cost_factor(st, id)
	for f: String in RUNNING:
		if d.has(f):
			d[f] = float(d[f]) * cost_factor(st, id)
	d["cd"] = cooldown(st, id)
	return d

## Does this player have that glow-up of the spell? The names are the keys of `with` in its row.
static func trick(st: Stats, id: String, name: String) -> bool:
	return st != null and st.value("spell_trick", 0.0, PackedStringArray([id + "." + name])) > 0.0

static func cost_factor(st: Stats, id: String, airborne: bool = false) -> float:
	if st == null:
		return 1.0
	var tg: PackedStringArray = tags(id)
	var k: float = st.value("mana_cost", 1.0, tg)
	if airborne:
		k *= st.value("air_mana_cost", 1.0, tg)
	return maxf(0.0, k)

## Mana to start this spell now. `free` = the FREE REFILLS power-up runs.
static func mana_cost(st: Stats, id: String, airborne: bool = false, free: bool = false) -> float:
	var d: Dictionary = Data.row("blip", "base") if id == "blip" else Data.row("spells", id)
	return 0.0 if free else float(d.get("mana", 0.0)) * cost_factor(st, id, airborne)

static func cooldown(st: Stats, id: String, field: String = "cd") -> float:
	var d: Dictionary = Data.row("blip", "base") if id == "blip" else Data.row("spells", id)
	var base: float = float(d.get(field, 0.0))
	return maxf(0.0, _v(st, "cooldown", base, tags(id))) if base > 0.0 else 0.0

static func cut_applies(what: String, id: String) -> bool:
	return what == id or what == "all" or (id != "blip" and (what == "spells" or str(Data.row("spells", id).get("school", "")) == what))

## Spare casts and the seconds until one is back.
static func charges(st: Stats, id: String) -> Dictionary:
	var tg: PackedStringArray = tags(id)
	var n: int = clampi(int(_v(st, "ability_charges", 0.0, tg)), 0, 2)
	# Both spare Blips add their recharge time. Recover one at a time.
	return {"n": n, "secs": maxf(1.0, _v(st, "charge_secs", 0.0, tg) / maxi(1, n))}

static func mana_max(st: Stats) -> float:
	return clampf(_v(st, "mana_max", float(Data.t("player").get("mana", 100.0)), []), 10.0, 200.0)

static func mana_regen(st: Stats) -> float:
	return clampf(_v(st, "mana_regen", float(Data.t("player").get("mana_regen", 7.0)), []), 0.0, 24.0)

static func knows(carried: Array, id: String) -> bool:
	return id != "" and carried.has(id)

## Schools of the spells somebody carries.
static func schools_in(carried: Array) -> Array[String]:
	var out: Array[String] = []
	for id: String in carried:
		var s: String = str(Data.row("spells", id).get("school", ""))
		if s != "" and not out.has(s):
			out.append(s)
	return out

## The twelve that are in the game, or all with the old ones.
static func all_spells(old: bool = false) -> Array[String]:
	var out: Array[String] = []
	for id: String in Data.t("spells"):
		if old or not Data.row("spells", id).get("off", false):
			out.append(id)
	return out

# ---- aiming ----
static func look(yaw: float, pitch: float) -> Vector3:
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))

## Eye used for a Blip: never lower than the hip or higher than a standing head, so crouching and bobbing do not matter.
static func blip_eye(feet: Vector3, eye_y: float) -> Vector3:
	return Vector3(feet.x, clampf(eye_y, feet.y + EYE_LOW, feet.y + EYE_HIGH), feet.z)

## Can a person stand exactly here? pos.y = the floor.
static func stands(grid: MapGrid, pos: Vector3) -> bool:
	if not pos.is_finite() or grid.node_at(pos) < 0 or grid.room_at(pos) == "" or grid.blocked(pos, RADIUS, HEIGHT, 0.3):
		return false
	return grid.is_sky(pos) or pos.y + HEIGHT < grid.ceil_at(pos)

## No solid column between two points, whatever their height: open sky does not make walls blippable.
static func _columns_free(grid: MapGrid, a: Vector3, b: Vector3) -> bool:
	var n: int = maxi(1, ceili(Vector2(b.x - a.x, b.z - a.z).length() / 0.1))
	var prev := a
	for i: int in n + 1:
		var p := a.lerp(b, float(i) / n)
		if grid.node_at(p) < 0:
			return false
		# An exact diagonal can touch a grid corner without sampling the rock
		# or closed wall on either side. Require one real crossing.
		if floori(prev.x * 0.5) != floori(p.x * 0.5) and floori(prev.z * 0.5) != floori(p.z * 0.5):
			if not _corner_free(grid, prev, p, Vector3(prev.x, p.y, p.z)) and not _corner_free(grid, prev, p, Vector3(p.x, p.y, prev.z)):
				return false
		prev = p
	return true

static func _corner_free(grid: MapGrid, a: Vector3, b: Vector3, middle: Vector3) -> bool:
	var m := grid.node_at(middle)
	if m < 0:
		return false
	for p: Vector3 in [a, b]:
		var edge: Array = grid.pair_edge.get(grid.node_at(p) * grid.node_count() + m, [])
		if not edge.is_empty() and (edge[0] == MapGrid.K_WALL or (edge[0] == MapGrid.K_DOOR and not grid.is_open(grid.block_ids[edge[1]]))):
			return false
	return true

static func _clear(grid: MapGrid, a: Vector3, b: Vector3) -> bool:
	var way: Vector3 = b - a
	var l: float = way.length()
	return l < 0.01 or grid.ray(a, way / l, l) >= l - 0.001

## Aiming just under an upper floor can put the climb probe on the other side
## of its glass. The paid starting room has no free ledges or drops. Both the
## preview and the server require the crossing to pass through a bought opening.
static func through_start_gate(grid: MapGrid, eye: Vector3, feet: Vector3) -> bool:
	if grid.spawn_node < 0 or grid.doors.is_empty():
		return true
	var start := grid.node_room(grid.spawn_node)
	# The camera on a tall prop can sample the floor above with STEP.
	var origin := eye - Vector3.UP * EYE_LOW
	if (grid.room_at(origin) == start) == (grid.room_at(feet) == start):
		return true
	var gated := false
	var way := feet - eye
	for d: Dictionary in grid.doors.values():
		if not d.thin or start not in [d.get("a"), d.get("b")]:
			continue
		gated = true
		if not grid.is_open(d.id):
			continue
		var normal: Vector3 = d.dir
		var speed := way.dot(normal)
		if absf(speed) < 0.001:
			continue
		var centre: Vector3 = d.pos
		var t := (centre - eye).dot(normal) / speed
		if t < 0.0 or t > 1.0:
			continue
		var delta := eye + way * t - centre
		var size: Vector3 = d.size
		if absf(delta.x) <= size.x * 0.5 + 0.01 and absf(delta.z) <= size.z * 0.5 + 0.01 and delta.y >= -0.5 and delta.y <= size.y + 0.5:
			return true
	return not gated

## No jump leads past a door nobody paid for: a Blip cuts corners inside what is open, and that is all it does.
static func may_cross(grid: MapGrid, eye: Vector3, feet: Vector3) -> bool:
	return through_start_gate(grid, eye, feet) and PaidArea.of(grid).allows(eye - Vector3.UP * EYE_LOW, feet)

## A place for the feet under (or a few steps next to) a point in the air. INF = none.
static func _land(grid: MapGrid, eye: Vector3, at: Vector3) -> Vector3:
	var cx: int = floori(at.x * 0.5)
	var cz: int = floori(at.z * 0.5)
	for ring: int in 4:
		for k: int in (1 if ring == 0 else 8):
			var p := Vector3(at.x + cos(k * PI / 4.0) * 0.2 * ring, at.y, at.z + sin(k * PI / 4.0) * 0.2 * ring)
			if floori(p.x * 0.5) != cx and floori(p.z * 0.5) != cz: # never slip diagonally between two walls
				continue
			if grid.node_at(p) < 0:
				continue
			var g: float = grid.ground_at(p, 0.4, 0.15)
			if g == -INF:
				continue
			var feet := Vector3(p.x, g, p.z)
			# An uphill sample can be just above the ray probe's step limit. Use the
			# same support the next movement tick would find from these feet.
			g = grid.ground_at(feet, 0.4, 0.15)
			feet.y = g
			if grid.floor_at(feet) > feet.y + 0.15 or not stands(grid, feet) or not _columns_free(grid, eye, p) or (ring > 0 and not _clear(grid, at, p)):
				continue # the last one: thin walls are thinner than the steps we try
			if g > p.y - 0.02 or _clear(grid, p, feet + Vector3(0.0, 0.02, 0.0)):
				return feet if may_cross(grid, eye, feet) else Vector3.INF
	return Vector3.INF

## Where a Blip along this look direction ends: {ok, pos, climb, hit}. Port of blinkTarget in ../client/powers.js, on every level of the map.
static func blip_target(grid: MapGrid, eye: Vector3, dir: Vector3, reach: float) -> Dictionary:
	var out: Dictionary = {"ok": false, "pos": Vector3.ZERO, "climb": false, "hit": eye}
	if not dir.is_finite() or dir.length_squared() < 0.5 or not eye.is_finite():
		return out
	dir = dir.normalized()
	var tube: Dictionary = SlidePath.blip(grid, eye, dir, reach) if not grid.slides.is_empty() else {}
	if not tube.is_empty():
		return tube
	var d: float = grid.ray(eye, dir, reach)
	var t: float = 0.0
	while t < d:
		if grid.node_at(eye + dir * t) < 0:
			d = t
			break
		t += 0.1
	var hit: Vector3 = eye + dir * d
	out["hit"] = hit
	var flat: float = Vector2(dir.x, dir.z).length()
	if d < reach and flat > 0.05: # the side of a ledge or a crate: climb it when the lip is close enough
		var up: float = float(Data.row("blip", "base").get("climb", 1.5))
		var into := Vector3(dir.x / flat, 0.0, dir.z / flat)
		var probe: Vector3 = hit + into * 0.03
		if grid.node_at(probe + Vector3.UP * up) >= 0:
			var top: float = grid.ground_at(probe + Vector3.UP * up, 0.05, 0.0)
			var below: float = grid.floor_at(eye + dir * maxf(0.0, d - 0.3))
			if top - below > 0.45 and top > hit.y and top - hit.y <= up and hit.y - below > 0.3:
				for f: float in [0.55, 0.8, 0.45, 0.3]:
					var on: Vector3 = _land(grid, eye, Vector3(hit.x, top + 0.1, hit.z) + into * f)
					if on.is_finite() and on.y > top - 0.4 and _clear(grid, Vector3(hit.x, top + 0.1, hit.z) - into * 0.1, on + Vector3.UP * 0.1):
						out["ok"] = true
						out["climb"] = true
						out["pos"] = on
						return out
	t = d - 0.05
	while t > 0.4:
		var on: Vector3 = _land(grid, eye, eye + dir * t + Vector3.UP * 0.12)
		if on.is_finite():
			out["ok"] = true
			out["pos"] = on
			return out
		t -= 0.15
	return out

## Would the sim accept a Blip from these feet to that spot? Somewhere above it must be in sight, or just over the lip in front.
static func blip_fair(grid: MapGrid, from: Vector3, to: Vector3, reach: float) -> bool:
	if from.distance_to(to) > reach + 1.8 or not stands(grid, to): # the ray starts at the eye, not at the feet
		return false
	var eye: Vector3 = from + Vector3.UP * 1.65
	if not may_cross(grid, eye, to):
		return false
	for h: float in [0.15, 0.9, 1.7]:
		var at: Vector3 = to + Vector3.UP * h
		if _clear(grid, eye, at) and _columns_free(grid, eye, at):
			return true
	for h: float in [0.15, 0.9, 1.7]: # a landing may be a few steps next to the point that was in sight
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var at: Vector3 = to + Vector3.UP * h + side * 0.45
			if _clear(grid, to + Vector3.UP * h, at) and _clear(grid, eye, at) and _columns_free(grid, eye, at):
				return true
	var way := Vector3(to.x - eye.x, 0.0, to.z - eye.z) # climbing: the lip hides the spot, but not the place 1 m in front of it
	var back: Vector3 = to - way.normalized() * 0.95 + Vector3.UP * 0.15
	return to.y > from.y + 0.45 and _clear(grid, eye, back) and _columns_free(grid, eye, to + Vector3.UP * 0.1)

## Where a spell that comes down from above or lies on the floor goes when you look there: {ok, pos}. pos = on a floor, in sight, at most `reach` away on the flat.
static func aim_spot(grid: MapGrid, eye: Vector3, dir: Vector3, reach: float) -> Dictionary:
	if not dir.is_finite() or dir.length_squared() < 0.5 or not eye.is_finite():
		return {"ok": false, "pos": eye}
	dir = dir.normalized()
	var flat: float = Vector2(dir.x, dir.z).length()
	var far: float = reach / flat if flat > 0.05 else 60.0
	var d: float = maxf(0.0, grid.ray(eye, dir, minf(far, 80.0)) - 0.3)
	while d >= 0.0:
		var p: Vector3 = eye + dir * d
		if grid.node_at(p) >= 0:
			p.y = grid.floor_at(p + Vector3.UP * 0.1, 0.3)
			return {"ok": true, "pos": p}
		d -= 0.3
	return {"ok": false, "pos": eye}

## The floor under a point that is in the open, or INF: used by everything that lies on the ground.
static func floor_under(grid: MapGrid, p: Vector3, most: float = 100.0) -> Vector3:
	if grid.node_at(p) < 0:
		return Vector3.INF
	var y: float = grid.floor_at(p, 0.3)
	return Vector3(p.x, y, p.z) if p.y - y <= most and p.y - y > -1.5 else Vector3.INF

## A line painted on the floor goes from a to b in one step (at most 1 m): same floor or a stair, nothing in between. INF = gap, ledge or wall.
static func paint_step(grid: MapGrid, a: Vector3, b: Vector3) -> Vector3:
	var p := Vector3(b.x, a.y + 0.6, b.z)
	if grid.node_at(p) < 0:
		return Vector3.INF
	p.y = grid.floor_at(p, 0.1)
	if absf(p.y - a.y) > 0.75 or not _clear(grid, a + Vector3.UP * 0.7, p + Vector3.UP * 0.7):
		return Vector3.INF
	return p

## Space over a spot, at most `most`. Open sky counts as all of it.
static func headroom(grid: MapGrid, at: Vector3, most: float = 10.0) -> float:
	return most if grid.is_sky(at) else clampf(grid.ceil_at(at) - at.y, 0.0, most)

## How high a pillar of light over a spot reaches: through bridges and balconies (floors up to 1 m thick), not through a closed ceiling.
static func pillar_top(grid: MapGrid, at: Vector3, height: float) -> float:
	var n: int = grid.node_at(at)
	if n < 0:
		return at.y + height
	var i: int = grid.span_cell[n]
	var last: int = grid.cell_first[i] + grid.cell_count[i] - 1
	while n < last and grid.span_floor[n + 1] - grid.span_ceil[n] <= 1.0:
		n += 1
	return minf(at.y + height, INF if grid.span_flags[n] & MapGrid.SPAN_SKY else grid.span_ceil[n])

# ---- altars ----
## `me` = the player's row, or {"price": p.prices()} on the sim.
static func price(base: float, G: Dictionary, me: Dictionary) -> int:
	return Rules.cost_for(base, G, me, "altar")

static func slots(st: Stats) -> int:
	return clampi(int(_v(st, "spell_slots", float(Data.t("economy").get("spell_slots", 2)), [])), 1, 3)

static func tree(school: String) -> Dictionary:
	return Data.row("blip", "tree") if school == "blip" else Data.row("schools", school).get("ups", {})

## What is still missing for an upgrade: {} = nothing, else {spell: id} or {up: id} or {count: how many more}. ui/hud/blip_page.gd shows the same.
static func missing(school: String, up: String, have: Dictionary) -> Dictionary:
	var n: Dictionary = (tree(school).get(up, {}) as Dictionary).get("needs", {})
	var ups: Array = have.get("ups", [])
	if n.has("spell") and not (have.get("spells", []) as Array).has(n["spell"]):
		return {"spell": n["spell"]}
	for o: String in n.get("ups", []):
		if not ups.has(o):
			return {"up": o}
	if ups.size() < int(n.get("count", 0)):
		return {"count": int(n["count"]) - ups.size()}
	return {}

## The school an id (spell or upgrade) belongs to, "" when unknown. Ids are unique over all trees.
static func school_of(id: String) -> String:
	if Data.t("spells").has(id):
		return str(Data.row("spells", id)["school"])
	if tree("blip").has(id):
		return "blip"
	for s: String in Data.t("schools"):
		if tree(s).has(id):
			return s
	return ""

## What standing at an altar or the tutor offers when nothing special is looked at: {key, vars, cost, ok}, the same shape as Rules.prompt.
static func altar_prompt(item: Dictionary, _G: Dictionary, _me: Dictionary, _most: int) -> Dictionary:
	if str(item.get("kind", "")) == "tutor":
		return {"key": "prompt_tutor", "vars": {"cost": 0}, "cost": 0, "ok": true}
	var row: Dictionary = Data.row("schools", str(item.get("school", "")))
	return {"key": "prompt_altar", "vars": {"name": str(row.get("name", "")), "desc": str(row.get("desc", "")), "cost": 0}, "cost": 0, "ok": true}

## Where a look meets the map's own water, INF = it does not, or something is in the way.
static func water_aim(grid: MapGrid, o: Vector3, d: Vector3, reach: float) -> Vector3:
	var best: float = reach
	if d.y > -0.01:
		return Vector3.INF
	for w: Dictionary in grid.waters:
		var t: float = (float(w["level"]) - o.y) / d.y
		if t > 0.0 and t < best and grid.water_at(o + d * t) == float(w["level"]):
			best = t
	return o + d * best if best < reach and grid.ray(o, d, best) > best - 0.05 else Vector3.INF
