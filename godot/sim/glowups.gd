class_name Glowups
extends SimModule
## The offer after every 5th round: one rarity for the team, three cards for each player, 25 seconds. Whoever does not choose gets one at random.
## Every offer of the game is kept in `history`: who joins late (or was away) gets the missed ones one after the other.
## A player's part: p.mem["glow"] = {seen: offers done, ids: open cards, rarity, end, rerolls, bot_t}. Requirements and odds: core/progress.gd. Quests: sim/quests.gd.

var history: Array[String] = []
var waiting: bool = false       # this break was made longer for the offer

func reset(_phase: String) -> void:
	history.clear()
	waiting = false

func _cfg() -> Dictionary:
	return Progress.cfg("glow")

static func mem(p: SimPlayer) -> Dictionary:
	return p.mem.get_or_add("glow", {"seen": 0, "ids": [], "rarity": "mild", "end": 0.0, "rerolls": 0, "bot_t": 0.0})

# ---- offers ----
func on_round_end(n: int) -> void:
	if n % int(_cfg()["every"]) == 0:
		new_offer()

func new_offer(rarity: String = "") -> void:
	var luck: float = 0.0
	for p: SimPlayer in sim.active():
		luck = maxf(luck, p.stats.ask("luck", 0.0))
	history.append(rarity if rarity != "" else str(sim.weighted(Progress.odds(history.size(), luck))))
	sim.module("rounds").call("stretch", float(_cfg()["secs"]))
	waiting = float(sim.G["inter"]) > 0.0
	for p: SimPlayer in sim.active():
		_next(p)

## Opens the oldest offer this player has not answered.
func _next(p: SimPlayer) -> void:
	var m: Dictionary = mem(p)
	while (m["ids"] as Array).is_empty() and int(m["seen"]) < history.size():
		m["rarity"] = history[int(m["seen"])]
		m["ids"] = deal(p, m["rarity"])
		if (m["ids"] as Array).is_empty(): # took everything there is
			m["seen"] = int(m["seen"]) + 1
			continue
		m["end"] = sim.now + float(_cfg()["secs"])
		m["rerolls"] = int(p.stats.ask("glow_rerolls", 0.0))
		m["bot_t"] = sim.now + float(_cfg()["bot_wait"]) * sim.rng.randf_range(0.5, 1.5)
		sim.touch_state()
		sim.ev_to(p, "glow", _row(p))

func _row(p: SimPlayer, again: bool = false) -> Dictionary:
	var m: Dictionary = mem(p)
	return {"pid": p.id, "offer": (m["ids"] as Array).duplicate(), "rarity": m["rarity"], "secs": snappedf(maxf(0.0, float(m["end"]) - sim.now), 0.1), "rerolls": m["rerolls"], "again": again, "more": history.size() - int(m["seen"]) - 1}

## Three different cards of this rarity; when there are not enough, the rest comes from the rarity below.
func deal(p: SimPlayer, rarity: String, not_these: Array = []) -> Array:
	var out: Array = []
	var want: int = int(_cfg()["cards"])
	var players: int = sim.active().size()
	var me: Dictionary = {"spells": p.spells, "weapons": p.weapons, "cur": p.cur, "perks": p.perks, "glow": p.glow}
	for skip: Array in [not_these, []]:
		for r: int in range(Progress.RARITIES.find(rarity), -1, -1):
			var pool: Dictionary = {}
			for id: String in Data.t("glowups"):
				if Data.row("glowups", id)["rarity"] == Progress.RARITIES[r] and not out.has(id) and not skip.has(id) and Progress.fits(id, me, players):
					pool[id] = Progress.weight(id)
			var stats_left: int = int(_cfg()["stat_most"][Progress.RARITIES[r]])
			while out.size() < want and not pool.is_empty():
				if pool.has("heart_cards"):
					# Keep the same chance across loadouts as the eligible spell pool changes.
					var miss: float = 1.0 - Progress.weight("heart_cards") / float(Data.row("glowups", "heart_cards").offer_scale)
					var others: float = 0.0
					for other: String in pool:
						if other != "heart_cards":
							others += float(pool[other])
					if others == 0.0: # if this is the only eligible card left, roll the remaining slots together
						if sim.rng.randf() < pow(miss, float(want - out.size()) / want):
							break
					else:
						pool.heart_cards = others * (pow(miss, -1.0 / want) - 1.0)
				var id: String = sim.weighted(pool)
				pool.erase(id)
				if Data.row("glowups", id)["kind"] == "stat":
					if stats_left <= 0:
						continue
					stats_left -= 1
				out.append(id)
				if out.size() == want:
					return out
	return out

func tick(_dt: float) -> void:
	if history.is_empty():
		return
	var open: bool = false
	for p: SimPlayer in sim.active():
		var m: Dictionary = mem(p)
		if (m["ids"] as Array).is_empty():
			_next(p)
		elif sim.now >= float(m["end"]) or (p.bot and sim.now >= float(m["bot_t"])):
			choose(p, sim.rng.randi() % (m["ids"] as Array).size(), not p.bot)
		open = open or not (m["ids"] as Array).is_empty()
	if waiting and not open:
		waiting = false
		if float(sim.G["inter"]) > float(_cfg()["after"]):
			sim.G["inter"] = float(_cfg()["after"])
			sim.touch_state()

func on_round_start(_n: int) -> void:
	waiting = false

# ---- answers ----
func on_message(p: SimPlayer, msg: Dictionary) -> bool:
	match str(msg["t"]):
		"glow":
			if msg.get("i") is int and msg["i"] >= 0 and msg["i"] < (mem(p)["ids"] as Array).size():
				choose(p, msg["i"])
		"reroll":
			_reroll(p)
		_:
			return false
	return true

func _reroll(p: SimPlayer) -> void:
	var m: Dictionary = mem(p)
	if (m["ids"] as Array).is_empty() or int(m["rerolls"]) <= 0:
		return
	m["rerolls"] = int(m["rerolls"]) - 1
	m["ids"] = deal(p, m["rarity"], m["ids"])
	sim.ev_to(p, "glow", _row(p, true))

func choose(p: SimPlayer, i: int, auto: bool = false) -> void:
	var m: Dictionary = mem(p)
	var id: String = m["ids"][i]
	m["ids"] = []
	m["seen"] = int(m["seen"]) + 1
	take(p, id, auto)
	_next(p)

## The glow-up is his. Bound ones remember the class of the gun in the hand.
func take(p: SimPlayer, id: String, auto: bool = false) -> void:
	var row: Dictionary = Data.row("glowups", id)
	if row.is_empty():
		return
	if row.get("bind", "") == "held_class":
		id += "@" + str(Guns.def(str(p.weapon().get("id", "pistol"))).get("class", "handgun"))
	for old: String in row.get("replaces", []): # the stronger version takes the place of the weaker one
		while p.glow.has(old):
			p.glow.erase(old)
	p.glow.append(id)
	(sim.module("quests") as Quests).begin(p, id)
	sim.refresh_stats(p)
	_grant(p, row.get("grant", {}))
	sim.ev("picked", {"pid": p.id, "id": id, "rarity": row["rarity"], "auto": auto})
	if Quests.earned(p, id):
		Hooks.catch_up(sim, p, "glow:" + id)

## What comes with it once: mods, tier up to tier_max, banana, perks, spells (that many cost nothing at an altar, sim/altars.gd), free_ups (the same for Blip at the tutor).
func _grant(p: SimPlayer, g: Dictionary) -> void:
	if g.is_empty():
		return
	var bench: SimModule = sim.module("bench")
	var w: Dictionary = p.weapon()
	if g.has("mods"):
		for i: int in int(g["mods"]):
			bench.call("gift_mod", p, w, true)
	if g.has("tier"):
		bench.call("lift", p, w, int(g["tier"]), E.TIERS.find(str(g.get("tier_max", "unreal"))))
	p.bananas += int(g.get("banana", 0))
	if g.has("perks"):
		sim.module("perks").call("gift", p, int(g["perks"]))
	for k: String in ["free_ups", "spells"]:
		if g.has(k):
			var to: String = "free_spells" if k == "spells" else k
			p.mem[to] = int(p.mem.get(to, 0)) + int(g[k])
	sim.touch_state()

# ---- coming and going ----
func on_leave(p: SimPlayer) -> void:
	mem(p)["end"] = INF # it waits for them

func on_join(p: SimPlayer, _back: bool) -> void:
	if not (mem(p)["ids"] as Array).is_empty():
		mem(p)["end"] = sim.now + float(_cfg()["secs"])

func join_events(p: SimPlayer) -> Array:
	return [] if (mem(p)["ids"] as Array).is_empty() else [_row(p, true).merged({"k": "glow"})]

func player_row(p: SimPlayer, row: Dictionary) -> void:
	if not ((p.mem.get("glow", {}) as Dictionary).get("ids", []) as Array).is_empty():
		row["choosing"] = true

func dev(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "glow": # {id} takes it, {rarity?} makes an offer for everybody
		return false
	if m.has("id"):
		take(p, str(m["id"]))
	else:
		new_offer(str(m.get("rarity", "")))
	return true
