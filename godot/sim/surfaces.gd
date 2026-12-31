class_name Surfaces
extends SimModule
## Patches on the ground: making, asking, ending, and how many there may be. What happens when things meet: surface_react.gd. What a patch does
## to those who stand in it, holes and domes: surface_work.gd. Kinds in data/surfaces.json, meetings in data/reactions.json.
## Abilities only say add() or touch(); the tables do the rest.

const BODY := 0.3               # so far outside a patch a zombie still has a foot in it, at the most

var patches: Dictionary[int, SurfacePatch] = {}
var kinds: Dictionary = {}
var kind_ix: Dictionary[String, int] = {}
var limits: Dictionary = {}     # data/abilities.json patches
var meet: Dictionary = {}       # element -> kind -> [id, reaction]
var mix: Dictionary = {}        # new status -> old status -> [id, reaction]
var strikes: Dictionary = {}    # tag of a hit -> status -> [id, reaction]
var falling: Array = []         # zombies inside a hole: [out time, Zom, SurfacePatch]
var cost: Dictionary = {}       # node -> how much zombies dislike it
var cells: Dictionary[int, Array] = {}  # 2 m cell -> the patches in it that do something to zombies who stand there
var version: int = 0            # goes up when cost changes
var dose: Dictionary[int, float] = {}   # zombie and kind -> until when a second patch of that kind does nothing to it
var gifts: Dictionary[int, float] = {}  # player id -> damage factor of the patch under their feet
var next_gift: float = 0.0
var unit: float = 1.0           # walker health this round / 550, for one tick
var last_usec: int = 0          # what the last tick cost
var pools: Array[SurfacePatch] = []     # the map's own water, never sent to clients, see surface_pools.gd

func setup() -> void:
	_read()

func reset(_phase: String) -> void:
	_read()
	patches.clear()
	falling.clear()
	cost.clear()
	cells.clear()
	dose.clear()
	gifts.clear()
	next_gift = 0.0
	version += 1
	SurfacePools.read(self)

## The map's own patches lie there from the start and never end.
func on_start() -> void:
	for row: Dictionary in sim.grid.surfaces:
		var ttl: float = float(row.get("ttl", 0.0))
		var opts: Dictionary = {"r": float(row.get("r", 1.5)), "len": float(row.get("len", 0.0)), "yaw": float(row.get("yaw", 0.0)), "quiet": true, "fixed": ttl <= 0.0}
		if ttl > 0.0:
			opts["ttl"] = ttl
		add(str(row.get("kind", "")), row["pos"], opts)

func _read() -> void:
	kinds = Data.t("surfaces")
	limits = Data.row("abilities", "patches")
	kind_ix.clear()
	for k: String in kinds:
		kind_ix[k] = kind_ix.size()
	meet = {}
	mix = {}
	strikes = {}
	var by_when: Dictionary = {"surface": meet, "status": mix, "hit": strikes}
	var all: Dictionary = Data.t("reactions")
	for id: String in all:
		if all[id] is Dictionary and by_when.has(all[id].get("when", "")):
			((by_when[all[id]["when"]] as Dictionary).get_or_add(all[id]["a"], {}) as Dictionary)[all[id]["b"]] = [id, all[id]]

## Health of an ordinary walker this round: what all numbers without a gun behind them are measured in.
func rh() -> float:
	return sim.rh()

# ---- making patches ----
## opts: r, ttl, by, len, yaw, power, exit, fixed (the map's own, for ever), quiet (no reactions), raw (r and ttl are final, no upgrades on top), linked, tags, boss,
## y (true: keep the height of pos, it lies on a table), n + to (it sticks to a wall with this normal, from pos to `to`), gate, door: see surface_patch.gd,
## holes: most, wait, heavy, heavy_mul, pull, pull_v · domes: hits, follow, cast, spikes · ice: strip, slope · halo: save. Null = no such kind, no floor there, or it became part of what was there.
func add(kind: String, pos: Vector3, opts: Dictionary = {}) -> SurfacePatch:
	var d: Dictionary = kinds.get(kind, {})
	if d.is_empty() or not pos.is_finite():
		return null
	var by: SimPlayer = opts.get("by")
	var st: Stats = by.stats if by != null and not opts.get("raw", false) else null
	var s := SurfacePatch.new()
	s.kind = kind
	s.def = d
	s.by = by
	s.pos = pos
	if opts.has("n"):
		s.wall = true
		s.n = opts["n"]
		s.a = pos
		s.b = opts.get("to", pos)
		s.gate = opts.get("gate", [])
		s.door = str(opts.get("door", ""))
		s.pos = (s.a + s.b) * 0.5
	elif not opts.get("y", false):
		s.pos.y = sim.grid.floor_at(pos)
	s.r = clampf(float(opts.get("r", d["r"])) * (clampf(st.value("surface_radius", 1.0, [kind]), 0.5, 2.0) if st != null else 1.0), 0.2, float(limits["r_max"]))
	s.r0 = s.r
	s.len = clampf(float(opts.get("len", 0.0)), 0.0, 40.0)
	s.yaw = float(opts.get("yaw", 0.0))
	s.power = float(opts.get("power", 1.0))
	s.exit = opts.get("exit", Vector3.INF)
	s.linked = opts.get("linked", false)
	s.tags = opts.get("tags", PackedStringArray())
	s.boss = float(opts.get("boss", s.boss))
	s.most = int(opts.get("most", 0))
	s.wait = float(opts.get("wait", 0.0))
	s.heavy_too = opts.get("heavy", false)
	s.heavy_mul = float(opts.get("heavy_mul", 1.0))
	s.hits = int(opts.get("hits", 0))
	s.full_hits = s.hits
	s.follow = opts.get("follow")
	s.cast = opts.get("cast")
	s.pull = float(opts.get("pull", 0.0))
	s.pull_v = float(opts.get("pull_v", 0.0))
	s.save = opts.get("save", {})
	s.spikes = opts.get("spikes", false)
	s.slope = float(opts.get("slope", 0.0))
	if opts.has("strip"):
		s.strip = (opts["strip"] as Dictionary).merged({"wide": s.r * 2.0})
	s.ttl = float(opts.get("ttl", d["ttl"])) * (clampf(st.value("surface_time", 1.0, [kind]), 0.3, 3.0) if st != null else 1.0)
	if opts.get("fixed", false):
		s.home = kind
		s.ttl = INF
	s.end = sim.now + s.ttl
	_gifts(s)
	if not pools.is_empty() and s.home == "" and not s.wall and SurfacePools.changes(kind):
		var pool: SurfacePatch = SurfacePools.under(self, s.pos, 0.0)
		if pool != null and not SurfacePools.lay(self, s, pool, opts.get("quiet", false)):
			return null
	return place(s, opts.get("quiet", false))

## The last step of add(): a finished patch joins the others.
func place(s: SurfacePatch, quiet: bool) -> SurfacePatch:
	s.shape()
	if s.len <= 0.0 and not s.is_dome() and not s.wall:
		var old: SurfacePatch = _same(s)
		if old != null:
			old.end = maxf(old.end, s.end)
			old.power = maxf(old.power, s.power)
			old.ttl = old.end - sim.now
			tell(old, "add")
			return old
	if not quiet and SurfaceReact.laid(self, s):
		return null
	s.id = sim.new_id()
	if s.home == "":
		_trim(s.by, s.kind, int(s.def["per_player"]))
	patches[s.id] = s
	_ready_up(s)
	_mark(s)
	tell(s, "add")
	return s

## Whenever kind or owner changed: what the tick needs, looked up once.
func _ready_up(s: SurfacePatch) -> void:
	s.gives = float(s.def["players"].get("heal", 0.0)) + s.heal > 0.0 or s.damage > 1.0
	var zd: Dictionary = s.def["zombies"]
	s.ix = kind_ix[s.kind]
	s.dome = zd.has("repel")
	s.flat = not zd.is_empty() and not s.dome and not zd.has("swallow")
	s.hit_tags = PackedStringArray(s.def["zombies"].get("tags", [])) + PackedStringArray(["ability"])
	s.hit_tags.append_array(s.tags)
	s.lasts = []
	for st: Array in s.def["zombies"].get("statuses", []):
		var id: String = st[0]
		var rule: Dictionary = Data.row("statuses", id)
		var longer: float = s.by.stats.ask("status_time", 1.0, [id]) if s.by != null else 1.0
		var stronger: float = s.by.stats.ask("status_power", 1.0, [id]) if s.by != null else 1.0
		s.lasts.append([id, float(st[1]) * longer, float(st[2]) * stronger, float(rule["max"]) if rule["stack"] != "extend" else 0.0, float(st[1]), float(st[2])])

func tell(s: SurfacePatch, a: String) -> void:
	var row: Dictionary = s.row()
	row["a"] = a
	sim.ev("surf", row)

## Upgrades of the owner that help everybody on the patch.
func _gifts(s: SurfacePatch) -> void:
	s.speed = 0.0
	s.damage = 1.0
	s.reload = 1.0
	s.heal = 0.0
	s.revive = 0.0
	if s.by == null:
		return
	var st: Stats = s.by.stats
	var tg: PackedStringArray = [s.kind]
	s.speed = clampf(st.value("patch_speed", 0.0, tg), 0.0, 0.5)
	s.damage = clampf(st.value("patch_damage", 1.0, tg), 1.0, 1.5)
	s.reload = clampf(st.value("patch_reload", 1.0, tg), 0.5, 1.0)
	s.heal = clampf(st.value("patch_heal", 0.0, tg), 0.0, 20.0)
	if s.kind.begins_with("holy"):
		s.revive = maxf(0.0, st.value("halo_revive", 0.0, tg))

## Is this spot well inside a patch of that kind, whoever made it? Then it lasts at least `ttl` longer. Reactions ask before they lay more.
func refresh(kind: String, pos: Vector3, ttl: float) -> SurfacePatch:
	for o: SurfacePatch in patches.values():
		if o.kind == kind and o.home == "" and not o.wall and o.holds(pos, o.r * -0.2):
			if o.end < sim.now + ttl:
				o.end = sim.now + ttl
				o.ttl = ttl
				tell(o, "add")
			return o
	return null

func _same(s: SurfacePatch) -> SurfacePatch:
	if s.kind == "hole" or s.home != "":
		return null
	var share: float = float(limits["merge"])
	for o: SurfacePatch in patches.values():
		if o.kind == s.kind and o.by == s.by and o.home == "" and not o.wall and o.linked == s.linked and o.len <= 0.0 and absf(o.pos.y - s.pos.y) < 0.6 and o.pos.distance_to(s.pos) < o.r * share and o.r >= s.r * 0.8:
			return o
	return null

## Room for one more: first within your own share of this kind, then on the map, where whoever has the most gives one up.
func _trim(by: SimPlayer, kind: String, most: int) -> void:
	var mine: int = 0
	var all: int = 0
	var oldest: int = -1
	for id: int in patches: # insertion order = oldest first
		if patches[id].home != "":
			continue
		all += 1
		if patches[id].by == by and patches[id].kind == kind:
			mine += 1
			if oldest < 0:
				oldest = id
	if mine >= most:
		end(oldest)
	if all < int(limits["most"]):
		return
	var share: Dictionary = {}
	for s: SurfacePatch in patches.values():
		if not s.is_dome() and s.kind != "hole" and s.home == "":
			share[s.by] = int(share.get(s.by, 0)) + 1
	var who: SimPlayer = null
	var top: int = 0
	for q: Variant in share:
		if share[q] > top:
			top = share[q]
			who = q
	for id: int in patches:
		if patches[id].by == who and patches[id].home == "" and not patches[id].is_dome() and patches[id].kind != "hole":
			end(id)
			return

func end(id: int, how: String = "end") -> void:
	if not patches.has(id):
		return
	var s: SurfacePatch = patches[id]
	patches.erase(id)
	_unmark(s)
	sim.ev("surf", {"a": "end", "ids": [id], "how": how})
	if s.cast != null and sim.module("abilities") != null:
		sim.module("abilities").call("patch_over", s, how)

## The same patch becomes another kind. keeps = it still is what its owner made of it (a halo that burns, a charged bubble).
func morph(s: SurfacePatch, kind: String, grow: float = 1.0, ttl: float = 0.0, by: SimPlayer = null, keeps: bool = false) -> void:
	_unmark(s)
	s.kind = kind
	s.def = kinds[kind]
	s.r = minf(s.r * grow, maxf(s.r, minf(s.r0 * 2.0, float(limits["r_max"]))))
	s.ttl = ttl if ttl > 0.0 else maxf(0.2, s.end - sim.now)
	s.end = sim.now + s.ttl
	if by != null:
		s.by = by
	if not keeps:
		s.tags = PackedStringArray()
		s.power = 1.0
		_gifts(s)
	_ready_up(s)
	_mark(s)
	tell(s, "morph")

## Makes a painted line longer instead of laying another patch. False = it is long enough, or the line turns or climbs here.
func stretch(s: SurfacePatch, to: Vector3) -> bool:
	if s.wall or not patches.has(s.id) or absf(to.y - s.pos.y) > 0.12:
		return false
	var way := Vector3(to.x - s.a.x, 0.0, to.z - s.a.z)
	var l: float = way.length()
	if l > float(limits["line_max"]) or l <= s.len:
		return false
	if s.len > 0.0 and absf((s.b - s.a).normalized().cross(way / l).y) * s.len > 0.2:
		return false
	var tip: Vector3 = s.b
	s.pos = Vector3((s.a.x + to.x) * 0.5, s.pos.y, (s.a.z + to.z) * 0.5)
	s.len = l
	s.yaw = atan2(-way.x, -way.z)
	s.end = sim.now + s.ttl
	s.shape()
	_mark(s, tip)
	tell(s, "add")
	return true

## The same for a line on a wall: it goes on as long as it is straight and the wall is flat. gate = the doorway found at the new end.
func climb(s: SurfacePatch, to: Vector3, n: Vector3, gate: Array) -> bool:
	if not s.wall or not patches.has(s.id) or n.dot(s.n) < 0.98 or absf((to - s.a).dot(s.n)) > 0.06:
		return false
	var way: Vector3 = to - s.a
	var l: float = way.length()
	if l > float(limits["line_max"]) or l <= s.len:
		return false
	if s.len > 0.05 and (s.b - s.a).normalized().cross(way / l).length() * s.len > 0.2:
		return false
	_unmark(s)
	s.b = to
	if s.gate.is_empty():
		s.gate = gate
	s.end = sim.now + s.ttl
	s.shape()
	_mark(s)
	tell(s, "add")
	return true

# ---- asking ----
func at(pos: Vector3) -> Array[SurfacePatch]:
	var out: Array[SurfacePatch] = []
	for s: SurfacePatch in patches.values():
		if s.holds(pos):
			out.append(s)
	if not pools.is_empty():
		var pool: SurfacePatch = SurfacePools.bathing(self, pos)
		if pool != null:
			out.append(pool)
	return out

func kind_at(pos: Vector3, kind: String) -> SurfacePatch:
	for s: SurfacePatch in patches.values():
		if s.kind == kind and s.holds(pos):
			return s
	return SurfacePools.bathing(self, pos) if kind == "water" and not pools.is_empty() else null

## The dome somebody stands in, null = none.
func dome_at(pos: Vector3) -> SurfacePatch:
	for s: SurfacePatch in patches.values():
		if s.is_dome() and s.covers(pos):
			return s
	return null

## Extra path cost of a nav node, 0 = nothing to be afraid of. Zombies "will not willingly cross" fire.
func avoid_cost(node: int) -> float:
	return cost.get(node, 0.0)

## Is there anything to avoid at all?
func avoiding() -> bool:
	return not cost.is_empty()

## Enters a patch in the cells it touches (2 m, one nav node each): in `cells` for the zombies that walk there, in `cost` for those who plan a way.
## from = only the end of a line that has grown since then.
func _mark(s: SurfacePatch, from: Vector3 = Vector3.INF) -> void:
	var fears: float = float(s.def.get("avoid", 0.0))
	if s.wall:
		_mark_wall(s, fears)
		return
	if fears <= 0.0 and not s.flat:
		return
	var a: Vector3 = from if from.is_finite() else s.a
	var way := Vector2(s.b.x - a.x, s.b.z - a.z)
	var l2: float = way.length_squared()
	var rim: float = s.r + BODY
	var size: float = MapGrid.CELL
	for x: int in range(floori((minf(a.x, s.b.x) - rim) / size), floori((maxf(a.x, s.b.x) + rim) / size) + 1):
		for z: int in range(floori((minf(a.z, s.b.z) - rim) / size), floori((maxf(a.z, s.b.z) + rim) / size) + 1):
			var t: float = clampf(((x + 0.5) * size - a.x) * way.x + ((z + 0.5) * size - a.z) * way.y, 0.0, l2) / l2 if l2 > 0.0 else 0.0
			var c := Vector2(a.x + way.x * t, a.z + way.y * t)
			# a cell owns its low edges, not its high ones: a fire that ends exactly on a border counts on one side only
			var q := Vector2(clampf(c.x, x * size, (x + 1) * size - 0.1), clampf(c.y, z * size, (z + 1) * size - 0.1))
			var d: float = c.distance_to(q)
			if d > rim:
				continue
			var key: int = x * 4096 + z
			if s.flat and not s.cells.has(key):
				s.cells.append(key)
				(cells.get_or_add(key, []) as Array).append(s)
			if fears > 0.0 and d <= s.r + 0.05: # zombies cut corners, so they plan around every cell the fire touches
				var n: int = sim.grid.node_at(Vector3(q.x + 0.01, s.pos.y + 0.2, q.y + 0.01))
				if n >= 0 and not s.nodes.has(n):
					s.nodes.append(n)
					cost[n] = float(cost.get(n, 0.0)) + fears
	version += 1

## A burning wall is known where somebody could brush it; a burning frame in the whole doorway, and only that one is worth a way around.
func _mark_wall(s: SurfacePatch, fears: float) -> void:
	var size: float = MapGrid.CELL
	var lines: Array = []
	var low: float = minf(s.a.y, s.b.y)
	if low - s.r - sim.grid.floor_at(s.pos + s.n * 0.3) < SurfacePatch.TALL + 0.7: # nobody reaches it up there, unless on a ladder or a jump away
		lines.append([s.a + s.n * 0.2, s.b + s.n * 0.2, s.r + 0.15 + BODY])
	if not s.gate.is_empty():
		lines.append([s.gate[0], s.gate[1], SurfacePatch.GATE + BODY])
	for l: Array in lines:
		var a: Vector3 = l[0]
		var b: Vector3 = l[1]
		var rim: float = l[2]
		for x: int in range(floori((minf(a.x, b.x) - rim) / size), floori((maxf(a.x, b.x) + rim) / size) + 1):
			for z: int in range(floori((minf(a.z, b.z) - rim) / size), floori((maxf(a.z, b.z) + rim) / size) + 1):
				var key: int = x * 4096 + z
				if not s.cells.has(key):
					s.cells.append(key)
					(cells.get_or_add(key, []) as Array).append(s)
	if fears > 0.0 and not s.gate.is_empty():
		var a: Vector3 = s.gate[0]
		var b: Vector3 = s.gate[1]
		var steps: int = maxi(1, ceili(a.distance_to(b) / 0.5))
		for i: int in range(1, steps * 2, 2): # not the feet of the frame themselves: they stand in the wall
			var n: int = sim.grid.node_at(a.lerp(b, float(i) / (steps * 2)) + Vector3.UP * 0.2)
			if n >= 0 and not s.nodes.has(n):
				s.nodes.append(n)
				cost[n] = float(cost.get(n, 0.0)) + fears
	version += 1

func _unmark(s: SurfacePatch) -> void:
	for key: int in s.cells:
		var list: Array = cells[key]
		list.erase(s)
		if list.is_empty():
			cells.erase(key)
	s.cells = []
	if s.nodes.is_empty():
		return
	for n: int in s.nodes:
		cost[n] = float(cost.get(n, 0.0)) - float(s.def["avoid"])
		if cost[n] <= 0.01:
			cost.erase(n)
	s.nodes = []
	version += 1

## A ball rolls: the dome stands somewhere else now.
func move(s: SurfacePatch, to: Vector3) -> void:
	var before: int = sim.grid.node_at(s.pos)
	s.pos = to
	s.shape()
	if not s.nodes.is_empty() and sim.grid.node_at(to) != before:
		_unmark(s)
		_mark(s)

# ---- meetings, see surface_react.gd ----
## Something of this element happens here: fire, ice, water, shock, holy, wind, toon. Returns the ids of the reactions it set off.
func touch(pos: Vector3, r: float, element: String, by: SimPlayer = null) -> Array[String]:
	if element == "fire" and sim.module("ice_walls") != null:
		sim.module("ice_walls").call("heat", pos, r, by)
	return SurfaceReact.touch(self, pos, r, element, by)

## Tells everybody and pays the finisher and the owners. Other modules call it for their own reactions (hamster balls).
func announce(id: String, pos: Vector3, r: float, by: SimPlayer, rx: Dictionary = {}, owners: Array = []) -> void:
	SurfaceReact.announce(self, id, pos, r, by, rx, owners)

## A status lands on a zombie that has another one. True = both are used up.
func react_status(z: Zom, id: String, _power: float, by: SimPlayer) -> bool:
	return SurfaceReact.statuses(self, z, id, by)

func on_hit(h: Hit) -> void:
	if h.p != null and not h.linked and gifts.has(h.p.id) and not (h.z.big and h.tags.has("ability")):
		h.amount *= gifts[h.p.id]

func on_hurt(h: Hit, _dealt: float) -> void:
	SurfaceReact.struck(self, h, false)

func on_kill(_z: Zom, _p: SimPlayer, h: Hit) -> void:
	SurfaceReact.struck(self, h, true)

# ---- every tick ----
func tick(_dt: float) -> void:
	var t0: int = Time.get_ticks_usec()
	SurfaceWork.rain(self)
	if not pools.is_empty():
		SurfacePools.soak(self)
	if not patches.is_empty():
		SurfaceWork.run(self)
	elif not gifts.is_empty():
		gifts.clear()
	last_usec = Time.get_ticks_usec() - t0

func on_round_start(_n: int) -> void:
	dose.clear()

## Zombies in a hole are not on the map, but they still belong to the round.
func pending() -> int:
	return falling.size()

func join_events(_p: SimPlayer) -> Array:
	var out: Array = []
	for s: SurfacePatch in patches.values():
		var row: Dictionary = s.row()
		row["ttl"] = s.end - sim.now if is_finite(s.end) else -1.0
		out.append(row.merged({"k": "surf", "a": "add"}))
	return out

func dev(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "surf":
		return false
	m["placed"] = add(str(m.get("kind", "ice")), p.pos + Vector3(-sin(p.yaw), 0.0, -cos(p.yaw)) * 4.0, {"r": float(m.get("r", 2.5)), "by": p}) != null
	return true
