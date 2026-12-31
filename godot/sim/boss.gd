class_name BossModule
extends SimModule
## THE ROTFATHER, flow of the fight: three stages with a bar each, hearts that shield him, damage soak, company, the end.
## Port of ../server/boss.js; his attacks are in boss_moves.gd. Every attack is announced by a `boss` event
## {a, id, ...} whose `wait` is the warning time. Positions are Vector3 `pos`, directions `dir`. See docs/CONTRACT.md "Additions 5".

const BODY: PackedStringArray = ["zombie", "boss"]

var boss: Zom = null
var stage: int = 1
var fed: bool = false         # hearts of this stage are used up
var dying: bool = false
var inv_t: float = 0.0        # cannot be hurt before
var moves := BossMoves.new()
var middle: Vector3
var half := Vector2(20.0, 20.0)   # half size of the arena

var _c: Dictionary
var _z: ZombiesModule
var _add_t: float
var _ammo_t: float
var _told: Dictionary[int, float] = {}     # player id -> when its bullets were last reported as useless
var _soak: Dictionary[int, Vector2] = {}   # player id -> (window start, damage counted in it)
var _hearts: int = 0
var _pose: String = ""
var _pose_at := 0.0
var _pose_end := 0.0
var _party_end := 0.0

func dispose() -> void:
	moves = null # BossMoves holds its owner

func setup() -> void:
	_c = Data.t("boss")
	_z = sim.module("zombies") as ZombiesModule
	_z.register("boss", self)
	moves.setup(self, _c)

func reset(_phase: String) -> void:
	boss = null
	dying = false
	_pose_end = 0.0
	_party_end = 0.0
	moves.clear()
	_soak.clear()
	_told.clear()

func up() -> bool:
	return boss != null and not boss.gone

func say(a: String, more: Dictionary = {}) -> void:
	more["a"] = a
	more["id"] = boss.id if boss != null else 0
	if a in ["rise", "stage", "die", "shieldoff", "slamwall"]:
		_pose = a
		_pose_at = sim.now
		_pose_end = sim.now + float(more["dur"])
	sim.ev("boss", more)

func join_events(_p: SimPlayer) -> Array:
	if not up():
		return [{"k": "win", "dur": _party_end - sim.now}] if _party_end > sim.now else []
	var out: Array = []
	if _pose_end > sim.now:
		out.append({"a": _pose, "n": stage, "dur": _pose_end - sim.now, "age": sim.now - _pose_at})
	moves.resume(out)
	for e: Dictionary in out:
		e.merge({"k": "boss", "id": boss.id, "resume": true})
	return out

func at(key: String) -> float: # a per stage number
	return float(_c[key][stage - 1])

func scale() -> float:
	return float(sim.diff.call("zombie_dmg", maxi(1, int(sim.G["round"]))))

func raging() -> bool:
	return sim.G["boss"] is Dictionary and bool(sim.G["boss"].get("rage", false))

# ---- start ----
func start_fight() -> void:
	if up():
		return
	var at_: Vector3 = sim.grid.spawns.get("boss", Vector3.INF)
	if not at_.is_finite():
		push_error("this map has no boss spawn")
		return
	sim.hold_rounds = true
	for id: String in ["cards", "wonder"]: # nothing somebody left lying about comes along
		if sim.module(id) != null:
			sim.module(id).call("end_all")
	(sim.module("quest") as QuestModule).set_step(5)
	for z: Zom in sim.zombies.values():
		sim.remove_zombie(z)
	var rounds: SimModule = sim.module("rounds")
	if rounds != null and rounds.get("queue") != null:
		rounds.get("queue").clear()
	var llama: LlamaModule = sim.module("llama") as LlamaModule
	if llama != null:
		llama.reset("play")
	var portal := sim.module("portal") as PortalModule
	portal.trip = false
	sim.G["portal"]["inside"] = 0.0
	sim.G["left"] = 0
	sim.G["inter"] = 0.0
	sim.G["special"] = null
	sim.G["drops"] = []
	_measure()
	var ps: Array[SimPlayer] = sim.active()
	var i: int = 0
	for p: SimPlayer in ps:
		if not p.dead:
			portal.go_down(p, i, "arena")
			p.safe_t = sim.now + 3.0
			i += 1
	var hp: float = float(sim.diff.call("boss_hp", maxi(1, int(sim.G["round"])), maxi(1, ps.size())))
	stage = 1
	fed = false
	dying = false
	_hearts = 0
	_soak.clear()
	moves.clear()
	boss = sim.add_zombie("boss", at_, float(_c["rise"]))
	boss.hp = hp
	boss.max_hp = hp
	boss.speed = at("speed")
	inv_t = sim.now + 5.0
	moves.next = sim.now + float(_c["first"])
	sim.G["boss"] = {"name": str(Data.row("zombies", "boss").get("name", "BOSS")), "hp": roundi(hp), "max": roundi(hp), "stage": 1, "stages": int(_c["stages"]), "inv": true, "hearts": 0, "dark": at("dark"), "rage": false}
	_add_t = sim.now + float(_c["adds"]["first"])
	_ammo_t = sim.now + 50.0
	say("rise", {"dur": float(_c["intro"])})
	revive_dead()
	sim.touch_state()

## Middle and size of the arena, from its floor.
func _measure() -> void:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var room: String = sim.grid.room_at(sim.grid.spawns["boss"])
	for n: int in sim.grid.node_count():
		if sim.grid.node_room(n) == room:
			var c: Vector3 = sim.grid.node_center(n)
			lo = lo.min(c)
			hi = hi.max(c)
	middle = (lo + hi) * 0.5
	middle.y = sim.grid.floor_at(middle)
	half = Vector2(hi.x - lo.x, hi.z - lo.z) * 0.5 + Vector2.ONE

func revive_dead() -> void:
	var i: int = 0
	for p: SimPlayer in sim.active():
		if p.dead:
			p.dead = false
			p.down = false
			p.hp = p.max_hp
			p.safe_t = sim.now + 3.0
			sim.touch_standing()
			sim.module("players").call("respawn_spot", p, i)
			sim.ev("respawn", {"pid": p.id, "pos": p.pos})
		i += 1

# ---- damage in: nobody melts him, however silly the gun. Past a fair share per second only a sliver counts ----
func on_hit(h: Hit) -> void:
	if h.z != boss or boss == null:
		return
	if boss.state == E.ZS.SPAWN or dying or shielded():
		h.amount = 0.0
		if h.p != null and _hearts > 0 and sim.now - _told.get(h.p.id, -9.0) > 0.5: # no damage, no zhit: the client has to hear of it
			_told[h.p.id] = sim.now
			say("blocked", {"by": h.p.id})
		return
	var conf: Dictionary = _c["soak"]
	var who: int = h.p.id if h.p != null else 0
	var fair: float = boss.max_hp / maxf(1.0, sim.active().size()) / float(conf["fair"])
	var w: Vector2 = _soak.get(who, Vector2(-9.0, 0.0))
	if sim.now - w.x > 1.0:
		w = Vector2(sim.now, 0.0)
	var full: float = minf(h.amount, maxf(0.0, fair - w.y))
	w.y += full
	_soak[who] = w
	h.amount = (full + (h.amount - full) * float(conf["over"])) * (float(conf["stunned"]) if boss.stun_t > sim.now else 1.0)

func shielded() -> bool:
	return _hearts > 0 or sim.now < inv_t

func on_hurt(h: Hit, _dealt: float) -> void:
	if h.z == boss:
		_bar()

func _bar() -> void:
	if boss != null and sim.G["boss"] is Dictionary:
		sim.G["boss"]["hp"] = maxi(0, roundi(boss.hp))
		sim.touch_state(false)

## A bar is empty. True = he is not dead yet.
func on_lethal(h: Hit) -> bool:
	if h.z != boss or boss == null:
		return false
	if dying:
		boss.hp = 1.0
		return true
	moves.clear()
	if stage < int(_c["stages"]):
		_stage(stage + 1)
		return true
	dying = true
	boss.hp = 1.0
	boss.stun_t = 0.0
	var g: Dictionary = sim.G["boss"]
	g["hp"] = 0
	g["inv"] = true
	g["rage"] = false
	say("die", {"dur": float(_c["die"])})
	_sweep_company()
	for p: SimPlayer in sim.active():
		p.safe_t = sim.now + 8.0
	sim.touch_state()
	var him: Zom = boss
	sim.later(float(_c["die"]), func() -> void:
		if boss == him and not him.gone:
			sim.kill(him, null, Hit.make(him, null, 0.0, [], "gun")))
	return true

func _sweep_company() -> void:
	for z: Zom in sim.zombies.values():
		if z != boss and not z.gone:
			var h: Hit = Hit.make(z, null, 0.0, [], "nuke")
			h.quiet = true
			sim.kill(z, null, h)

func _stage(n: int) -> void:
	var dur: float = float(_c["change"])
	stage = n
	fed = false
	boss.hp = boss.max_hp
	boss.speed = at("speed")
	boss.stun_t = 0.0
	inv_t = sim.now + dur
	moves.next = sim.now + dur + 0.8
	moves.busy(dur)
	(sim.G["boss"] as Dictionary).merge({"hp": roundi(boss.max_hp), "stage": n, "inv": true, "dark": at("dark"), "rage": false}, true)
	say("stage", {"n": n, "dur": dur})
	_sweep_company()
	revive_dead()
	sim.drop_at("maxammo", middle)
	_ammo_t = sim.now + float(_c["ammo_every"])
	_add_t = sim.now + dur + 2.0
	sim.touch_state()

func _grow_hearts() -> void:
	var n: int = int(at("hearts")) + (1 if sim.active().size() > int(_c["hearts_big_team"]) else 0)
	var a0: float = sim.rng.randf() * TAU
	var ring: float = float(_c["heart_ring"])
	fed = true
	for i: int in n:
		for k: int in 20:
			var a: float = a0 + TAU * i / n + k * 0.13
			var pos := Vector3(middle.x + sin(a) * half.x * ring, middle.y, middle.z + cos(a) * half.y * ring)
			if sim.grid.blocked(pos, 1.1):
				continue
			var h: Zom = sim.add_zombie("heart", pos, 1.0)
			h.max_hp = roundf(boss.max_hp * float(_c["heart_hp"]))
			h.hp = h.max_hp
			h.speed = 0.0
			break
	_hearts = hearts_left()
	sim.G["boss"]["inv"] = true
	sim.G["boss"]["hearts"] = _hearts
	sim.touch_state()
	say("hearts", {"n": _hearts})

func hearts_left() -> int:
	var n: int = 0
	for z: Zom in sim.zombies.values():
		if z.ty == "heart" and not z.gone:
			n += 1
	return n

# ---- once per tick ----
func tick(dt: float) -> void:
	if not up() or not (sim.G["boss"] is Dictionary):
		return
	var now: float = sim.now
	var g: Dictionary = sim.G["boss"]
	if dying:
		boss.state = E.ZS.STUN
		boss.pos = boss.pos.lerp(Vector3(middle.x, boss.pos.y, middle.z), minf(1.0, dt * 0.3))
		return
	var left: int = hearts_left()
	if left != _hearts:
		_hearts = left
		g["hearts"] = left
		sim.touch_state()
		if left == 0:
			moves.clear()
			boss.stun_t = now + 4.0
			moves.next = now + 4.6
			say("shieldoff", {"dur": 4.0})
			sim.drop_at(str(sim.pick(["insta", "double", "zoomies", "maxammo"])), sim.grid.free_spot(boss.pos + Vector3(5.0, 0.0, 0.0), 0.5))
	if shielded() != bool(g["inv"]):
		g["inv"] = shielded()
		sim.touch_state()
	if not fed and now >= inv_t and boss.hp <= boss.max_hp * at("hearts_at"):
		_grow_hearts()
	if stage == int(_c["stages"]) and not g["rage"] and not shielded() and boss.hp < boss.max_hp * float(_c["rage_at"]):
		g["rage"] = true
		boss.speed = float(_c["rage_speed"])
		sim.touch_state()
		say("rage")
	if now > _ammo_t:
		_ammo_t = now + float(_c["ammo_every"])
		var ps: Array[SimPlayer] = sim.standing()
		sim.drop_at("maxammo", ps[sim.rng.randi() % ps.size()].pos if not ps.is_empty() else middle)
	_company(now)
	moves.tick(dt)

func _company(now: float) -> void:
	var a: Dictionary = _c["adds"]
	var n: int = sim.active().size()
	if now <= _add_t or now <= inv_t or sim.zombies.size() >= int(a["cap"]) + n * int(a["cap_player"]) + stage * int(a["cap_stage"]):
		return
	_add_t = now + maxf(float(a["min"]), float(a["every"][stage - 1]) - n * float(a["per_player"]))
	helper(str(sim.weighted(a["mix"][stage - 1])), float(a["hp"]))

## One of his lads, weaker than outside.
func helper(ty: String, share: float) -> Zom:
	if sim.calm:
		return null
	var z: Zom = sim.spawn_one(ty)
	if z != null:
		z.max_hp = maxf(1.0, roundf(z.max_hp * share))
		z.hp = z.max_hp
	return z

## Asked by zombies.gd before he walks or swings. True = busy.
func brain(z: Zom, _b: AiBrain, t: SimPlayer, d: float, dt: float) -> bool:
	if z != boss:
		return false
	if dying:
		z.state = E.ZS.STUN
		return true
	return moves.think(z, t, d, dt)

# ---- the end ----
func on_kill(z: Zom, _p: SimPlayer, _h: Hit) -> void:
	if z == boss and boss != null:
		_won()

func _won() -> void:
	boss = null
	dying = false
	moves.clear()
	sim.G["boss"] = null
	_sweep_company()
	sim.hold_rounds = false
	var win: Dictionary = (sim.module("quest") as QuestModule).story["win"]
	_party_end = sim.now + 9.0
	sim.ev("win", {"dur": 9.0})
	(sim.module("quest") as QuestModule).set_step(6)
	revive_dead()
	var offers: SimModule = sim.module("offers")
	for p: SimPlayer in sim.active():
		if p.down:
			sim.get_up(p, null)
		p.perks.assign(Data.t("perks").keys() if not Data.t("perks").is_empty() else p.perks)
		sim.refresh_stats(p)
		p.hp = p.max_hp
		sim.points(p, int(win["points"]), "win", true)
		p.safe_t = sim.now + float(win["safe"])
		if offers != null:
			offers.call("offer", p, str(win["gift"]), float(win["gift_secs"]))
	sim.later(float(win["stay"]), func() -> void: (sim.module("portal") as PortalModule).everybody_up())
	sim.G["inter"] = float(win["inter"])
	sim.G["portal"]["cd"] = float(Data.t("quest")["trip"]["cooldown_win"])
	sim.touch_state()

## Dev panel: 5 fight, 6 win, 50..52 jump to stage 1..3, 53 kill the hearts, 54 empty the last bar.
func dev_jump(_p: SimPlayer, n: int) -> void:
	if not up():
		start_fight()
	if n == 5 or not up():
		return
	boss.state = E.ZS.CHASE
	boss.rise_t = 0.0
	inv_t = 0.0
	match n:
		6: sim.kill(boss, null, Hit.make(boss, null, 0.0, [], "gun"))
		50, 51, 52:
			moves.clear()
			_stage(n - 49)
		53:
			for z: Zom in sim.zombies.values():
				if z.ty == "heart":
					sim.kill(z, null, Hit.make(z, null, 0.0, [], "gun"))
		54:
			stage = int(_c["stages"])
			on_lethal(Hit.make(boss, null, 0.0, [], "gun"))

func dev(_p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "bossmove":
		return false
	moves.force = str(m.get("w", "wave"))
	return true
