class_name Sim
extends RefCounted
## The authoritative game: clock, players, zombies, module loop, outgoing messages. Port of ../server/game.js.
## Runs in its own thread at 20 Hz and talks to the world only through message() and take_outbox().
## Rules live in modules (sim/modules.gd); damage in sim/damage.gd; the `g` message in sim/world_state.gd.

const DevResult := preload("res://sim/dev_result.gd")
const MAX_PLAYERS := 8
const CELL_HASH := 4.0          # metres per bucket of the zombie hash
const STATE_EVERY := [1.0, 0.2]  # seconds between `g` messages when nothing / little changed

const ANY_TIME: Array[String] = ["ping", "chat", "emote", "join", "start", "restart", "lobby", "set", "ready", "kick", "host", "bot", "quit"]
const WHEN_DEAD: Array[String] = ["dev", "glow", "reroll"]

var now: float = 0.0
var dt: float = 0.05
var ticks: int = 0
var _run: int = 0               # position packets can outlive a run, even at the same spawn
var grid: MapGrid
var nav: Nav
var layout: Layout              # what is different about the map this run, null on hand made test grids
var layout_picks: Dictionary = {}   # forced choices, for tests and the dev panel
var diff: Difficulty            # core/difficulty.gd
var rng := RandomNumberGenerator.new()
var decoys: Array = []          # {pos, end, node} things zombies walk to instead of a player, see sim/zombies.gd add_decoy
var players: Dictionary[int, SimPlayer] = {}
var zombies: Dictionary[int, Zom] = {}
var G: Dictionary = {}          # world state as in server/game.js G. Plain data only, it is sent to the clients
var modules: Array[SimModule] = []

# settings of this game, chosen in the lobby
var map_id: String = "classic"
var difficulty: String = "normal"
var game_seed: int = 0          # 0 = a new one every game
var dev_mode: bool = false
var calm: bool = false          # do not mix a manual pause in spawns with a boss owning the clock
var hold_rounds: bool = false   # a boss fight or cutscene owns the pace: no spawning, no round end, no drops

# shortcuts to the core modules
var status: SimModule
var surfaces: SimModule

var outbox: Array = []          # [player id or 0 for all, player id left out or 0, message]
var fx_end: Dictionary = {}     # timed team power-ups: kind -> end time, G.fx holds the seconds left
var errors: int = 0
var hook_depth := 0
var unknown_actions: Dictionary = {}

## Per hook only the modules that override it: asking 25 modules that do nothing is what costs time.
var on_hit: Array[SimModule] = []
var on_lethal: Array[SimModule] = []
var on_hurt: Array[SimModule] = []
var on_event: Array[SimModule] = []
var can_target: Array[SimModule] = []
var on_kill: Array[SimModule] = []
var pending: Array[SimModule] = []
var before_message: Array[SimModule] = []
var on_message: Array[SimModule] = []
var tickers: Array[SimModule] = []

var _by_name: Dictionary = {}
var _timers: Array = []         # [at, callable]
var _pts: Dictionary = {}       # "pid|why" -> [pid, why, sum] merged per tick
var _zhits: Dictionary = {}     # zombie id -> [player id, damage, head]
var _hash: Dictionary[int, Array] = {}      # packed cell -> Array[Zom]
var _all: Array[Zom] = []
var _bodies_ok: bool = false
var _cached_round: int = -1
var _walker_hp: float
var _rh: float
var _income: float
var _dirty: int = 2             # 2 = send now, 1 = at most 5 per second, 0 = once a second
var _last_g: float = -9.0
var _active: Array[SimPlayer] = []
var _standing: Array[SimPlayer] = []
var _lists_ok: bool = false
var _next_z: int = 1
var _next_id: int = 1

# ---- life cycle ----
## opts: map, difficulty, seed, dev, grid (a ready MapGrid, for tests)
func setup(opts: Dictionary = {}, scripts: Array[GDScript] = []) -> Sim:
	map_id = str(opts.get("map", map_id))
	difficulty = str(opts.get("difficulty", difficulty))
	game_seed = int(opts.get("seed", 0))
	dev_mode = bool(opts.get("dev", false))
	rng.seed = game_seed if game_seed != 0 else int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_usec()
	load_world(opts.get("grid"))
	for script: GDScript in (SimModules.all() if scripts.is_empty() else scripts):
		if script == null or not script.can_instantiate():
			push_error("sim module does not compile, skipped")
			continue
		add_module(script.new(), script.resource_path.get_file().get_basename())
	reset("lobby")
	return self

func add_module(m: SimModule, key: String) -> void:
	m.sim = self
	modules.append(m)
	_by_name[key] = m
	# The method list includes the base class too. An override appears twice.
	var hooks: Dictionary = {"on_hit": on_hit, "on_lethal": on_lethal, "on_hurt": on_hurt,
		"on_event": on_event, "can_target": can_target, "tick": tickers, "on_kill": on_kill,
		"pending": pending, "before_message": before_message, "on_message": on_message}
	var seen: Dictionary = {}
	for row: Dictionary in m.get_script().get_script_method_list():
		var name: StringName = row["name"]
		if not hooks.has(name):
			continue
		if seen.has(name):
			(hooks[name] as Array).append(m)
			hooks.erase(name)
		seen[name] = true
	if key == "status":
		status = m
	elif key == "surfaces":
		surfaces = m
	m.setup()

## Breaks the reference circle sim <-> modules. Call when the game is thrown away.
func dispose() -> void:
	for m: SimModule in modules:
		m.dispose()
		m.sim = null
	modules.clear()
	for list: Array in [on_hit, on_lethal, on_hurt, on_event, can_target, tickers, on_kill, pending, before_message, on_message]:
		list.clear()
	_by_name.clear()
	_timers.clear()
	status = null
	surfaces = null
	zombies.clear()
	_all = []
	players.clear()
	_hash.clear()
	_active.clear()
	_standing.clear()

## Grid, nav and layout for map_id. A new roll of the layout needs a fresh grid.
func load_world(ready_grid: MapGrid = null) -> void:
	Trail.mark("sim: compile map %s" % map_id)
	layout = null
	grid = ready_grid
	if grid == null:
		grid = MapGrid.new()
		var map: Dictionary = Data.map(map_id)
		if not map.is_empty():
			layout = Layout.roll(map, game_seed if game_seed != 0 else rng.randi() % 1000000000, layout_picks)
			layout.apply(grid)
	nav = Nav.new()
	nav.setup(grid)

func load_difficulty() -> void:
	diff = Difficulty.make(difficulty)
	invalidate_curves()

## These two curves are used per hit in a blast. A live difficulty edit also invalidates them.
func invalidate_curves() -> void:
	_cached_round = -1

func _read_curves() -> void:
	_cached_round = int(G["round"])
	_walker_hp = diff.zombie_hp(maxi(1, _cached_round))
	_rh = _walker_hp * diff.effect_power(_cached_round)
	_income = diff.income(_cached_round)

func walker_hp() -> float:
	if _cached_round != int(G["round"]):
		_read_curves()
	return _walker_hp

## What spells and effects are measured in: a walker's health, less than that in the late rounds.
func rh() -> float:
	if _cached_round != int(G["round"]):
		_read_curves()
	return _rh

func income() -> float:
	if _cached_round != int(G["round"]):
		_read_curves()
	return _income

func reset(phase: String) -> void:
	Trail.mark("sim: reset for %s, map %s, seed %s" % [phase, map_id, game_seed])
	load_difficulty()
	zombies.clear()
	_all = []
	_hash.clear()
	_timers.clear()
	_pts.clear()
	_zhits.clear()
	hold_rounds = false
	calm = false
	fx_end = {}
	G = WorldState.fresh(self, phase)
	for id: int in players.keys():
		if not players[id].online:
			players.erase(id)
	_lists_ok = false
	for m: SimModule in modules:
		m.reset(phase)
	touch_state()

## Lobby, play again or a live layout change. Finish setup before taking the
## state, then send it ahead of this run's events so every client queues the
## spawn teleports for the new world, even when a game is already running.
func start() -> void:
	var pending := take_outbox()
	if game_seed != 0:
		rng.seed = game_seed
	load_world(null if not grid.map.has("test") else grid)
	reset("play")
	_run += 1
	G["run"] = _run
	for m: SimModule in modules:
		m.on_start()
	var events := take_outbox()
	outbox = pending
	send_state()
	outbox.append_array(events)

func step(d: float) -> void:
	dt = d
	_lists_ok = false
	if active().is_empty():
		for m: SimModule in modules:
			m.idle(d)
		return
	now += d
	ticks += 1
	if G["phase"] == "play":
		_run_timers()
		_run_fx()
		rehash()
		for m: SimModule in tickers:
			m.tick(d)
			if G["phase"] != "play":
				break
	_flush()

func _run_timers() -> void:
	var i: int = _timers.size() - 1
	while i >= 0:
		if i < _timers.size() and now >= _timers[i][0]:
			var fn: Callable = _timers[i][1]
			_timers.remove_at(i)
			if fn.is_valid():
				fn.call()
		i -= 1

func _run_fx() -> void:
	var fx: Dictionary = G["fx"]
	for kind: String in fx_end:
		var left: float = maxf(0.0, fx_end[kind] - now)
		if left <= 0.0 and float(fx.get(kind, 0.0)) > 0.0:
			touch_state()
		fx[kind] = left

func _flush() -> void:
	for b: Array in _pts.values():
		ev("pts", {"pid": b[0], "n": b[2], "why": b[1]})
	_pts.clear()
	for id: int in _zhits:
		if zombies.has(id):
			var h: Array = _zhits[id]
			ev("zhit", {"id": id, "by": h[0], "n": roundi(h[1]), "head": h[2]})
	_zhits.clear()
	if _dirty == 2 or now - _last_g > float(STATE_EVERY[_dirty]):
		send_state()
	if G["phase"] != "lobby":
		outbox.append([0, 0, Snapshot.build(self)])

# ---- messages ----
## Everything queued since the last call: [target id or 0, except id or 0, message].
func take_outbox() -> Array:
	var out: Array = outbox
	outbox = []
	return out

## Event for everybody. A duration belongs in `dur`, `t` is the envelope.
func ev(k: String, data: Dictionary = {}, except: SimPlayer = null) -> void:
	var m: Dictionary = data.duplicate(true)
	if m.has("t"):
		m["dur"] = m["t"]
	m["t"] = "e"
	m["k"] = k
	for mod: SimModule in on_event:
		mod.on_event(k, data)
	outbox.append([0, except.id if except != null else 0, m])

## Event for one player.
func ev_to(p: SimPlayer, k: String, data: Dictionary = {}) -> void:
	send_to(p, data.merged({"t": "e", "k": k}, true))

func send_to(p: SimPlayer, m: Dictionary) -> void:
	if p != null and p.online and not p.bot:
		outbox.append([p.id, 0, m])

## Short message on one screen. The client looks the key up in data/strings.
func toast(p: SimPlayer, key: String, vars: Dictionary = {}) -> void:
	if p == null or now < float(p.cds.get("toast", -1.0)):
		return
	p.cds["toast"] = now + 0.3
	ev_to(p, "toast", {"key": key, "vars": vars, "pid": p.id})

func toast_all(key: String, vars: Dictionary = {}) -> void:
	ev("toast", {"key": key, "vars": vars})

func touch_state(full: bool = true) -> void:
	_dirty = 2 if full else maxi(_dirty, 1)

func send_state() -> void:
	_dirty = 0
	_last_g = now
	outbox.append([0, 0, WorldState.build(self)])

func message(p: SimPlayer, m: Dictionary) -> void:
	if p == null or not p.online or not m.get("t") is String:
		return
	var kind: String = m["t"]
	if kind == "i" and m.has("run") and (not m["run"] is int or m["run"] != _run):
		return # stale input must not end loading protection or move the new body
	if kind == "dev" and m.get("panel") == true:
		DevResult.run(self, p, m)
		return
	if not ANY_TIME.has(kind):
		if G["phase"] != "play" or (kind == "dev" and not may_dev(p)) or (p.dead and not WHEN_DEAD.has(kind)):
			return
		if kind == "dev":
			_dev(p, m)
			return
		for mod: SimModule in before_message:
			if mod.before_message(p, m):
				return
	for mod: SimModule in on_message:
		if mod.on_message(p, m):
			return

## Direct sim tests can opt in. A network room always uses per-connection proof.
func may_dev(p: SimPlayer) -> bool:
	return dev_mode or p.verified

func _dev(p: SimPlayer, m: Dictionary) -> bool:
	for mod: SimModule in modules:
		if mod.dev(p, m):
			if m.get("cmd") != "inspect":
				G["tested"] = true
				touch_state() # Some grants send an intermediate state while equipping.
			return true
	return false

# ---- helpers for modules ----
func module(key: String) -> SimModule:
	return _by_name.get(key)

func later(seconds: float, fn: Callable) -> void:
	_timers.append([now + seconds, fn])

## Unique number for anything that needs an id of its own (drops, surfaces, clouds...).
func new_id() -> int:
	_next_id += 1
	return _next_id

func chance(share: float) -> bool:
	return rng.randf() < share

func pick(list: Array) -> Variant:
	return null if list.is_empty() else list[rng.randi() % list.size()]

## Key of a {key: weight} table.
func weighted(table: Dictionary) -> Variant:
	var sum: float = 0.0
	for k: Variant in table:
		sum += float(table[k])
	var t: float = rng.randf() * sum
	for k: Variant in table:
		t -= float(table[k])
		if t <= 0.0:
			return k
	return null if table.is_empty() else table.keys()[0]

## Rate limit as a leaking bucket, true = allowed.
func bucket(p: SimPlayer, key: String, rate: float, burst: float) -> bool:
	var b: Array = p.buckets.get_or_add(key, [burst, now])
	b[0] = minf(burst, b[0] + (now - b[1]) * rate)
	b[1] = now
	if b[0] < 1.0:
		return false
	b[0] -= 1.0
	return true

## A timed power-up for the whole team: insta, double, zoomies, time...
func start_fx(kind: String, seconds: float) -> void:
	fx_end[kind] = now + seconds
	G["fx"][kind] = seconds
	touch_state()

func fx_on(kind: String) -> bool:
	return float(G["fx"].get(kind, 0.0)) > 0.0

func points(p: SimPlayer, n: int, why: String, flat: bool = false) -> void:
	if p == null or n == 0:
		return
	if n > 0 and not flat and fx_on("double"):
		n *= 2
	p.points = maxi(0, p.points + n)
	var key: String = "%d|%s" % [p.id, why]
	if _pts.has(key):
		_pts[key][2] += n
	else:
		_pts[key] = [p.id, why, n]
	touch_state(false)

## `why` other than "spend": a price no effect may touch, so it uses up no discount either.
func pay(p: SimPlayer, n: int, why: String = "spend") -> void:
	if n != 0:
		points(p, -n, why, true)
		if n > 0 and module("tally") != null:
			module("tally").call("paid", p, n)

# ---- players ----
func active() -> Array[SimPlayer]:
	_refresh_lists()
	return _active

func standing() -> Array[SimPlayer]:
	_refresh_lists()
	return _standing

## Call when somebody goes down, dies, gets up, joins or leaves.
func touch_standing() -> void:
	_lists_ok = false
	touch_state()

func _refresh_lists() -> void:
	if _lists_ok:
		return
	_lists_ok = true
	_active = []
	_standing = []
	for p: SimPlayer in players.values():
		if p.online:
			_active.append(p)
			if not p.down and not p.dead:
				_standing.append(p)

func targetable(p: SimPlayer, z: Zom) -> bool:
	if p == null or not p.online or p.down or p.dead:
		return false
	for m: SimModule in can_target:
		if not m.can_target(p, z):
			return false
	return true

## Null when the game is full. A known token brings the old player back. The host closes an older connection of the same id.
func join(m: Dictionary) -> SimPlayer:
	return module("players").call("join", m)

func leave(p: SimPlayer, forget: bool = false) -> void:
	module("players").call("leave", p, forget)

func add_bot() -> SimPlayer:
	return module("bots").call("add_bot")

func damage_player(p: SimPlayer, amount: float, from: Vector3, tags: PackedStringArray = []) -> void:
	module("players").call("damage", p, amount, from, tags)

func get_up(p: SimPlayer, by: SimPlayer) -> void:
	module("players").call("get_up", p, by)

func teleport(p: SimPlayer, pos: Vector3, yaw: float = 0.0) -> void:
	module("players").call("teleport", p, pos, yaw)

func refresh_stats(p: SimPlayer) -> void:
	module("players").call("refresh_stats", p)

func give_weapon(p: SimPlayer, id: String, tier: int = -1, slot: int = -1) -> void:
	module("players").call("give_weapon", p, id, tier, slot)

# ---- zombies ----
## THE damage path. True = it died.
func hit(h: Hit) -> bool:
	return Damage.resolve(self, h)

func kill(z: Zom, p: SimPlayer, h: Hit) -> void:
	Damage.kill(self, z, p, h)

## Remembers a hit for the merged `zhit` event of this tick.
func note_hit(z: Zom, p: SimPlayer, dealt: float, head: bool) -> void:
	var b: Array = _zhits.get(z.id, Hit.NONE)
	if b.is_empty():
		_zhits[z.id] = [p.id, dealt, head]
		return
	b[0] = p.id
	b[1] += dealt
	b[2] = b[2] or head

## Throws a zombie. Big ones, heavy ones and those in a window stay.
func shove(z: Zom, dir: Vector3, speed: float, seconds: float = 0.3, stun: float = 0.0) -> void:
	if z.big or z.outside() or z.state == E.ZS.SPAWN:
		return
	z.climb = {}
	z.knock_v = Vector3(dir.x, 0.0, dir.z) * speed
	z.knock_t = seconds
	if stun > 0.0:
		z.stun_t = maxf(z.stun_t, now + stun)

func add_zombie(ty: String, pos: Vector3, rise: float = 1.5) -> Zom:
	var d: Dictionary = Data.row("zombies", ty)
	if d.is_empty():
		push_warning("no such zombie: " + ty)
		return null
	while zombies.has(_next_z): # 65535 ids is hours of play, long enough for clients to forget the old one
		_next_z = _next_z % 65535 + 1
	var r: int = maxi(1, int(G["round"]))
	var z := Zom.new()
	z.id = _next_z
	_next_z = _next_z % 65535 + 1
	z.ty = ty
	z.type_ix = E.ZTYPES.find(ty)
	z.pos = pos
	z.pos.y = grid.floor_at(pos)
	z.node = grid.node_at(z.pos)
	z.yaw = rng.randf() * 6.0
	z.max_hp = maxf(1.0, roundf(walker_hp() * float(d["hp"])))
	z.hp = z.max_hp
	z.speed = float(d["speed"]) * rng.randf_range(float(d.get("speed_min", 1.0)), float(d.get("speed_max", 1.0))) * diff.zombie_speed(r, ty)
	z.dmg = float(d["dmg"]) * diff.zombie_dmg(r)
	z.radius = float(d["radius"])
	z.height = float(d["height"])
	z.big = bool(d.get("big", false))
	z.heavy = bool(d.get("heavy", z.big))
	z.born = now
	z.seed = rng.randi() & 255
	z.rise_t = now + rise
	z.stuck_t = now + rise
	z.far_t = now + rise
	z.ok_pos = z.pos
	z.last_pos = z.pos
	zombies[z.id] = z
	_bodies_ok = false
	_hash_add(z)
	for m: SimModule in modules:
		m.on_spawn(z)
	return z

func spawn_one(ty: String) -> Zom:
	var m: SimModule = module("spawner")
	if m != null:
		return m.call("spawn_one", ty)
	return add_zombie(ty, player_spawn(0)["pos"])

## Takes a zombie out without a death (moved to another place, fell in a hole).
func remove_zombie(z: Zom) -> void:
	z.gone = true
	zombies.erase(z.id)
	_bodies_ok = false

## The reverse: the same zombie, somewhere else.
func put_back(z: Zom, pos: Vector3) -> void:
	z.gone = false
	z.pos = pos
	z.pos.y = grid.floor_at(pos)
	z.node = grid.node_at(z.pos)
	z.ok_pos = z.pos
	z.last_pos = z.pos
	z.atk = {}
	z.win = {}
	z.hop = {}
	z.climb = {}
	z.aim = {}
	z.knock_t = 0.0
	z.stuck_t = now
	z.far_t = now
	zombies[z.id] = z
	_bodies_ok = false
	_hash_add(z)

func drop_at(kind: String, pos: Vector3) -> void:
	var m: SimModule = module("drops")
	if m != null:
		m.call("drop_at", kind, pos)

## Read-only snapshot of membership. Replace it on change so a kill during a loop is safe.
func bodies() -> Array[Zom]:
	if not _bodies_ok:
		_all = zombies.values()
		_bodies_ok = true
	return _all

func rehash() -> void:
	_hash.clear()
	for z: Zom in bodies():
		_hash_add(z)

func _hash_add(z: Zom) -> void:
	var key: int = (floori(z.pos.x / CELL_HASH) + 512) * 4096 + floori(z.pos.z / CELL_HASH) + 512
	var list: Variant = _hash.get(key)
	if list == null:
		_hash[key] = [z]
	else:
		(list as Array).append(z)

## Broad phase shared with nearest-target searches. Keep traversal order for ties.
func near_lists(pos: Vector3, r: float) -> Array[Array]:
	var wide: float = r + 3.0 # biggest body plus what somebody can walk since the last rehash
	var x0: int = floori((pos.x - wide) / CELL_HASH)
	var x1: int = floori((pos.x + wide) / CELL_HASH)
	var z0: int = floori((pos.z - wide) / CELL_HASH)
	var z1: int = floori((pos.z + wide) / CELL_HASH)
	var lists: Array[Array] = []
	if (x1 - x0 + 1) * (z1 - z0 + 1) > _hash.size(): # one dense pack or a wide search: everybody, in their own order
		lists.append(bodies())
	else:
		for x: int in range(x0, x1 + 1):
			for y: int in range(z0, z1 + 1):
				var list: Variant = _hash.get((x + 512) * 4096 + y + 512)
				if list != null:
					lists.append(list)
	return lists

## Zombies whose body touches the sphere. Order is not sorted by distance.
## body_dist() is written out here: this is the hottest loop of the sim. tests/test_fx_near.gd compares the two.
func near(pos: Vector3, r: float) -> Array[Zom]:
	var out: Array[Zom] = []
	for list: Array in near_lists(pos, r):
		for z: Zom in list:
			var at: Vector3 = z.pos
			var dx: float = at.x - pos.x
			var dz: float = at.z - pos.z
			var reach: float = r + z.radius
			var flat: float = dx * dx + dz * dz
			if flat > reach * reach + 0.01 or z.gone: # surely too far, whatever the height
				continue
			var dy: float = clampf(pos.y, at.y, at.y + z.height) - pos.y
			if maxf(0.0, sqrt(flat + dy * dy) - z.radius) <= r:
				out.append(z)
	return out

## Distance from a point to the body (an upright cylinder), 0 inside.
static func body_dist(z: Zom, pos: Vector3) -> float:
	var dx: float = z.pos.x - pos.x
	var dz: float = z.pos.z - pos.z
	var dy: float = clampf(pos.y, z.pos.y, z.pos.y + z.height) - pos.y
	return maxf(0.0, sqrt(dx * dx + dz * dz + dy * dy) - z.radius)

## Nothing solid between a point and the chest.
func sees(from: Vector3, z: Zom) -> bool:
	var to: Vector3 = z.chest() - from
	var d: float = to.length()
	return d < 0.1 or grid.ray(from, to / d, d) >= d - 0.01

## {pos, yaw} where player number i starts.
func player_spawn(i: int) -> Dictionary:
	var list: Array = grid.spawns.get("players", [])
	var pos: Vector3 = list[i % list.size()] if not list.is_empty() else Vector3(1.0 + i % 4, 0.0, 1.0 + i / 4)
	pos.y = grid.floor_at(pos)
	return {"pos": pos, "yaw": float(grid.spawns.get("yaw", 0.0))}
