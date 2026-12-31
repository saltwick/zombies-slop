extends TestCase
## Exercise the exact messages used in the table, including the IDs outside the normal loot pools.
const Actions := preload("res://ui/dev/dev_actions.gd")

func _send(r: SimRig, m: Dictionary, success: bool = true) -> void:
	r.sim.message(r.p, m)
	var replies := SimRig.events(r.read(), "dev_result")
	ok(replies.size() == 1 and replies[0].ok == success and replies[0].text != "", "%s -> %s" % [m, replies])

func _row(r: SimRig, page: String, id: String, button: int = 0) -> void:
	var actions := Actions.for_row(page, id)
	ok(actions.size() > button, page + "/" + id)
	_send(r, actions[button].message)

func _cmd(r: SimRig, cmd: String, opts: Dictionary = {}, success: bool = true) -> void:
	_send(r, Actions.action("", cmd, opts).message, success)

func test_weapons_mods_gear() -> void:
	var r := SimRig.new()
	for id: String in Data.t("weapons"):
		_row(r, "weapons", id)
		var w: Dictionary = r.p.weapon()
		eq([w.id, w.tier, w.pap], [id, Guns.native_tier(id), false], "native " + id)
	for id: String in Data.t("signatures"):
		_row(r, "mods", "sig:" + id)
		ok(r.p.weapon().id == id and r.p.weapon().sig, "signature " + id)
	_cmd(r, "give", {"w": "ak", "tier": 4, "pap": true, "mods": ["slow_fat"]})
	eq(r.p.weapon().mods, ["slow_fat"], "specific wash and mod")
	_row(r, "weapons", "ak")
	for id: String in Data.t("mods"):
		_row(r, "mods", "mod:" + id)
		ok(r.p.weapon().mods.has(id), "attached " + id)
	for id: String in Data.t("knives"):
		_row(r, "gear", "knife:" + id)
		eq(r.p.knife, id, "knife")
	for id: String in Data.t("gloves"):
		_row(r, "gear", "glove:" + id)
		eq(r.p.gloves, id, "gloves")
	for id: String in Data.t("crates"):
		_row(r, "gear", "crate:" + id)
	r.done()

func test_perks_magic_glow() -> void:
	var r := SimRig.new()
	for id: String in Data.t("perks"):
		_row(r, "perks", id)
		ok(r.p.perks.has(id), id)
		_row(r, "perks", id, 1)
		ok(not r.p.perks.has(id), "removed " + id)
	for id: String in Data.t("schools"):
		_row(r, "magic", "school:" + id)
		eq(Array(r.p.spells), Data.row("schools", id).spells, id)
	for id: String in Data.t("spells"):
		for i: int in 2:
			_row(r, "magic", "spell:" + id, i)
			eq(r.p.spells[i], id, "key %d" % (i + 1))
	for id: String in Data.t("blip").tree:
		_row(r, "magic", "up:blip." + id)
		ok(r.p.stats.sources.has("up:blip." + id), id)
	for id: String in Data.t("glowups"):
		_row(r, "glowups", id)
		eq(r.p.glow[-1].get_slice("@", 0), id, "including class-bound cards")
	r.done()

func test_loot() -> void:
	var r := SimRig.new()
	for id: String in Data.t("powerups"):
		_row(r, "loot", "power:" + id)
		eq(r.sim.G.drops[-1].kind, id, "power-up")
	_row(r, "loot", "power:gum", 1)
	ok(r.sim.module("gum").call("is_gum", r.p), "gum active")
	for id: String in Data.t("drinks"):
		_row(r, "loot", "drink:" + id)
		ok(r.p.mem.drinks.has(id), id)
	for id: String in Data.t("cards"):
		_row(r, "loot", "card:" + id)
		var deck: RefCounted = r.sim.module("cards").call("deck_for", r.p)
		if id == "rent": # a set of pages auto-plays itself as it is drawn
			ok(deck.pile.has(id) or deck.pages > 0, "rent pages")
		else:
			eq(deck.hand[0].c, id, "first in hand")
	var empty: RefCounted = r.sim.module("cards").call("deck_for", r.p)
	empty.hand.clear()
	empty.pile.clear()
	_cmd(r, "unlimited", {"on": true})
	r.run(0.1)
	ok(not empty.hand.is_empty(), "a spent deck refills")
	for id: String in Actions.PALS:
		_row(r, "loot", "pal:" + id)
		eq(r.sim.module("summons").pals[-1].what, id, "summon")
	r.done()

func test_zombies_and_ground() -> void:
	var r := SimRig.new()
	for id: String in Data.t("zombies"):
		for i: int in 2:
			var before: int = r.sim.zombies.size()
			_row(r, "zombies", id, i)
			eq(r.sim.zombies.size() - before, 1 if i == 0 else 10, "spawn " + id)
			eq(r.sim.zombies.values()[-1].ty, id, "right type")
	for id: String in Data.t("statuses"):
		var z: Zom = r.dummy(r.at(0, 1))
		_row(r, "ground", "status:" + id)
		ok(z.status.has(id), "nearest gets " + id)
		r.sim.remove_zombie(z)
	# Space the patches out so e.g. water on ice does not react immediately.
	var i: int = 0
	for id: String in Data.t("surfaces"):
		r.p.pos = Vector3(10 + (i % 4) * 16, 0, 12 + (i / 4) * 16)
		i += 1
		_row(r, "ground", "surface:" + id)
	r.done()

func test_switches_revive_and_refusals() -> void:
	var r := SimRig.new()
	r.sim.dev_mode = false
	_cmd(r, "give", {"w": "ak"}, false)
	r.sim.dev_mode = true
	_cmd(r, "give", {"w": "missing"}, false)
	_cmd(r, "status", {"id": "wet"}, false)
	for cmd: String in ["god", "unlimited", "calm", "freeze"]:
		_cmd(r, cmd, {"on": true})
	_cmd(r, "round", {"n": 8})
	r.run(5.0)
	var g := WorldState.build(r.sim)
	ok(g.players[0].god and g.players[0].unlimited and g.dev.calm and g.dev.freeze, "live flags")
	ok(g.round == 8 and r.sim.zombies.is_empty(), "jump during calm")
	r.sim.damage_player(r.p, 99999.0, r.p.pos)
	ok(r.p.hp == r.p.max_hp, "god works")
	var l := SpellLedger.of(r.sim, r.p)
	l.ready.fireball = 9999.0
	l.mana = 0
	eq(l.refuses(r.sim, r.p, "fireball", 90), "", "ready")
	eq(l.charge(r.sim, r.p, "fireball", 90), 0.0, "no mana spent")
	_cmd(r, "unlimited", {"on": false})
	ok(not r.p.mem.has("unlimited"), "stopped")
	r.p.down = true
	_cmd(r, "heal")
	ok(r.p.alive() and r.p.hp == r.p.max_hp, "back up")
	r.sim.module("players").call("bleed_out", r.p)
	_cmd(r, "give", {"w": "ak"}, false)
	_cmd(r, "heal")
	ok(r.p.alive() and r.p.hp == r.p.max_hp, "back from dead")
	for preset: Dictionary in Difficulty.presets():
		_row(r, "difficulty", "preset:" + str(preset.id))
		eq(r.sim.G.difficulty, preset.id, "preset")
	r.sim.module("rounds").call("over")
	ok(r.sim.G.result.tested, "test run marked")
	r.sim.start()
	g = WorldState.build(r.sim)
	ok(not g.has("dev") and not g.has("tested") and not g.players[0].has("god") and not g.players[0].has("unlimited"), "reset")
	r.done()

func test_other_controls() -> void:
	var r := SimRig.new()
	var start: int = r.p.points
	_cmd(r, "points")
	eq(r.p.points, start + 50000, "points button")
	_cmd(r, "power")
	ok(r.sim.G.power, "power on")
	_cmd(r, "offer", {"w": "ak", "tier": 2})
	_cmd(r, "box", {"w": "ak", "tier": 2})
	_cmd(r, "banana")
	_cmd(r, "tier")
	_cmd(r, "wash")
	_cmd(r, "mod")
	_cmd(r, "rest")
	_cmd(r, "jackpot")
	_cmd(r, "bot")
	_cmd(r, "dummy")
	_cmd(r, "killall")
	_cmd(r, "slow", {"v": 0.5})
	eq(WorldState.build(r.sim).dev.slow, 0.5, "slow motion")
	_cmd(r, "forget")
	var driver: WeakRef = weakref(r.sim.module("dev_tools"))
	r.done()
	ok(driver.get_ref() == null, "no ticking modules retained after closing the room")
