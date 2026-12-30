extends TestCase
## Every effect in the data is alive: each perk, mod, signature, glow-up, glove and upgrade is given to a player and all its hooks are made to run.
## A new row in the tables is covered by this without touching the file.

const EVENTS: Array[String] = ["pre", "hit", "kill", "multikill", "shot", "shot_done", "reload", "impact", "cast", "wall_hit", "absorb", "blip", "expire", "react", "hurt", "down",
	"revive", "revived", "cheated", "friend_kill", "round_start", "round_end", "slide", "land", "stomp", "bump", "tick", "swap", "board", "picked"]

var r: FxKit

func _ctx(tag: String) -> Dictionary:
	var z: Zom = r.dummy(r.at(1, -3), 5000.0)
	var h: Hit = Hit.make(z, r.p, 100.0, PackedStringArray(["bullet", "gun", "ability", tag]))
	h.weapon = r.p.weapon()
	h.over = 50.0
	h.paid = 60
	return {"h": h, "z": z, "pos": z.pos, "dir": Vector3.FORWARD, "from": r.p.pos, "tags": h.tags, "weapon": h.weapon, "n": 5, "spent": 20, "drop": 6.0, "empty": true, "kills": 3, "who": r.sim.players[2], "amount": 100.0,
		"spell": "fireball", "mana": 20.0, "cast": {"spell": "fireball", "mana": 20.0, "back": 0.0, "kills": 3}, "mag_targets": [z.id]}

## All hooks of one list run once for sure, and the event itself is fired the usual way.
func _run(list: Dictionary, what: String) -> int:
	var n: int = 0
	for event: String in list:
		ok(EVENTS.has(event), "%s listens to an unknown event: %s" % [what, event])
		for row: Dictionary in list[event]:
			var e: Dictionary = row["e"]
			var action: String = str(e.get("do", ""))
			ok(action != "" and SimActions._me.has_method(action), "%s: no action %s" % [what, action])
			var ctx: Dictionary = _ctx(str(e.get("tag", "")))
			ctx["row"] = row
			if e.has("if"):
				Hooks.all_hold(r.sim, e["if"], r.p, ctx)
			SimActions.run(r.sim, action, r.p, ctx, e)
			n += 1
	return n

## Gives it, runs it, plays a second with it, takes it away.
func _try(what: String, stats: Callable) -> int:
	r.sim.refresh_stats(r.p)
	var st: Stats = stats.call()
	if st == null:
		ok(false, what + " has no effects")
		return 0
	ok(st.sources.has(what), "%s is not among the sources" % what)
	var n: int = _run(st.hooks, what)
	for event: String in EVENTS:
		if event not in ["down", "round_end"]:
			Hooks.fire(r.sim, event, r.p, _ctx(""))
	for i: int in 6:
		r.sim.step(0.05)
	for z: Zom in r.sim.zombies.values():
		r.sim.remove_zombie(z)
	r.sim.zombies.clear()
	r.sim.module("summons").reset("play")
	r.sim.module("surfaces").reset("play")
	r.read()
	return n

func _start() -> void:
	r = FxKit.new(2)
	r.fake_magic()
	r.p.god = true
	r.gun("ak", 5)

func test_perks() -> void:
	_start()
	for id: String in Data.t("perks"):
		if Data.row("perks", id).has("effects"):
			r.p.perks.assign([id])
			_try("perk:" + id, func() -> Stats: return r.p.stats)
	r.done()

func test_mods() -> void:
	_start()
	for id: String in Data.t("mods"):
		if Data.row("mods", id).has("effects"):
			r.p.weapon()["mods"] = [id]
			_try("mod:" + id, func() -> Stats: return r.p.wstats.get("ak"))
	r.done()

func test_signatures() -> void:
	_start()
	var n: int = 0
	for id: String in Data.t("signatures"):
		if not Data.row("signatures", id).has("effects"):
			continue
		ok(not Guns.def(id).is_empty(), "no gun for signature " + id)
		r.p.weapons.assign([Guns.fresh(id)])
		r.p.cur = 0
		r.p.weapon()["tier"] = 5
		r.p.weapon()["pap"] = true
		r.sim.refresh_stats(r.p)
		ok(r.p.weapon()["sig"], id + " awake")
		_try("sig:" + id, func() -> Stats: return r.p.stats if Guns.player_bound(id) else r.p.wstats.get(id))
		n += 1
	ok(n >= 30, "%d signatures" % n)
	r.done()

func test_glowups() -> void:
	_start()
	for id: String in Data.t("glowups"):
		var row: Dictionary = Data.row("glowups", id)
		if not row.has("name"):
			continue
		r.p.glow.clear()
		r.p.perks.clear()
		r.p.spells = [str(row.get("spell", "fireball")), ""] # a glow-up of a spell sleeps without it
		r.p.mem.erase("quests")
		r.p.weapon()["mods"] = []
		r.glow(id)
		var got: String = r.p.glow[0]
		for q: String in r.p.mem.get("quests", {}):
			ok(not r.p.stats.sources.has("glow:" + got), id + " works before the quest is done")
			(r.sim.module("quests") as Quests)._finish(q, r.p)
		if not (row.get("effects", []) as Array).is_empty():
			_try("glow:" + got, func() -> Stats: return r.p.stats)
	r.done()

func test_upgrades_and_gloves() -> void:
	_start()
	for school: String in Data.t("schools"):
		for up: String in Data.row("schools", school).get("ups", {}):
			if Data.row("schools", school)["ups"][up].has("effects"):
				r.p.schools = {school: {"ups": [up]}}
				_try("up:%s.%s" % [school, up], func() -> Stats: return r.p.stats)
	r.p.schools = {}
	for up: String in Data.row("blip", "tree"):
		if Data.row("blip", "tree")[up].has("effects"):
			r.p.schools = {"blip": {"ups": [up]}}
			_try("up:blip." + up, func() -> Stats: return r.p.stats)
	r.p.schools = {}
	for id: String in Data.t("gloves"):
		if not (Data.row("gloves", id).get("effects", []) as Array).is_empty():
			r.p.gloves = id
			_try("glove:" + id, func() -> Stats: return r.p.stats)
	r.done()

func test_everything_at_once() -> void:
	_start()
	r.p.spells.assign(AbilityRules.all_spells())
	for id: String in Data.t("perks"):
		r.perk(id)
	for id: String in Data.t("glowups"):
		if Data.row("glowups", id).has("name"):
			r.glow(id)
	for q: String in r.p.mem["quests"]:
		(r.sim.module("quests") as Quests)._finish(q, r.p)
	r.p.weapon()["mods"] = Data.t("mods").keys().filter(func(k: String) -> bool: return Data.row("mods", k).has("effects"))
	r.p.weapon()["pap"] = true
	r.sim.refresh_stats(r.p)
	for i: int in 40:
		r.dummy(r.at(i % 8 - 4, -3 - i / 8), 3000.0)
	for i: int in 60:
		for event: String in EVENTS:
			if event not in ["down", "round_end"]:
				Hooks.fire(r.sim, event, r.p, _ctx("fire"))
		var list: Array = r.sim.zombies.values()
		r.shoot(list.slice(0, 3), i % 2 == 0, i % 30 == 29)
		r.sim.step(0.05)
		r.read()
	ok(r.p.pos.is_finite() and is_finite(r.p.hp) and r.p.points < 100000000, "everything is still a number")
	r.done()

## A brand new glow-up made of known parts works without a line of code.
func test_data_is_enough() -> void:
	_start()
	Data.t("glowups")["zz_test"] = {"name": "Test", "rarity": "mild", "weight": 1, "kind": "passive", "requires": {}, "effects": [{"stat": "move_speed", "mul": 1.5}, {"hook": "kill", "if": "head", "do": "heal", "n": 7}]}
	r.p.hp = 50.0
	r.glow("zz_test")
	near(r.p.stats.value("move_speed", 1.0), 1.5, 0.01, "stat")
	var z: Zom = r.dummy(r.at(0, -4), 1.0)
	r.hurt(z, 10.0, ["bullet"], {"head": true})
	near(r.p.hp, 57.0, 0.01, "hook")
	Data.t("glowups").erase("zz_test")
	r.done()
