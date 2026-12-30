extends TestCase
## The dev panel's numbers against the real resolver, and its box odds.

const Calc := preload("res://ui/dev/dev_calc.gd")

## [body, head] the real damage path deals with the held gun.
func _dealt(rig: SimRig) -> Array:
	var w: Dictionary = rig.p.weapons[rig.p.cur]
	var out: Array = []
	for head: bool in [false, true]:
		var z: Zom = rig.dummy(rig.at(0, -6), 1000000.0)
		var h: Hit = Hit.make(z, rig.p, float(Guns.def(w["id"])["dmg"]), Guns.tags(w), "gun")
		h.weapon = w
		h.head = head
		rig.sim.hit(h)
		out.append(h.dealt)
	return out

func test_damage_matches_the_resolver() -> void:
	var cases: Array = [["pistol", -1, false, [], []], ["ak", 4, false, [], []], ["ak", 3, true, [], ["heavy_handed"]], ["raygun", 4, true, [], []]]
	for c: Array in cases:
		var rig := SimRig.new()
		rig.sim.message(rig.p, {"t": "dev", "cmd": "give", "w": c[0], "tier": c[1], "pap": c[2], "mods": c[3]})
		for g: String in c[4]:
			rig.sim.message(rig.p, {"t": "dev", "cmd": "glow", "id": g})
		var w: Dictionary = rig.p.weapons[rig.p.cur]
		eq(w["id"], c[0], "the gun in my hands")
		var sources: Array[String] = []
		sources.assign(rig.p.stats.sources)
		var calc: Dictionary = Calc.weapon(w, sources)
		var real: Array = _dealt(rig)
		near(calc["body"], real[0], 0.01, "%s body %s" % [c[0], c])
		near(calc["head"], real[1], 0.01, "%s head %s" % [c[0], c])
		rig.done()

func test_every_weapon_has_numbers() -> void:
	for id: String in Data.t("weapons"):
		var calc: Dictionary = Calc.weapon({"id": id, "tier": Guns.native_tier(id), "pap": false, "el": "", "mods": [], "sig": false})
		ok(calc["body"] >= 0.0 and calc["rpm"] > 0.0 and calc["mag"] > 0, "numbers for " + id)
		ok(is_finite(calc["sustained_dps"]) and calc["sustained_dps"] <= calc["burst_dps"] + 0.001, "dps of " + id)

func test_kill_time_counts_reloads() -> void:
	eq(Calc.kill_time(100.0, 50.0, 0.5, 8, 2.0), [2, 0.5], "two shots")
	var long: Array = Calc.kill_time(1000.0, 100.0, 0.5, 4, 2.0)
	eq(long[0], 10, "shots")
	near(long[1], 9 * 0.5 + 2 * 1.5, 0.001, "two reloads")

func test_box_tiers_add_up() -> void:
	for r: int in [1, 10, 30]:
		var sum: float = 0.0
		for v: float in Calc.box_tiers("ak", r, 1.0).values():
			sum += v
		near(sum, 1.0, 0.0001, "tier chances in round %d" % r)
