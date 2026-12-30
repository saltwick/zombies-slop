extends TestCase
## The builds that are most likely to break the game, against the limits of docs/CONTENT.md section 8.

var r: FxKit

func _start() -> void:
	r = FxKit.new()
	r.run(0.1)

## Second Helpings + Snack Reload: how many free bullets does a kill give, compared with the ones it costs?
func test_endless_magazine() -> void:
	_start()
	r.perk("dtap")
	var w: Dictionary = r.gun("ak", 5, ["snack_reload", "overtime"], true)
	var mag: float = Guns.mag(w) * SimActions._gun_stat(r.p, w, "mag_size")
	r.read()
	var free: float = 0.0
	const KILLS := 40
	for i: int in KILLS:
		var z: Zom = r.dummy(r.at(0, -5), 1.0)
		r.shoot(z)
		r.sim.step(0.1)
		for b: Dictionary in r.boons("ammo"):
			if not b.get("pay", false):
				free += float(b.get("n", 0)) + float(b.get("frac", 0)) * mag
	print("      Second Helpings + Snack Reload: %.1f free bullets a kill, magazine %d" % [free / KILLS, mag])
	for round_: int in [10, 20, 30, 40]: # how many bullets a walker takes, all on the body
		r.sim.G["round"] = round_
		var one: float = Damage.full(r.p, w, float(Guns.def("ak")["dmg"]), Combat_tags(w))
		print("        round %d: %.1f bullets a walker" % [round_, r.rh() / one])
	ok(free / KILLS <= 0.1 + mag / 8.0, "only the full magazine every 8th kill is free")
	r.done()

func test_damage_cap() -> void:
	_start()
	r.glow("glass_ego")
	for i: int in 3:
		r.glow("heavy_handed")
	r.perk("dtap")
	var w: Dictionary = r.gun("ak", 5, ["slow_fat"])
	var tags: PackedStringArray = Combat_tags(w)
	var k: float = Damage.full(r.p, w, 100.0, tags, true) / 100.0
	print("      Glass Ego + 3 Heavy Handed + Second Helpings + Big Boned Bullets: x%.2f" % k)
	ok(k <= 8.001, "never above x8: %f" % k)
	for i: int in 30:
		r.act("buff", {"stat": "damage", "mul": 1.2, "secs": 9, "stacks": 30})
	near(Damage.full(r.p, w, 100.0, tags, true), 800.0, 0.1, "with buffs on top exactly 8")
	r.done()

func Combat_tags(w: Dictionary) -> PackedStringArray:
	return (load("res://sim/combat.gd") as GDScript).call("tags_of", r.p, w)

## Last Word on the last bullet and the noon signature (first shot, x4), with every situational bonus: pre scales stop at x6.
func test_scale_cap() -> void:
	_start()
	r.glow("new_customer")
	r.glow("high_ground")
	r.p.pos.y = 3.0
	var w: Dictionary = r.gun("ak", 5, ["last_word", "crowd_pleaser"], true)
	var z: Zom = r.dummy(r.at(0, -5) - Vector3(0, 3, 0), 1e7)
	var h: Hit = r.hurt(z, 100.0, ["bullet", "gun"], {"weapon": w, "last_round": true, "raw": true})
	near(h.scaled, 6.0, 0.001, "pre scales")
	near(1e7 - z.hp, 600.0, 1.0, "600 of 100")
	r.done()

func test_noon() -> void:
	_start()
	var id: String = ""
	for g: String in Data.t("signatures"):
		if JSON.stringify(Data.row("signatures", g).get("effects", [])).contains("\"bound\":true"):
			id = g
	ok(id != "", "a signature that loads the first shot")
	var w: Dictionary = r.gun(id, 5, ["last_word"], true)
	r.sim.refresh_stats(r.p)
	Hooks.fire(r.sim, "swap", r.p, {"pos": r.p.pos, "weapon": w, "tags": Guns.tags(w)})
	var z: Zom = r.dummy(r.at(0, -5), 1e8)
	var before: float = z.hp
	r.shoot(z, false, true)
	var first: float = before - z.hp
	before = z.hp
	r.sim.now += 0.5
	r.shoot(z, false, false)
	var second: float = before - z.hp
	var base: float = float(Guns.def(id)["dmg"]) * Guns.damage_mult(w)
	print("      %s, drawn, last bullet with Last Word: x%.1f, the next one x%.1f" % [id, first / base, second / base])
	ok(first / base <= 24.1 and second / base < 1.5, "4 x 6 at most, and only once")
	r.done()

## A cast can never pay for itself completely, however many sources give mana back.
func test_mana_back() -> void:
	_start()
	r.perk("mana")
	r.p.schools = {"fire": {"spells": ["fireball"], "ups": ["backdraft"]}}
	r.glow("weird_flex")
	r.sim.refresh_stats(r.p)
	r.read()
	var spent: float = 0.0
	var back: float = 0.0
	for i: int in 10:
		var cast: Dictionary = {"spell": "fireball", "mana": 20.0, "back": 0.0, "kills": 0}
		spent += 20.0
		Hooks.fire(r.sim, "cast", r.p, {"spell": "fireball", "mana": 20.0, "tags": PackedStringArray(["ability", "fire", "fireball"]), "pos": r.p.pos, "cast": cast})
		for k: int in 8:
			var z: Zom = r.dummy(r.at(k % 4, -5), 1.0)
			r.sim.status.call("add", z, "burning", 3.0, 1.0, r.p)
			r.hurt(z, 100.0, ["ability", "fire", "fireball"], {"cast": cast})
		ok(float(cast["back"]) <= 15.001, "refunds of one cast: %f" % cast["back"])
		for t: int in 20:
			r.sim.step(0.05)
		for b: Dictionary in r.boons("mana"):
			back += b["n"]
	print("      Brain Fizz + Second Hand Smoke, a fireball into 8 burning ones a second: %d of %d mana back" % [back, spent])
	ok(back < spent, "less than it cost")
	r.done()

## Gas under a fire gun: does it blow up on every bullet?
func test_gas_and_fire() -> void:
	_start()
	r.glow("spicy_rounds")
	r.gun("ak", 5, ["hot_sauce"], true)
	var booms: int = 0
	var z: Zom = r.dummy(r.at(0, -5), 1e8)
	for i: int in 100: # 10 s of fire, new gas twice a second
		if i % 5 == 0:
			r.act("surface", {"kind": "gas", "r": 2.5, "ttl": 5}, {"pos": z.pos})
		r.shoot(z)
		r.sim.step(0.1)
		for m: Dictionary in r.read():
			if m.get("k", "") == "react":
				booms += 1
	print("      gas and a fire gun: %d reactions in 10 s with 20 clouds" % booms)
	ok(booms <= 40, "no explosion on every bullet: %d" % booms)
	r.done()
