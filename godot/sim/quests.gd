class_name Quests
extends SimModule
## Glow-ups that ask you to do something first. A quest counts events that pass the same `tag` and `if` checks as a hook; when it is full the glow-up starts to work.
## Progress: p.mem["quests"] = {id: {n, need, done}}. A team quest has one counter for everybody (team), and whoever took it gets the reward.

var team: Dictionary = {}       # id -> count, shared
var _seen: Dictionary = {}      # team quest -> [tick, pos]: a reaction is reported to two players, it counts once

func reset(_phase: String) -> void:
	team.clear()
	_seen.clear()

static func row(id: String) -> Dictionary:
	return Data.row("glowups", Effects.base_id(id))

static func of(p: SimPlayer) -> Dictionary:
	return p.mem.get_or_add("quests", {})

## Does this glow-up work already? True for everything that is not a quest.
static func earned(p: SimPlayer, id: String) -> bool:
	var q: Dictionary = (p.mem.get("quests", {}) as Dictionary).get(id, {})
	return q.is_empty() or bool(q["done"])

## Called when a glow-up was picked, before the stats are rebuilt.
func begin(p: SimPlayer, id: String) -> void:
	var q: Dictionary = row(id).get("quest", {})
	if q.is_empty():
		return
	var n: int = 0
	if q.get("team", false):
		team[id] = int(team.get(id, 0))
		n = int(team[id])
	of(p)[id] = {"n": n, "need": int(q["need"]), "done": n >= int(q["need"])}

## Who listens to what, for all players at once: a team quest hears everybody.
static func listen(sim: Sim) -> void:
	var shared: Dictionary = {}
	for p: SimPlayer in sim.players.values():
		for id: String in p.mem.get("quests", {}):
			var q: Dictionary = row(id).get("quest", {})
			if q.get("team", false) and not p.mem["quests"][id]["done"]:
				shared[id] = q["event"]
	for p: SimPlayer in sim.players.values():
		var out: Dictionary = {}
		for id: String in p.mem.get("quests", {}):
			var q: Dictionary = row(id).get("quest", {})
			if not q.is_empty() and not q.get("team", false) and not p.mem["quests"][id]["done"]:
				(out.get_or_add(q["event"], []) as Array).append(id)
		for id: String in shared:
			(out.get_or_add(shared[id], []) as Array).append(id)
		p.counts = out

## An event happened to p and somebody counts it. Kills made by hooks count too.
static func heard(sim: Sim, event: String, p: SimPlayer, ctx: Dictionary) -> void:
	for id: String in (p.counts[event] as Array).duplicate():
		var q: Dictionary = row(id)["quest"]
		var f: Dictionary = q.get("filter", {})
		if f.has("tag") and not (ctx.get("tags", PackedStringArray()) as PackedStringArray).has(f["tag"]):
			continue
		if f.has("if") and not Hooks.all_hold(sim, f["if"], p, ctx):
			continue
		(sim.module("quests") as Quests)._count(id, q, p, ctx)

func _count(id: String, q: Dictionary, p: SimPlayer, ctx: Dictionary) -> void:
	if not q.get("team", false):
		var mine: Dictionary = of(p)[id]
		mine["n"] = int(mine["n"]) + 1
		sim.touch_state(false)
		if int(mine["n"]) >= int(mine["need"]):
			_finish(id, p)
		return
	var now: Array = [sim.ticks, ctx.get("pos")]
	if _seen.get(id) == now:
		return
	_seen[id] = now
	team[id] = int(team.get(id, 0)) + 1
	sim.touch_state(false)
	for o: SimPlayer in sim.players.values():
		var one: Dictionary = (o.mem.get("quests", {}) as Dictionary).get(id, {})
		if one.is_empty() or one["done"]:
			continue
		one["n"] = team[id]
		if int(one["n"]) >= int(one["need"]):
			_finish(id, o)

func _finish(id: String, p: SimPlayer) -> void:
	var q: Dictionary = of(p)[id]
	q["n"] = q["need"]
	q["done"] = true
	sim.refresh_stats(p)
	sim.ev("glowquest", {"pid": p.id, "id": id})
	Hooks.catch_up(sim, p, "glow:" + id)

func player_row(p: SimPlayer, out: Dictionary) -> void:
	var list: Array = []
	for id: String in p.mem.get("quests", {}):
		var q: Dictionary = p.mem["quests"][id]
		list.append({"id": id, "n": q["n"], "need": q["need"], "done": q["done"]})
	if not list.is_empty():
		out["quests"] = list

func dev(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "glow_quest": # {id?}: finishes one, or all that are open. "quest" belongs to the story, sim/quest.gd
		return false
	for id: String in of(p).keys():
		if not of(p)[id]["done"] and str(m.get("id", id)) == id:
			_finish(id, p)
	return true
