extends SimModule
## Who is in the game and in what state: join, leave, reconnect, input, health, going down, reviving, death, weapons in the hands.

const KEEP := 180.0             # a player who lost the connection is kept this long (game time)
const EMPTY := 20.0             # everybody gone this long: back to a fresh lobby
const EMOTES: Array[String] = ["honk", "wave", "dance", "point"]
const CLIENT_FLAGS := 2048 | 1024 | 512 | 4 | 8 | 32 | 64 | 128   # SLIDE BLOCK ICE SPRINT ADS RELOAD AIR EMOTE

var next_id: int = 1
var empty_t: float = 0.0
var host_id: int = 0
var host_gone: float = 0.0
var _clean: RegEx = RegEx.create_from_string("[\\p{C}<>&\"'`\\\\\\[\\]]")
var _space: RegEx = RegEx.create_from_string("\\s+")

const LOADING := 45.0            # seconds a slow computer gets

var _solo: bool = false          # only one player in the game: _base_hp()

func reset(_phase: String) -> void:
	_solo = sim.active().size() == 1
	for p: SimPlayer in sim.players.values():
		fresh_stats(p)

func on_start() -> void:
	var i: int = 0
	for p: SimPlayer in sim.active():
		to_spawn(p, i)
		p.load_t = sim.now + LOADING if p.loads else 0.0
		sim.ev("ammo", {"pid": p.id, "slot": "all"})
		i += 1

func fresh_stats(p: SimPlayer) -> void:
	p.points = int(Data.row("economy", "points")["start"])
	p.kills = 0
	p.heads = 0
	p.downs = 0
	p.revives = 0
	p.down = false
	p.dead = false
	p.bleed = 0.0
	p.rev = 0.0
	p.reviving = -1
	p.perks = []
	p.glow = []
	p.schools = {}
	Loadout.clear(p)
	p.bananas = 0
	p.weapons = [Guns.fresh("pistol")]
	p.cur = 0
	p.lately = []
	p.recent = {}
	p.knife = "bowie"
	p.gloves = "plain"
	p.kout = false
	p.flags = 0
	p.hurt_t = -99.0
	p.safe_t = 0.0
	p.tp_t = 0.0
	p.god = false
	p.buckets = {}
	p.cds = {}
	p.mem = {}
	p.buffs = {}
	p.stats.clear_buffs()
	p.wstats = {}
	p.mana = 0.0
	p.hidden_t = 0.0
	p.was_flags = 0
	p.max_hp = 0.0
	refresh_stats(p)
	p.hp = p.max_hp

# ---- coming and going ----
func join(m: Dictionary) -> SimPlayer:
	var token: String = str(m.get("token", "")).left(64)
	var p: SimPlayer = null
	if token != "":
		for q: SimPlayer in sim.players.values():
			if q.token == token and not q.bot:
				p = q
	if (p == null or not p.online) and sim.active().size() >= Sim.MAX_PLAYERS:
		return null
	if p == null and sim.active().is_empty() and sim.G["phase"] != "lobby":
		sim.players.clear()
		sim.reset("lobby")
	var back: bool = p != null
	if p == null:
		p = _new_player()
	p.online = true
	p.loads = m.get("loads", false) == true
	p.gone_at = 0.0
	empty_t = 0.0
	p.name = unique_name(clean(m.get("name", ""), 16), p)
	p.color = free_color(m.get("color", 0), p)
	if sim.players.get(host_id) == null:
		host_id = p.id
	sim.touch_standing()
	sim.send_to(p, {"t": "welcome", "id": p.id, "token": p.token})
	if sim.G["phase"] == "play":
		_join_running(p, back)
	sim.send_state()
	if sim.G["phase"] == "play":
		# The following effects can refer to a player or a boss before the first 20 Hz update.
		sim.ev_to(p, "roster", Snapshot.build(sim))
	sim.ev("join", {"pid": p.id, "name": p.name})
	for mod: SimModule in sim.modules:
		mod.on_join(p, back)
		for e: Dictionary in mod.join_events(p):
			sim.send_to(p, e.merged({"t": "e"}, true))
	return p

func _new_player(bot: bool = false) -> SimPlayer:
	var p := SimPlayer.new()
	p.id = next_id
	next_id += 1
	p.bot = bot
	p.token = Crypto.new().generate_random_bytes(16).hex_encode() # the only secret, so not from the game's seed
	sim.players[p.id] = p
	p.pos = sim.player_spawn(0)["pos"]
	p.node = sim.grid.node_at(p.pos)
	fresh_stats(p)
	return p

## On the way in: the client is still building the map and its player cannot do a thing.
func can_target(p: SimPlayer, _z: Zom) -> bool:
	return p.load_t <= sim.now

## Nobody has the game on screen yet: the round waits.
func all_loading() -> bool:
	var any: bool = false
	for p: SimPlayer in sim.active():
		if p.load_t > sim.now:
			any = true
		elif not p.bot:
			return false
	return any

func _join_running(p: SimPlayer, back: bool) -> void:
	p.load_t = sim.now + LOADING if p.loads else 0.0
	var late: Dictionary = Data.row("player", "late_join")
	var r: int = int(sim.G["round"])
	if back:
		var portal: SimModule = sim.module("portal")
		if portal != null and portal.call("moved_on", p): # the fight began or the trip ended without them
			respawn_spot(p, p.id)
		else:
			sim.teleport(p, p.pos, p.yaw)
		return
	var pts: Dictionary = Data.row("economy", "points")
	p.points = mini(int(pts["late_max"]), int(pts["late_base"]) + maxi(0, r - 1) * int(pts["late_per_round"]))
	var guns: Dictionary = late["weapons"] # {"5": "smg", "10": "ak"}: the best one whose round has come
	var gift: String = ""
	for k: String in guns:
		if r >= int(k):
			gift = guns[k]
	if gift != "":
		p.weapons.append(Guns.fresh(gift))
		p.cur = 1
	p.safe_t = sim.now + 4.0
	respawn_spot(p, p.id)

func leave(p: SimPlayer, forget: bool = false) -> void:
	if p == null or not p.online:
		return
	p.online = false
	p.gone_at = sim.now
	p.reviving = -1
	if p.down:
		bleed_out(p)
	sim.touch_standing()
	for m: SimModule in sim.modules:
		m.on_leave(p)
	sim.ev("leave", {"pid": p.id, "name": p.name})
	if forget or sim.G["phase"] == "lobby":
		sim.players.erase(p.id)
	_keep_host(0.0 if sim.G["phase"] == "play" else 99.0) # outside a game there is no clock to wait for them
	if not _people() and sim.G["phase"] != "play":
		_empty()

## Bots alone do not keep a game open, unless somebody asked for a game of bots.
func _people() -> bool:
	for p: SimPlayer in sim.active():
		if not p.bot or sim.module("bots").get("alone"):
			return true
	return false

func _empty() -> void:
	sim.players.clear()
	host_id = 0
	sim.reset("lobby")

func idle(dt: float) -> void:
	if sim.players.is_empty():
		return
	empty_t += dt
	if empty_t > EMPTY:
		empty_t = 0.0
		_empty()

func _keep_host(dt: float) -> void:
	var h: SimPlayer = sim.players.get(host_id)
	if h != null and h.online:
		host_gone = 0.0
		return
	host_gone += dt
	if h != null and host_gone < 10.0:
		return # a reload of the game keeps the crown
	for p: SimPlayer in sim.active():
		if not p.bot:
			host_id = p.id
			host_gone = 0.0
			sim.touch_state()
			return

func clean(s: Variant, most: int) -> String:
	if not s is String:
		return ""
	var t: String = _clean.sub((s as String).left(400), "", true)
	return _space.sub(t, " ", true).strip_edges().left(most)

func unique_name(wanted: String, self_: SimPlayer) -> String:
	var n: String = wanted if wanted != "" else (self_.name if self_.name != "" else Data.text("name_default", {"n": self_.id}))
	var used: Dictionary = {}
	for p: SimPlayer in sim.active():
		if p != self_:
			used[p.name.to_lower()] = true
	var out: String = n
	var k: int = 2
	while used.has(out.to_lower()):
		out = "%s %d" % [n.left(13), k]
		k += 1
	return out

func free_color(c: Variant, self_: SimPlayer) -> int:
	var want: int = posmod(int(c), E.COLORS.size()) if (c is int or c is float) else 0
	var used: Dictionary = {}
	for p: SimPlayer in sim.active():
		if p != self_:
			used[p.color] = true
	for i: int in E.COLORS.size():
		if not used.has((want + i) % E.COLORS.size()):
			return (want + i) % E.COLORS.size()
	return want

# ---- places ----
func teleport(p: SimPlayer, pos: Vector3, yaw: float = 0.0) -> void:
	for m: SimModule in sim.modules:
		m.on_teleport(p, pos)
	p.pos = pos
	p.yaw = yaw
	p.vel = Vector3.ZERO
	p.tp_t = sim.now + 1.0
	set_node(p)
	sim.ev("tp", {"pid": p.id, "pos": pos, "yaw": yaw})

func to_spawn(p: SimPlayer, i: int) -> void:
	var s: Dictionary = sim.player_spawn(i)
	teleport(p, s["pos"], s["yaw"])

## Where somebody comes back to life: a module may own the place (boss arena), else the start room.
func respawn_spot(p: SimPlayer, i: int) -> void:
	for m: SimModule in sim.modules:
		var s: Dictionary = m.respawn_at(p, i)
		if not s.is_empty():
			teleport(p, s["pos"], float(s.get("yaw", 0.0)))
			return
	to_spawn(p, i)

func set_node(p: SimPlayer) -> void:
	var n: int = sim.grid.node_at(p.pos)
	if n >= 0:
		p.node = n

# ---- life ----
func refresh_stats(p: SimPlayer) -> void:
	var ids: Array[String] = []
	if sim.layout != null:
		for k: String in sim.layout.rules:
			ids.append("house:" + k)
	for k: String in p.perks:
		ids.append("perk:" + k)
	for k: String in p.glow:
		if Quests.earned(p, k) and Progress.awake(k, p.spells):
			ids.append("glow:" + k)
	if p.gloves != "plain":
		ids.append("glove:" + p.gloves)
	if p.knife != "bowie":
		ids.append("knife:" + p.knife)
	for school: String in p.schools:
		for up: String in p.schools[school].get("ups", []):
			ids.append("up:%s.%s" % [school, up])
	for m: SimModule in sim.modules:
		ids.append_array(m.effect_sources(p))
	p.stats.rebuild(ids)
	Loadout.fit(p)
	_refresh_guns(p, ids)
	Quests.listen(sim)
	var before: float = p.max_hp
	p.max_hp = maxf(1.0, p.stats.ask("max_hp", _base_hp()))
	if before > 0.0 and p.alive():
		p.hp = clampf(p.hp + maxf(0.0, p.max_hp - before), 1.0, p.max_hp)
	sim.touch_state()

## Somebody alone has nobody to pick them up: a bit more health, until a friend or a bot joins.
func _base_hp() -> float:
	var row: Dictionary = Data.t("player")
	return float(row["hp"]) + (float(row["solo_hp"]) if sim.active().size() == 1 else 0.0)

## What a gun is worth depends on its owner (tiers from glow-ups, early signatures), and one signature belongs to the owner.
func _refresh_guns(p: SimPlayer, ids: Array[String]) -> void:
	var before: Dictionary = p.wstats # the same object again keeps its running buffs
	p.wstats = {}
	var more: bool = false
	for w: Dictionary in p.weapons:
		Guns.wake(w, p.stats)
		if w["sig"] and Guns.player_bound(w["id"]):
			ids.append("sig:" + str(w["id"]))
			more = true
		var own: Array[String] = Guns.sources(w)
		if not own.is_empty():
			var s: Stats = before.get(w["id"])
			if s == null:
				s = Stats.new()
			s.rebuild(own, w["id"])
			p.wstats[w["id"]] = s
	if more:
		p.stats.rebuild(ids)

func damage(p: SimPlayer, amount: float, from: Vector3, tags: PackedStringArray = []) -> void:
	if not p.alive() or p.god or p.safe_t > sim.now or p.load_t > sim.now or sim.G["phase"] != "play":
		return
	amount = p.stats.ask("damage_taken", amount, tags)
	for m: SimModule in sim.modules:
		amount = m.on_player_damage(p, amount, from, tags)
		if amount <= 0.0:
			return
	amount = roundf(amount - _soak(p, amount))
	if amount < 1.0 or (amount >= p.hp and _cheat(p, from)):
		return
	p.hp -= amount
	p.hurt_t = sim.now
	sim.touch_state(false)
	sim.ev("dmg", {"pid": p.id, "from": from, "amt": int(amount)})
	if p.hp <= 0.0:
		_go_down(p)

## `damage_to_mana`: part of a blow costs mana instead. The client owns the number, the sim knows what it said last.
func _soak(p: SimPlayer, amount: float) -> float:
	var share: float = p.stats.ask("damage_to_mana", 0.0)
	if share <= 0.0:
		return 0.0
	var spare: float = p.mana - AbilityRules.mana_cost(p.stats, "blip") # the way out is never eaten
	var part: float = floorf(minf(amount * share, spare))
	if part <= 0.0:
		return 0.0
	p.mana -= part
	sim.ev_to(p, "boon", {"pid": p.id, "what": "mana", "n": -part, "why": "soak"})
	return part

## `cheat_down`: the blow that would down somebody leaves a share of their health instead, once in some rounds.
func _cheat(p: SimPlayer, from: Vector3) -> bool:
	var share: float = p.stats.ask("cheat_down", 0.0)
	var r: int = int(sim.G["round"])
	if share <= 0.0 or r < int(p.mem.get("cheat_at", 0)):
		return false
	p.mem["cheat_at"] = r + maxi(1, int(p.stats.ask("cheat_rounds", 0.0)))
	p.hp = roundf(p.max_hp * share)
	p.hurt_t = sim.now
	p.safe_t = maxf(p.safe_t, sim.now + 1.5)
	sim.touch_state()
	sim.ev("cheated", {"pid": p.id, "pos": p.pos, "from": from})
	Hooks.fire(sim, "cheated", p, {"pos": p.pos, "from": from})
	return true

func full_bleed(p: SimPlayer) -> float:
	return p.stats.ask("bleedout", float(Data.t("player")["bleedout"]))

func _go_down(p: SimPlayer) -> void:
	p.hp = 0.0
	p.down = true
	p.bleed = full_bleed(p)
	p.rev = 0.0
	p.downs += 1
	p.reviving = -1
	p.cds["self_up"] = sim.now + 4.0
	sim.touch_standing()
	sim.ev("down", {"pid": p.id})
	for m: SimModule in sim.modules:
		m.on_down(p)

func get_up(p: SimPlayer, by: SimPlayer) -> void:
	if not p.down:
		return
	p.down = false
	p.hp = p.max_hp
	p.bleed = 0.0
	p.rev = 0.0
	p.safe_t = sim.now + 2.0
	sim.touch_standing()
	sim.ev("revived", {"pid": p.id, "by": by.id if by != null else 0})
	for m: SimModule in sim.modules:
		m.on_revive(p, by)

## Dead until the next round: perks and guns are gone, glow-ups, spells, knife and gloves stay.
func bleed_out(p: SimPlayer) -> void:
	p.down = false
	p.dead = true
	p.hp = 0.0
	p.bleed = 0.0
	p.perks = []
	p.weapons = [Guns.fresh("pistol")]
	p.cur = 0
	sim.touch_standing()
	sim.ev("died", {"pid": p.id})
	for m: SimModule in sim.modules:
		m.on_player_death(p)
	refresh_stats(p)

func on_round_start(_n: int) -> void:
	var i: int = 0
	for p: SimPlayer in sim.active():
		if p.dead:
			p.dead = false
			p.down = false
			p.hp = p.max_hp
			p.safe_t = sim.now + 3.0
			sim.touch_standing()
			respawn_spot(p, i)
			sim.ev("respawn", {"pid": p.id, "pos": p.pos})
		i += 1

func can_self_revive(p: SimPlayer) -> bool:
	return p.stats.has("self_revive")

func _self_revive(p: SimPlayer) -> void:
	for k: String in p.perks.duplicate():
		for e: Dictionary in Effects.of("perk:" + k):
			if e.get("stat", "") == "self_revive":
				p.perks.erase(k) # it worked once, buy it again
	refresh_stats(p)
	get_up(p, p)

func tick(dt: float) -> void:
	_keep_host(dt)
	if not _people():
		empty_t += dt
		if empty_t > EMPTY:
			empty_t = 0.0
			_empty()
			return
	var act: Array[SimPlayer] = sim.active()
	var solo: bool = act.size() == 1
	if solo != _solo:
		_solo = solo
		for p: SimPlayer in act:
			refresh_stats(p)
	var helped: Dictionary = {}
	for p: SimPlayer in act:
		if p.reviving >= 0:
			_help(p, dt, helped)
	for p: SimPlayer in act:
		if p.down:
			if not helped.has(p.id):
				p.bleed -= dt
				p.rev = 0.0
			if solo and can_self_revive(p):
				if sim.now >= float(p.cds.get("self_up", 0.0)):
					_self_revive(p)
			elif p.bleed <= 0.0:
				bleed_out(p)
		elif not p.dead and p.hp < p.max_hp and sim.now - p.hurt_t > p.stats.ask("regen_delay", float(Data.t("player")["regen_delay"])):
			p.hp = minf(p.max_hp, p.hp + p.stats.ask("regen", float(Data.t("player")["regen"])) * dt)
			sim.touch_state(false)
	for id: int in sim.players.keys():
		var q: SimPlayer = sim.players[id]
		if not q.online and sim.now - q.gone_at > KEEP:
			sim.players.erase(id)
	if sim.standing().is_empty() and not (solo and act[0].down and can_self_revive(act[0])):
		sim.module("rounds").call("over")

func _help(p: SimPlayer, dt: float, helped: Dictionary) -> void:
	var q: SimPlayer = sim.players.get(p.reviving)
	var d: Vector3 = q.pos - p.pos if q != null else Vector3.ZERO
	if q == null or not q.online or not q.down or not p.alive() or Vector2(d.x, d.z).length() > float(Data.t("player")["use_range"]) + 1.0 or absf(d.y) > 2.5:
		p.reviving = -1
		return
	helped[q.id] = true
	q.rev += dt / float(Data.t("player")["revive_time"]) * p.stats.ask("revive_speed", 1.0)
	sim.touch_state(false)
	if q.rev >= 1.0:
		get_up(q, p)
		p.revives += 1
		p.reviving = -1
		sim.points(p, int(Data.row("economy", "points")["revive"]), "revive")

func heal(p: SimPlayer, n: float) -> void:
	if p.alive() and p.hp < p.max_hp and n > 0.0:
		p.hp = minf(p.max_hp, p.hp + n)
		sim.touch_state(false)

# ---- guns in the hands ----
func give_weapon(p: SimPlayer, id: String, tier: int = -1, slot: int = -1, drop_id: int = -1) -> void:
	if Guns.def(id).is_empty():
		push_warning("no such weapon: " + id)
		return
	var i: int = -1
	for k: int in p.weapons.size():
		if p.weapons[k]["id"] == id:
			i = k
	if i >= 0:
		if tier > int(p.weapons[i]["tier"]):
			p.weapons[i]["tier"] = tier
	else:
		var w: Dictionary = Guns.fresh(id, tier)
		if id == "cards" and sim.module("cards") and not sim.module("cards").call("claim", p, w, drop_id):
			return
		var most: int = p.slots()
		var k: int = slot if slot >= 0 and slot < p.weapons.size() else Rules.swap_slot(p.weapons, p.cur, most)
		if k < 0 or (slot >= p.weapons.size() and p.weapons.size() < most):
			p.weapons.append(w)
			i = p.weapons.size() - 1
		else:
			i = k
			if p.weapons[i]["id"] == "cards" and sim.module("cards"):
				sim.module("cards").call("drop", p)
			p.recent[p.weapons[i]["id"]] = {"t": sim.now + 3.0, "w": p.weapons[i]}
			p.weapons[i] = w
	p.cur = i
	refresh_stats(p)
	sim.send_state()
	if id != "cards":
		sim.ev("ammo", {"pid": p.id, "slot": i})

## Takes a gun away (it broke, was sold...). Nobody is ever left without a gun.
func take_weapon(p: SimPlayer, id: String) -> void:
	for i: int in p.weapons.size():
		var w: Dictionary = p.weapons[i]
		if w["id"] != id:
			continue
		if id == "cards" and sim.module("cards"):
			sim.module("cards").call("release", p)
		p.recent[id] = {"t": sim.now + 3.0, "w": w}
		if p.weapons.size() < 2:
			p.weapons[i] = Guns.fresh("pistol")
		else:
			p.weapons.remove_at(i)
			p.cur = clampi(p.cur - 1 if p.cur > i else p.cur, 0, p.weapons.size() - 1)
		refresh_stats(p)
		sim.send_state()
		return

# ---- messages ----
func on_message(p: SimPlayer, m: Dictionary) -> bool:
	match str(m.get("t", "")):
		"i":
			_input(p, m)
		"cur":
			_switch(p, m.get("i"))
		"revive":
			var q: SimPlayer = sim.players.get(m.get("id")) if m.get("id") is int else null
			p.reviving = q.id if m.get("on", false) and not p.down and q != null and q.down else -1
		"ping":
			p.ping = clampi(int(m["ms"]), 0, 9999) if m.get("ms") is int else p.ping
			sim.send_to(p, {"t": "pong", "c": m.get("c", 0) if (m.get("c") is int or m.get("c") is float) else 0})
		"chat":
			var s: String = clean(m.get("m"), 140)
			if s != "" and sim.bucket(p, "chat", 1.0, 5.0):
				sim.ev("chat", {"pid": p.id, "m": s})
		"emote":
			if EMOTES.has(m.get("e")) and sim.bucket(p, "emote", 3.0, 6.0):
				p.mem["dance_end"] = sim.now + 4.0 if m["e"] == "dance" else 0.0
				sim.ev("emote", {"pid": p.id, "e": m["e"]})
		"join":
			if sim.G["phase"] == "lobby":
				p.name = unique_name(clean(m.get("name"), 16), p)
				p.color = free_color(m.get("color", p.color), p)
				sim.touch_state()
		"ready":
			p.mem["ready"] = bool(m.get("on", true))
			sim.touch_state()
		"start", "restart", "lobby", "set", "kick", "host", "bot":
			_leader(p, m)
		"quit":
			leave(p, true)
		_:
			return false
	return true

func _input(p: SimPlayer, m: Dictionary) -> void:
	var pos: Variant = m.get("pos")
	if not pos is Vector3 or not ok_num(m.get("yaw")) or not ok_num(m.get("pitch")) or not ok_vec(pos, 1000.0):
		return
	var g: MapGrid = sim.grid
	if pos.y < -40.0 or pos.y > 80.0 or (g.width > 0 and (pos.x < 0.0 or pos.z < 0.0 or pos.x > g.width * MapGrid.CELL or pos.z > g.depth * MapGrid.CELL)):
		return
	if sim.now < p.tp_t:
		if Vector2(pos.x - p.pos.x, pos.z - p.pos.z).length() > 6.0:
			return # sent before the client heard about the teleport
		p.tp_t = 0.0
	if p.load_t > sim.now: # there it is
		p.load_t = 0.0
		p.safe_t = maxf(p.safe_t, sim.now + 2.0)
	var gap: float = maxf(0.02, sim.now - float(p.cds.get("input", sim.now - sim.dt)))
	p.cds["input"] = sim.now
	p.vel = (pos - p.pos) / gap if gap < 0.5 else Vector3.ZERO
	p.pos = pos
	p.yaw = fmod(float(m["yaw"]), TAU)
	p.pitch = clampf(float(m["pitch"]), -1.6, 1.6)
	p.flags = int(m["f"]) & CLIENT_FLAGS if m.get("f") is int else 0
	if ok_num(m.get("mana"), 1000.0):
		p.mana = clampf(float(m["mana"]), 0.0, p.stats.ask("mana_max", 100.0))
	set_node(p)

func _switch(p: SimPlayer, i: Variant) -> void:
	if not i is int or i < 0 or i >= p.weapons.size() or i == p.cur:
		return
	var list: Array[String] = [p.weapons[i]["id"]]
	for k: String in [str(p.weapon().get("id", ""))] + p.lately:
		if k != "" and not list.has(k) and list.size() < 4:
			list.append(k)
	p.lately = list
	p.cur = i
	sim.touch_state(false)
	Hooks.fire(sim, "swap", p, {"pos": p.pos, "weapon": p.weapon()})

## Things only the host may do.
func _leader(p: SimPlayer, m: Dictionary) -> void:
	if p.id != host_id:
		sim.toast(p, "host_only")
		return
	var phase: String = sim.G["phase"]
	match str(m["t"]):
		"start":
			if phase == "lobby":
				sim.start()
		"restart":
			if phase == "over":
				sim.start()
		"lobby":
			if phase == "over":
				sim.reset("lobby")
		"set":
			if phase == "lobby":
				_set_game(m)
		"kick":
			var q: SimPlayer = sim.players.get(m.get("id")) if m.get("id") is int else null
			if q != null and q != p:
				sim.send_to(q, {"t": "kicked"})
				leave(q, true)
		"host":
			var q: SimPlayer = sim.players.get(m.get("id")) if m.get("id") is int else null
			if q != null and q.online and not q.bot:
				host_id = q.id
				sim.touch_state()
		"bot":
			if m.get("on", true):
				sim.add_bot()

func _set_game(m: Dictionary) -> void:
	if m.get("map") is String and (m["map"] as String).is_valid_filename() and FileAccess.file_exists("res://data/maps/%s.json" % m["map"]):
		sim.map_id = m["map"]
	if m.get("difficulty") is String and (m["difficulty"] as String).length() < 32:
		sim.difficulty = m["difficulty"]
		sim.load_difficulty()
	if m.get("seed") is int:
		sim.game_seed = absi(m["seed"]) % 1000000000
	sim.G["map"] = sim.map_id
	sim.G["difficulty"] = sim.difficulty
	sim.G["seed"] = sim.game_seed
	sim.touch_state()

func world_state(g: Dictionary) -> void:
	g["host"] = host_id

func player_row(p: SimPlayer, row: Dictionary) -> void:
	var dance: float = float(p.mem.get("dance_end", 0.0)) - sim.now
	if dance > 0.0 and p.flags & int(E.F["EMOTE"]):
		row["dance"] = dance
	if p.mem.get("ready", false):
		row["ready"] = true

static func ok_num(v: Variant, most: float = 100000.0) -> bool:
	return (v is float or v is int) and is_finite(v) and absf(v) <= most

static func ok_vec(v: Variant, most: float = 1000.0) -> bool:
	return v is Vector3 and (v as Vector3).is_finite() and (v as Vector3).abs()[(v as Vector3).abs().max_axis_index()] <= most
