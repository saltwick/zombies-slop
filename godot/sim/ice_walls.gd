class_name IceWalls
extends SimModule
## Ice Wall: solid blocks that rise out of the ground, lift whoever stands there and break one by one. Where they stand and how a grid learns that they
## are solid: core/ice_wall_rules.gd, the same on every client. Path finding: a way through costs as much as a detour of `avoid` cells
## (world/nav.gd set_walls), so zombies go round when that is shorter and otherwise come up to it and hit it. Numbers: data/spells.json, data/abilities.json.

class Block:
	var i: int
	var row: Dictionary           # {i, pos, w, h, y}
	var hp: float
	var prim: int
	var told: int = 8             # eighths of its health the clients know about
	var hot_t: float = 0.0        # fire does nothing to it before this

class Wall:
	var id: int
	var c: SpellCast
	var yaw: float
	var thick: float
	var full: float               # health of a block
	var born: float
	var end: float
	var rising: bool = true
	var falling: bool = false
	var blocks: Array[Block] = []
	var prims: PackedInt32Array
	var riders: Array = []        # [zombie, block, side it leaves on]
	var grid: MapGrid

var walls: Array[Wall] = []
var _of: Dictionary[int, Array] = {}   # prim -> [wall, block]
var _stale: bool = false      # the brains do not know the latest yet
var _cost_t: float = 0.0
var _fire_t: float = 0.0

func _cfg() -> Dictionary:
	return Data.row("abilities", "ice_wall")

func reset(_phase: String) -> void:
	for w: Wall in walls:
		if w.grid == sim.grid:
			sim.grid.free_prims(w.prims)
	var had: bool = not walls.is_empty()
	walls.clear()
	_of.clear()
	_stale = false
	if had and sim.nav != null:
		sim.nav.set_walls([], 0.0)

# ---- casting, called by sim/abilities_ice.gd ----
func check(c: SpellCast) -> String:
	var magic: Abilities = sim.module("abilities")
	if not c.linked:
		c.at = magic.spot(c, c.n("range"))
	if not c.at.is_finite():
		return "aim"
	var yaw: float = wrapf(atan2(-c.flat().x, -c.flat().z) + (PI * 0.5 if c.turn else 0.0), -PI, PI)
	var heads: Array = []
	for p: SimPlayer in sim.active():
		if not p.dead:
			heads.append(p.pos)
	c.row["yaw"] = yaw
	c.row["row"] = IceWallRules.fit(sim.grid, c.at, yaw, c.n("len"), c.n("height"), c.n("width"), int(c.n("blocks")), heads)
	return "" if not (c.row["row"] as Array).is_empty() else "aim"

func raise(m: Abilities, c: SpellCast) -> void:
	for old: Wall in walls.duplicate():
		if old.c.p == c.p and not old.falling:
			_all(old, "end")
	var w := Wall.new()
	w.id = c.id
	w.c = c
	w.yaw = c.n("yaw")
	w.thick = c.n("width")
	w.full = c.n("hp")
	w.born = sim.now
	w.end = sim.now + c.n("ttl")
	w.grid = sim.grid
	var rows: Array = c.row["row"]
	w.prims = IceWallRules.put(sim.grid, w.yaw, w.thick, rows)
	for k: int in rows.size():
		var b := Block.new()
		b.row = rows[k]
		b.i = int(b.row["i"])
		b.hp = w.full
		b.prim = w.prims[k]
		w.blocks.append(b)
		_of[b.prim] = [w, b]
	walls.append(w)
	_take_along(w)
	sim.ev("wall", _row(w).merged({"a": "add"}))
	SpellKit.touch(m, c, c.at, 1.5)
	var run := Stand.new(m, c)
	run.wall = w
	m.start(run)
	_stale = true

## What everybody has to know about it.
func _row(w: Wall) -> Dictionary:
	var list: Array = []
	for b: Block in w.blocks:
		list.append(b.row.merged({"hp": snappedf(b.hp / w.full, 0.01)}, true))
	return {"id": w.id, "pid": w.c.p.id, "yaw": w.yaw, "rise": w.c.n("rise"), "ttl": w.c.n("ttl"), "thick": w.thick, "spikes": w.c.row.has("shard_k"), "blocks": list}

func join_events(_p: SimPlayer) -> Array:
	var list: Array = []
	for w: Wall in walls:
		if not w.falling:
			list.append(_row(w).merged({"age": snappedf(sim.now - w.born, 0.01)}))
	return [] if list.is_empty() else [{"k": "wall", "a": "list", "list": list}]

## The cast stays known while the wall stands: a second press may topple it.
class Stand extends SpellRun:
	var wall: Wall

	func _walls() -> IceWalls:
		return m.sim.module("ice_walls") as IceWalls

	func tick(_dt: float) -> bool:
		return _walls().walls.has(wall) and not wall.falling

	func press(_msg: Dictionary) -> bool:
		if not c.row.has("fall_k") or wall.falling or wall.rising:
			return false
		_walls().topple(wall)
		return true

	func stop(_why: String) -> void:
		m.runs.append(self) # it stands without its owner

# ---- those who stand where it rises ----
func _take_along(w: Wall) -> void:
	var n: Vector3 = IceWallRules.normal(w.yaw)
	for b: Block in w.blocks:
		for z: Zom in sim.near((b.row["pos"] as Vector3) + Vector3.UP * 0.8, float(b.row["w"]) * 0.5 + w.thick):
			if z.heavy or z.gone or z.outside() or z.state == E.ZS.SPAWN or not z.climb.is_empty() or absf(z.pos.y - (b.row["pos"] as Vector3).y) > 1.0 or not _over(w, b, z.pos, 0.1):
				continue
			z.climb = {"lift": w.id}
			z.atk = {}
			z.knock_t = 0.0
			var side: float = signf((w.c.p.pos - z.pos).dot(n))
			w.riders.append([z, b, -n * (side if side != 0.0 else 1.0)]) # off on the far side, away from whoever built it

func _over(w: Wall, b: Block, p: Vector3, r: float = 0.0) -> bool:
	return IceWallRules.inside(b.row["pos"], w.yaw, float(b.row["w"]), w.thick, p, r)

func _rise(w: Wall) -> void:
	var age: float = sim.now - w.born
	var secs: float = w.c.n("rise")
	for b: Block in w.blocks:
		var k: float = IceWallRules.risen(b.i, age, secs)
		IceWallRules.lift(sim.grid, b.prim, b.row, k)
		for p: SimPlayer in sim.standing(): # real players lift themselves, see client/abilities/ice_block.gd
			if p.bot and _over(w, b, p.pos, 0.3):
				p.pos.y = maxf(p.pos.y, _top(b, k))
	w.rising = age < secs
	for r: Array in w.riders:
		var z: Zom = r[0]
		if z.gone or z.climb.get("lift") != w.id:
			continue
		if w.rising and w.blocks.has(r[1]):
			z.pos.y = maxf(z.pos.y, _top(r[1], IceWallRules.risen((r[1] as Block).i, age, secs)))
			z.stuck_t = sim.now
		else:
			_throw_off(w, z, r[2])
	if not w.rising:
		w.riders.clear()

static func _top(b: Block, k: float) -> float:
	return (b.row["pos"] as Vector3).y + float(b.row["h"]) * k

func _throw_off(w: Wall, z: Zom, dir: Vector3) -> void:
	z.climb = {}
	var high: float = z.pos.y
	var rad: float = minf(z.radius, 0.45)
	for way: Vector3 in [dir, -dir]:
		var foot := Vector3(z.pos.x, sim.grid.floor_at(Vector3(z.pos.x, high - 0.3, z.pos.z)), z.pos.z)
		for step: float in [0.0, 0.4]:
			var at: Vector3 = foot + way * (w.thick + rad + 0.1 + step)
			at.y = sim.grid.floor_at(at + Vector3.UP * 0.3)
			if sim.grid.node_at(at) < 0 or absf(at.y - foot.y) > 1.5 or sim.grid.blocked(at, rad, 1.8):
				continue
			z.node = sim.grid.node_at(at)
			z.ok_pos = at
			z.pos = Vector3(at.x, maxf(at.y, high), at.z)
			z.stun_t = maxf(z.stun_t, sim.now + 0.5)
			sim.shove(z, way, 3.0, 0.2)
			return
	z.pos = sim.grid.free_spot(z.pos, rad)
	z.node = sim.grid.node_at(z.pos)

# ---- every tick ----
func tick(_dt: float) -> void:
	if _stale and sim.now >= _cost_t:
		_stale = false
		_cost_t = sim.now + 0.4 # every change makes all brains look for their way again
		var list: Array = []
		for w: Wall in walls:
			if not w.falling:
				for b: Block in w.blocks:
					list.append([b.row["pos"], w.yaw, float(b.row["w"]) + 0.3, w.thick + 0.2, 2.5])
		sim.nav.set_walls(list, float(_cfg()["avoid"]))
	if walls.is_empty():
		return
	var hot: bool = sim.now >= _fire_t
	if hot:
		_fire_t = sim.now + 0.5
	for w: Wall in walls.duplicate():
		if w.falling:
			continue
		if w.rising:
			_rise(w)
		if sim.now >= w.end:
			_all(w, "end")
			continue
		if hot:
			_burn(w)
		_siege(w)

## Those who want through or up, and the big ones who do not even notice.
func _siege(w: Wall) -> void:
	var cf: Dictionary = _cfg()
	var brains: Dictionary = (sim.module("zombies") as ZombiesModule).brains
	var mid := Vector3.ZERO
	for b: Block in w.blocks:
		mid += b.row["pos"] as Vector3
	mid /= maxi(1, w.blocks.size())
	for z: Zom in sim.near(mid + Vector3.UP, w.c.n("len") * 0.5 + 2.0):
		if z.outside() or z.state == E.ZS.SPAWN or z.held or z.tiny or z.speed <= 0.0 or not z.climb.is_empty() or z.stun_t > sim.now:
			continue
		var b: Block = null
		var near: float = z.radius * 0.9 + 0.35 if z.big else minf(z.radius, 0.9) + 0.45
		for q: Block in w.blocks:
			var foot: Vector3 = q.row["pos"]
			var d: float = IceWallRules.gap(foot, w.yaw, float(q.row["w"]), w.thick, z.pos)
			if d < near and absf(z.pos.y - foot.y) < 2.0:
				near = d
				b = q
		if b == null:
			continue
		if z.big:
			_break(w, b, "smash")
			continue
		if not z.atk.is_empty() or sim.now < float(z.data.get("ice_t", 0.0)):
			continue
		var brain: AiBrain = brains.get(z.id)
		if brain == null or not _wants(w, b, z, brain):
			continue
		var wait: float = brain.windup
		z.data["ice_t"] = sim.now + maxf(float(cf["rate"]), wait + 0.3)
		z.atk = {"at": sim.now + wait, "end": sim.now + wait + 0.25, "spit": false, "done": true} # looks like a swing, the ice gets it
		z.stuck_t = sim.now
		brain.near_t = sim.now
		sim.later(wait, func() -> void:
			if not z.gone and not z.held and w.blocks.has(b) and not w.falling:
				if w.c.row.has("shard_chill"):
					sim.status.call("add", z, "chilled", w.c.n("shard_chill"), 1.0, w.c.p, true)
				_hurt(w, b, float(cf["heavy" if z.heavy else "swing"])))

## Is this block between it and the place it goes to, or does its victim stand on top?
func _wants(w: Wall, b: Block, z: Zom, brain: AiBrain) -> bool:
	if z.tgt != null and z.tgt.pos.y > (b.row["pos"] as Vector3).y + 0.8:
		for q: Block in w.blocks:
			if _over(w, q, z.tgt.pos, 0.45):
				return true
	return brain.has_spot and IceWallRules.crosses(b.row["pos"], w.yaw, float(b.row["w"]) + 0.6, w.thick, z.pos, brain.spot)

# ---- breaking ----
func _hurt(w: Wall, b: Block, n: float, how: String = "hit") -> void:
	if n <= 0.0 or not w.blocks.has(b):
		return
	b.hp -= n
	if b.hp <= 0.001:
		_break(w, b, how)
		return
	var step: int = ceili(b.hp / w.full * 8.0)
	if step < b.told:
		b.told = step
		sim.ev("wall", {"a": "hit", "id": w.id, "i": b.i, "share": snappedf(b.hp / w.full, 0.01)})

func _break(w: Wall, b: Block, how: String) -> void:
	w.blocks.erase(b)
	_of.erase(b.prim)
	IceWallRules.gone(sim.grid, b.prim)
	_stale = true
	var foot: Vector3 = b.row["pos"]
	sim.ev("wall", {"a": "break", "id": w.id, "i": b.i, "how": how})
	if w.c.row.has("shard_k") and how != "fall":
		var r: float = w.c.n("shard_r")
		sim.ev("wall", {"a": "shards", "id": w.id, "i": b.i, "pos": foot, "r": r})
		SpellKit.blast(sim.module("abilities"), w.c, foot + Vector3.UP * 0.9, r, w.c.n("shard_k"), {"statuses": [["chilled", w.c.n("shard_chill"), 1.0]]})
	if w.blocks.is_empty():
		_over_with(w)

func _all(w: Wall, how: String) -> void:
	for b: Block in w.blocks.duplicate():
		_break(w, b, how)
	_over_with(w)

func _over_with(w: Wall) -> void:
	if not walls.has(w):
		return
	walls.erase(w)
	for r: Array in w.riders:
		if not (r[0] as Zom).gone and (r[0] as Zom).climb.get("lift") == w.id:
			(r[0] as Zom).climb = {}
	if w.grid == sim.grid:
		sim.grid.free_prims(w.prims)
	w.prims.clear()

## Unhinged: the whole wall tips over, away from whoever built it, onto what is behind it.
func topple(w: Wall) -> void:
	var n: Vector3 = IceWallRules.normal(w.yaw)
	var mid := Vector3.ZERO
	var high: float = 0.0
	for b: Block in w.blocks:
		mid += b.row["pos"] as Vector3
		high = maxf(high, float(b.row["h"]))
		_of.erase(b.prim)
	mid /= w.blocks.size()
	var dir: Vector3 = n if (w.c.p.pos - mid).dot(n) < 0.0 else -n
	w.falling = true
	_stale = true
	sim.grid.free_prims(w.prims)
	w.prims.clear()
	var secs: float = w.c.n("fall_secs")
	sim.ev("wall", {"a": "fall", "id": w.id, "dir": dir, "secs": secs, "len": high})
	sim.later(secs, func() -> void:
		if not walls.has(w):
			return
		var hit: Dictionary = {}
		for b: Block in w.blocks:
			var foot: Vector3 = b.row["pos"]
			var h: float = float(b.row["h"])
			for z: Zom in sim.near(foot + dir * h * 0.5 + Vector3.UP * 0.7, h * 0.5 + float(b.row["w"])):
				if hit.has(z) or not SpellKit.fair(z) or absf(z.pos.y - foot.y) > 1.8 or not IceWallRules.inside(foot + dir * h * 0.5, w.yaw, float(b.row["w"]), h + w.thick, z.pos, minf(z.radius, 0.6)):
					continue
				hit[z] = true
				SpellKit.strike(sim.module("abilities"), w.c, z, w.c.n("fall_k"), {"dir": dir, "boss": w.c.n("fall_boss"), "how": "crush"})
		for b: Block in w.blocks.duplicate():
			_break(w, b, "fall"))

# ---- bullets, blasts, knives ----
## The block a line meets first, [] = none.
func _struck(from: Vector3, dir: Vector3, far: float) -> Array:
	var d: float = sim.grid.ray(from, dir, far)
	return _of.get(sim.grid._hit_prim, []) if d < far else []

## Does the ice stand between two points? For what flies there and has no ray of its own.
func between(from: Vector3, to: Vector3) -> bool:
	if walls.is_empty():
		return false
	var way: Vector3 = to - from
	return not _struck(from, way.normalized(), way.length()).is_empty()

func before_message(p: SimPlayer, m: Dictionary) -> bool:
	if walls.is_empty():
		return false
	match str(m["t"]):
		"fire":
			_shot(p, m)
		"melee", "blade":
			var got: Array = _struck(SpellKit.eye(p), Hooks.aim(p), 2.2)
			if not got.is_empty() and sim.bucket(p, "ice_knife", 3.0, 3.0):
				_hurt(got[0], got[1], float(_cfg()["knife"]))
	return false # everybody else still wants to hear it

## Bullets stop at the ice in the client's own grid. What they do to it is worked out here from where they went.
func _shot(p: SimPlayer, m: Dictionary) -> void:
	var gun: Dictionary = p.owned(str(m.get("w", "")), sim.now)
	if gun.is_empty() or not SpellKit.ok(m.get("o")) or not (m.get("d") is Array or m.get("d") is PackedVector3Array) or (m["o"] as Vector3).distance_to(p.pos) > 5.0:
		return
	if not sim.bucket(p, "ice_shot", 30.0, 40.0):
		return
	var def: Dictionary = Guns.def(gun["id"])
	if str(def.get("kind", "")) != "hitscan":
		return # what explodes says so itself
	var cf: Dictionary = _cfg()
	var one: float = clampf(Damage.full(p, gun, float(def.get("dmg", 0.0)), Guns.tags(gun)) / maxf(1.0, sim.rh()) * float(cf["shot"]), 0.05, float(cf["shot_max"]))
	var n: int = 0
	for d: Variant in m["d"]:
		n += 1
		if n > 12 or not SpellKit.ok(d) or (d as Vector3).length_squared() < 0.2:
			continue
		var got: Array = _struck(m["o"], (d as Vector3).normalized(), float(def.get("range", 60.0)))
		if not got.is_empty():
			_hurt(got[0], got[1], one)

func on_event(k: String, data: Dictionary) -> void:
	if walls.is_empty() or k != "boom" or not SpellKit.ok(data.get("pos")):
		return
	_around(data["pos"], float(data.get("r", 2.0)) * 0.7, float(_cfg()["boom"]), "hit")

func _around(pos: Vector3, r: float, n: float, how: String, by: SimPlayer = null) -> void:
	for w: Wall in walls.duplicate():
		if w.falling:
			continue
		for b: Block in w.blocks.duplicate():
			var foot: Vector3 = b.row["pos"]
			if pos.y > foot.y + float(b.row["h"]) + r or pos.y < foot.y - r or IceWallRules.gap(foot, w.yaw, float(b.row["w"]), w.thick, pos) > r:
				continue
			if how != "melt":
				_hurt(w, b, n)
			elif sim.now >= b.hot_t:
				b.hot_t = sim.now + 0.3
				_melt(w, b, n, by)

# ---- fire ----
## Something of the element fire happened here: sim/surfaces.gd touch().
func heat(pos: Vector3, r: float, by: SimPlayer) -> void:
	if not walls.is_empty():
		_around(pos, r + 0.2, float(_cfg()["touch"]) * (1.0 if r > 1.5 else 0.4), "melt", by)

func _burn(w: Wall) -> void:
	for s: SurfacePatch in (sim.surfaces.get("patches") as Dictionary).values():
		if s.kind != "fire" and s.kind != "holy_fire":
			continue
		for b: Block in w.blocks.duplicate():
			var foot: Vector3 = b.row["pos"]
			var at: Vector3 = Geometry3D.get_closest_point_to_segment(foot, s.a, s.b) if s.len > 0.01 else s.pos
			if at.y < foot.y + float(b.row["h"]) and at.y > foot.y - 1.2 and IceWallRules.gap(foot, w.yaw, float(b.row["w"]), w.thick, at) <= s.r + 0.25:
				_melt(w, b, float(_cfg()["fire"]), s.by)

func _melt(w: Wall, b: Block, n: float, by: SimPlayer) -> void:
	_hurt(w, b, n, "melt")
	if w.blocks.has(b):
		return
	var foot: Vector3 = b.row["pos"]
	sim.surfaces.call("add", "water", foot, {"r": 1.1, "ttl": 9.0, "by": w.c.p, "quiet": true})
	sim.surfaces.call("add", "steam", foot, {"r": 1.4, "ttl": 4.0, "by": w.c.p, "quiet": true})
	if by != null:
		sim.surfaces.call("announce", "ice_on_fire", foot, 1.2, by, Data.row("reactions", "ice_on_fire"), [w.c.p] if w.c.p != by else [])
