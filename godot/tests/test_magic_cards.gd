extends TestCase
## Glow-ups that belong to a spell (docs/MAGIC.md): every card of the twelve does what it says, sleeps without its spell, and comes up when I carry it.
## What the special ones (`spell_trick`) do in the world: test_magic_twelve, _ward, _ice_wall.

## What each card must change in the numbers of its spell: field -> times the plain value, or [the value itself].
const CHANGES := {
	"fireball_big": {"r": 1.25}, "fireball_charge": {"charge": [1.2], "grow": [2.0]}, "fireball_nuke": {"nuke_cd": [22.0], "grow_k": [3.6]},
	"firewall_long": {"len": 1.5, "ttl": 1.4}, "firewall_leap": {"leap_r": [4.0]},
	"ice_big": {"width": 1.3, "len": 1.3, "ttl": 1.3}, "ice_slide": {"slide_after": [0.5]}, "ice_solid": {"solid": [true]}, "ice_shatter": {"solid": [true], "shard_r": [3.0]},
	"ice_rink": {"slide_after": [0.5], "ribbon_stay": [6.0]},
	"ice_wall_big": {"hp": [13.0], "width": [1.3], "len": [9.5]}, "ice_wall_shards": {"shard_k": [0.4]}, "ice_wall_topple": {"fall_k": [1.3]},
	"chain_more": {"n": [9], "jump": 1.2}, "chain_ball": {"ball_secs": [8.0]},
	"thunder_far": {"r": [11.0]}, "thunder_wide": {"wide": [140.0]}, "thunder_stun": {"stun": [2.0]}, "thunder_round": {"wide": [360.0]},
	"beam_wide": {"r": 1.25}, "beam_mark": {"status": ["marked"]}, "beam_walk": {"walk": [3.0]}, "hydra_breath": {"extra": [2]},
	"halo_big": {"r": [5.0], "ttl": [10.0]}, "halo_save": {"save_hp": [0.4]},
	"toon_big": {"r": 1.25}, "toon_luck": {"fizzle_odds": [10.0]}, "toon_piano": {"piano": [true]},
	"hole_more": {"r": [2.6], "ttl": [9.0]}, "hole_vortex": {"pull": [7.0]},
	"ward_wide": {"width": [7.0], "mana_s": [7.5]}, "ward_spikes": {"spike_k": [0.08]}, "ward_throw": {"throw_v": [9.0]},
	"bubble_big": {"r": [3.8], "hits": [24.0]}, "spiky": {"sting_k": [0.5]},
}
const ELSEWHERE: Array[String] = ["fire_burst", "chain_bullets", "halo_choir", "hole_heavy", "hamster"] # hooks and switches: tests of their own below

func _rig(spells: Array, n: int = 1) -> MagicRig:
	var r := MagicRig.new(n)
	_carry(r, r.p, spells)
	return r

func _carry(r: MagicRig, q: SimPlayer, spells: Array) -> void:
	q.spells.assign(spells)
	r.sim.refresh_stats(q)

func _take(r: MagicRig, id: String) -> void:
	(r.sim.module("glowups") as Glowups).take(r.p, id)

func _cards() -> Array:
	return Data.t("glowups").keys().filter(func(id: String) -> bool: return Data.row("glowups", id).has("spell"))

func _shoot(r: MagicRig, z: Zom, amount: float) -> void:
	r.sim.hit(Hit.make(z, r.p, amount, PackedStringArray(["bullet", "gun"]), "gun"))

func test_three_tiers_for_each_of_the_twelve() -> void:
	for spell: String in AbilityRules.all_spells():
		var got: Array = _cards().filter(func(id: String) -> bool: return Data.row("glowups", id)["spell"] == spell).map(func(id: String) -> String: return Data.row("glowups", id)["rarity"])
		for rarity: String in Progress.RARITIES:
			ok(got.has(rarity), "%s has a %s one" % [spell, rarity])

func test_no_dead_names() -> void:
	var dead: Array[String] = []
	for id: String in Data.t("spells"):
		if Data.row("spells", id).get("off", false):
			dead.append(id)
			dead.append(str(Data.row("spells", id)["name"]))
	dead.erase("Ice Slide") # lives on as a glow-up
	dead.erase("Anvil") # and this one is half of Toon Trouble
	for table: String in ["glowups", "perks", "mods", "signatures", "powerups", "gloves", "drinks", "cards"]:
		for id: String in Data.t(table):
			var row: Dictionary = Data.row(table, id)
			for word: String in dead:
				ok(word == word.to_lower() or not str(row.get("desc", "")).contains(word), "%s %s speaks of %s" % [table, id, word])
				for e: Variant in row.get("effects", []):
					ok(not (e as Dictionary).values().has(word), "%s %s uses %s" % [table, id, word])
	for id: String in Data.t("glowups"):
		var said: String = UiData.fill(Data.row("glowups", id))
		ok(not said.contains("{") or Data.row("glowups", id).has("quest"), "%s: a number is missing in: %s" % [id, said])

func test_what_a_card_says_is_what_it_does() -> void:
	var r: MagicRig = _rig(["", ""])
	for id: String in _cards():
		var spell: String = Data.row("glowups", id)["spell"]
		ok(CHANGES.has(id) or ELSEWHERE.has(id), "%s has a test" % id)
		r.p.glow.clear()
		_carry(r, r.p, ["", spell])
		var plain: Dictionary = AbilityRules.numbers(r.p.stats, spell)
		_take(r, id)
		var now: Dictionary = AbilityRules.numbers(r.p.stats, spell)
		for f: String in CHANGES.get(id, {}):
			var want: Variant = CHANGES[id][f]
			if want is Array and (want[0] is bool or want[0] is String):
				eq(now.get(f), want[0], "%s: %s" % [id, f])
			else:
				near(float(now.get(f, -1.0)), float(want[0]) if want is Array else float(plain[f]) * float(want), 0.011, "%s: %s" % [id, f])
		_carry(r, r.p, ["", ""])
		eq(AbilityRules.numbers(r.p.stats, spell), plain, id + " sleeps while the spell is away")
		ok(r.p.glow.has(id), "but it is mine")
		_carry(r, r.p, [spell, ""])
		ok(r.p.stats.sources.has("glow:" + id), "and it is back with the spell")
	r.done()

func test_the_offer_knows_what_i_carry() -> void:
	var r: MagicRig = _rig(["ward", "fireball"])
	var g: Glowups = r.sim.module("glowups")
	var mine: int = 0
	for i: int in 200:
		for id: String in g.deal(r.p, Progress.RARITIES[i % 3]):
			var s: String = Progress.spell_of(id)
			ok(s in ["", "ward", "fireball"], "%s belongs to %s" % [id, s])
			mine += int(s != "")
	ok(mine > 150 and mine < 450, "often, and never sure: %d of 600" % mine)
	near(Progress.weight("ice_slide"), Progress.weight("ice_solid") * 2.0, 0.01, "Ice Slide turns up twice as often")
	_take(r, "fireball_charge")
	_take(r, "fireball_nuke")
	eq(r.p.glow, ["fireball_nuke"], "the big one takes the place of the small one")
	var me: Dictionary = {"spells": r.p.spells, "glow": r.p.glow, "weapons": r.p.weapons, "cur": 0, "perks": []}
	ok(not Progress.fits("fireball_charge", me, 1), "which does not come back")
	r.done()

func test_bullets_chain_while_i_carry_it() -> void:
	var r: MagicRig = _rig(["chain_lightning", ""])
	_take(r, "chain_bullets")
	var list: Array[Zom] = [r.tank(r.at(6, 0)), r.tank(r.at(6, 3)), r.tank(r.at(6, 6)), r.tank(r.at(6, 9))]
	_shoot(r, list[0], 100.0)
	near(list[1].max_hp - list[1].hp, 35.0, 1.0, "a third of it jumps")
	near(list[2].max_hp - list[2].hp, 35.0, 1.0, "twice")
	eq(list[3].hp, list[3].max_hp, "not three times")
	eq(SimRig.events(r.read(), "chain")[0]["look"], "spark", "small sparks, not the spell")
	_carry(r, r.p, ["", "fireball"])
	r.run(0.3)
	var before: float = list[1].hp
	_shoot(r, list[0], 100.0)
	eq(list[1].hp, before, "asleep without the spell")
	r.done()

func test_burning_ones_explode() -> void:
	var r: MagicRig = _rig(["firewall", ""])
	_take(r, "fire_burst")
	var a: Zom = r.dummy(r.at(6, 0), 50.0)
	var b: Zom = r.tank(r.at(7.5, 0))
	_shoot(r, r.dummy(r.at(6, 1), 10.0), 100.0)
	eq(r.lost(b), 0.0, "not when it does not burn")
	r.sim.status.call("add", a, "burning", 5.0, 0.01, r.p)
	_shoot(r, a, 5000.0)
	r.run(0.2)
	ok(r.lost(b) > 0.25 and r.st(b, "burning"), "the neighbour is hurt and burns: %.2f" % r.lost(b))
	r.done()

func test_halo_cards() -> void:
	var r: MagicRig = _rig(["halo", ""], 2)
	var q: SimPlayer = r.sim.players[2]
	_take(r, "halo_choir")
	_take(r, "halo_save")
	q.pos = r.at(4, 0)
	var z: Zom = r.tank(r.at(20, 0))
	r.sim.hit(Hit.make(z, q, 100.0, PackedStringArray(["gun"]), "gun"))
	near(z.max_hp - z.hp, 100.0, 0.5, "outside")
	r.on_spot(r.p, "halo", q.pos)
	r.run(0.4)
	var before: float = z.hp
	r.sim.hit(Hit.make(z, q, 100.0, PackedStringArray(["gun"]), "gun"))
	near(before - z.hp, 125.0, 0.5, "a friend inside hits a quarter harder")
	r.done()

func test_downed_friends_get_up_in_it() -> void:
	var r: MagicRig = _rig(["halo", ""], 2)
	var q: SimPlayer = r.sim.players[2]
	_take(r, "halo_save")
	q.pos = r.at(4, 0)
	r.sim.damage_player(q, 9999.0, r.at(6, 0), ["zombie"])
	ok(q.down, "down")
	r.on_spot(r.p, "halo", q.pos)
	r.run(2.0)
	ok(q.down, "it takes a moment")
	r.run(1.6)
	ok(q.alive(), "up again after three seconds")
	r.done()

func test_big_lads_fall_in() -> void:
	for has: bool in [false, true]:
		var r: MagicRig = _rig(["pocket_hole", ""])
		if has:
			_take(r, "hole_heavy")
		var z: Zom = r.tank(r.at(7, 0), "brute")
		r.on_spot(r.p, "pocket_hole", r.at(7, 0))
		r.run(5.5)
		ok((r.lost(z) > 1.0) == has, "with the card %s: lost %.2f" % [has, r.lost(z)])
		r.done()

func test_hamster_ball() -> void:
	var r: MagicRig = _rig(["bubble", ""])
	_take(r, "hamster")
	var z: Zom = r.tank(r.at(3, 0))
	r.on_spot(r.p, "bubble", r.p.pos)
	r.run(0.3)
	Hooks.fire(r.sim, "bump", r.p, {"z": z, "pos": z.pos, "dir": Vector3.RIGHT})
	near(r.lost(z), 0.4, 0.05, "rolled over")
	r.done()

# ---- the ones that belong to nobody ----
func test_third_slot() -> void:
	var r: MagicRig = _rig(["fireball", "halo"])
	_take(r, "triple_major")
	eq(r.p.spells, ["fireball", "halo", ""], "one more place")
	var had: int = r.p.points
	ok(r.sim.module("altars").call("take", r.p, "ward", -1), "taken")
	eq([r.p.spells, r.p.points - had], [["fireball", "halo", "ward"], 0], "for nothing")
	_carry(r, r.p, ["fireball", "halo", ""])
	r.p.points = 9000
	r.sim.module("altars").call("take", r.p, "thunder", -1)
	eq(r.p.points, 6500, "the next one has a price again")
	r.done()

func test_general_ones_without_dead_spells() -> void:
	var r: MagicRig = _rig(["frost_shot", "chain_lightning"])
	_take(r, "thunder_thighs")
	var z: Zom = r.tank(r.at(3, 0))
	Hooks.fire(r.sim, "land", r.p, {"pos": r.p.pos, "drop": 3.0})
	r.run(0.1)
	ok(r.lost(z) > 0.15 and r.st(z, "shocked"), "a landing shocks: %.2f" % r.lost(z))
	r.p.glow.clear()
	_take(r, "avalanche")
	var pal: Zom = r.tank(r.at(12, 2))
	for i: int in 8:
		ok(not r.st(pal, "iced"), "not yet")
		var o: Zom = r.dummy(r.at(12, 0), 10.0)
		r.sim.status.call("add", o, "chilled", 4.0, 1.0, r.p)
		_shoot(r, o, 100.0)
	ok(r.st(pal, "iced"), "the eighth one freezes the room")
	r.p.glow.clear()
	_carry(r, r.p, ["toon_trouble", ""])
	_take(r, "low_ceiling")
	var under: Zom = r.tank(r.at(9, -9))
	for i: int in 15:
		_shoot(r, under, 1.0)
	r.run(1.2)
	var e: Array = SimRig.events(r.log, "spell").filter(func(m: Dictionary) -> bool: return m["a"] == "roll")
	eq(e.map(func(m: Dictionary) -> String: return m["what"]), ["anvil"], "one anvil, never the flag")
	ok(r.lost(under) > 0.7, "on the head: %.2f" % r.lost(under))
	r.done()
