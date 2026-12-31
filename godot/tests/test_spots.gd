extends TestCase
## Buying without a menu: what stands where (core/spots.gd) and the host's side of it (sim/stations.gd). What an altar sells: tests/test_magic_rules.gd.

func _map() -> Dictionary:
	var m: Dictionary = SimRig.flat_map()
	m["items"] = [{"id": "a_fire", "kind": "altar", "school": "fire", "x": 21, "z": 20, "facing": 0}, {"id": "a_ice", "kind": "altar", "school": "ice", "x": 21, "z": 21},
		{"id": "a_toon", "kind": "altar", "school": "toon", "x": 21, "z": 19}, {"id": "tutor", "kind": "tutor", "x": 20, "z": 19}, {"id": "bench", "kind": "bench", "x": 20, "z": 21}]
	return m

func _shop(players: int = 1) -> MagicRig:
	var r := MagicRig.new(players)
	r.sim.grid = MapGrid.compile(_map())
	r.sim.nav.setup(r.sim.grid)
	for q: SimPlayer in r.sim.players.values():
		q.points = 100000
		q.pos = Vector3(41, 0, 41)
	return r

func _spots(r: MagicRig, id: String, q: SimPlayer = null) -> Array[Dictionary]:
	var who: SimPlayer = q if q else r.p
	return Spots.of(r.sim.grid.items[id], r.sim.G, (r.sim.module("stations") as Stations).me_of(who), who.stats)

func _press(r: MagicRig, id: String, i: int, more: Dictionary = {}, q: SimPlayer = null) -> void:
	r.run(0.3)
	r.sim.message(q if q else r.p, {"t": "use", "id": id, "spot": i}.merged(more))

func test_the_tutor_teaches_everything() -> void:
	var track: Dictionary = Spots.tracks("blip")[0]
	var have: Dictionary = {"spells": [], "ups": []}
	for want: String in track["ups"]:
		eq(Spots.next_on("blip", track, have), want, want + " comes up when its turn is")
		have["ups"].append(want)
	eq(Spots.next_on("blip", track, have), "", "and then it is finished")
	var seen: Array = (track["ups"] as Array).duplicate()
	var all: Array = AbilityRules.tree("blip").keys().filter(func(k: String) -> bool: return not k.begins_with("_"))
	seen.sort()
	all.sort()
	eq(seen, all, "every upgrade exactly once")

func test_short_texts() -> void:
	var rows: Array[Dictionary] = []
	for table: String in ["spells", "mods"]:
		for id: String in Data.t(table):
			if Data.t(table)[id] is Dictionary and Data.row(table, id).has("name"):
				rows.append(Data.row(table, id))
	rows.append_array(AbilityRules.tree("blip").values().filter(func(v: Variant) -> bool: return v is Dictionary))
	for r: Dictionary in rows:
		var s: String = UiData.fill(r, "short")
		ok(s != "" and not s.contains("{") and s.split(" ").size() <= 7, "%s: '%s'" % [r["name"], s])

func test_tutor() -> void:
	var r: MagicRig = _shop()
	var s: Array[Dictionary] = _spots(r, "tutor")
	eq([s.size(), s[0]["id"], s[0]["cost"]], [1, "far", 1500], "one thing: the next trick for Blip")
	_press(r, "tutor", 0, {"want": "far"})
	eq([r.p.schools["blip"]["ups"], r.p.points], [["far"], 98500], "one press, sold")
	eq(SimRig.events(r.read(), "spot")[0]["got"], "far", "told")
	_press(r, "tutor", 0, {"want": "far"})
	eq(r.p.points, 98500, "a second press that was on its way buys nothing else")
	for i: int in 9:
		_press(r, "tutor", 0)
	eq([_spots(r, "tutor")[0]["what"], r.p.schools["blip"]["ups"].size()], ["done", 8], "all of it, and then nothing more to sell")
	r.done()

func test_bench() -> void:
	var r: MagicRig = _shop()
	r.sim.G["power"] = false
	eq(_spots(r, "bench")[1]["why"], "power", "nothing without power")
	_press(r, "bench", 1)
	eq(r.p.points, 100000, "and nothing sold")
	r.sim.G["power"] = true
	r.sim.give_weapon(r.p, "ak")
	r.sim.touch_state()
	var s: Array[Dictionary] = _spots(r, "bench")
	eq(s.map(func(q: Dictionary) -> String: return q["what"]), ["ammo", "tier", "mod", "mod"], "left to right")
	var tier: int = r.p.weapon()["tier"]
	_press(r, "bench", 1)
	eq(r.p.weapon()["tier"], tier + 1, "one better")
	_press(r, "bench", 3, {"want": s[3]["id"]})
	eq(r.p.weapon()["mods"], [s[3]["id"]], "the mod that was on show")
	_press(r, "bench", 3, {"want": s[3]["id"]})
	eq(r.p.weapon()["mods"].size(), 1, "not twice")
	var row: Dictionary = WorldState.player_row(r.sim, r.p)
	eq(row["bench"]["ak"], [_spots(r, "bench")[2]["id"], _spots(r, "bench")[3]["id"]], "everybody's own table goes out with the state")
	r.p.weapon()["tier"] = E.TIERS.size() - 1
	eq(_spots(r, "bench")[1]["why"], "top", "the end of it")
	r.done()

## "there should be a way to replace a current mod"
func test_swap_a_mod() -> void:
	var r: MagicRig = _shop()
	r.sim.G["power"] = true
	r.sim.give_weapon(r.p, "m60")
	r.sim.touch_state()
	for i: int in 2:
		_press(r, "bench", 2)
	var mods: Array = r.p.weapon()["mods"]
	eq(mods.size(), Guns.slots_of(r.p.weapon(), r.p.stats), "full")
	var s: Dictionary = _spots(r, "bench")[2]
	eq([s["ok"], s["swap"]], [true, mods], "a full gun may swap")
	var was: Array = mods.duplicate()
	var points: int = r.p.points
	_press(r, "bench", 2, {"slot": 1, "want": s["id"]})
	eq(mods, [was[0], s["id"]], "the second one went")
	eq(points - r.p.points, s["cost"], "for the price on it")
	s = _spots(r, "bench")[3]
	_press(r, "bench", 3, {"want": s["id"]})
	eq(mods, [s["id"], (mods as Array)[1]], "F: the first one goes")
	was = mods.duplicate()
	points = r.p.points
	for bad: Variant in [2, 99]:
		_press(r, "bench", 2, {"slot": bad})
	eq([mods, r.p.points], [was, points], "no such mod, nothing sold")
	r.run(1.0)
	r.sim.message(r.p, {"t": "bench", "id": "bench", "what": "mod", "i": 0, "slot": 1})
	eq([mods[0], mods[1] == was[1], mods.size()], [was[0], false, 2], "the page can do it too")
	r.done()

func test_luck_brings_the_other_mod() -> void:
	var r: MagicRig = _shop()
	r.sim.G["power"] = true
	var both: int = 0
	for i: int in 40:
		r.p.weapons = [Guns.fresh("ak")]
		r.p.cur = 0
		r.p.points = 100000
		r.grant(r.p, [{"stat": "luck", "add": 1}])
		_press(r, "bench", 2)
		both += int(r.p.weapon()["mods"].size() == 2)
	ok(both > 5 and both < 25, "about a third of the time: %d of 40" % both)
	r.done()

func test_who_may_not() -> void:
	var r: MagicRig = _shop(2)
	var q: SimPlayer = r.sim.players[2]
	var blip: Callable = func(w: SimPlayer) -> Array: return (w.schools.get("blip", {}) as Dictionary).get("ups", [])
	r.p.points = 1400
	_press(r, "tutor", 0)
	eq([blip.call(r.p), r.p.points], [[], 1400], "too poor")
	r.p.points = 50000
	r.p.pos = Vector3(41, 0, 55)
	_press(r, "tutor", 0)
	eq(blip.call(r.p), [], "too far")
	r.p.pos = Vector3(41, 0, 41)
	r.sim.module("players").call("_go_down", r.p)
	_press(r, "tutor", 0)
	eq(blip.call(r.p), [], "on the floor")
	r.sim.get_up(r.p, null)
	r.run(0.5)
	r.sim.message(r.p, {"t": "use", "id": "tutor", "spot": 0})
	r.sim.message(q, {"t": "use", "id": "tutor", "spot": 0})
	eq([r.p.points, q.points], [48500, 98500], "both paid")
	eq([blip.call(r.p), blip.call(q)], [["far"], ["far"]], "two at one tutor at the same moment")
	for bad: Variant in [-1, 3, 99, "1", null, 0.5]:
		r.run(0.2)
		r.sim.message(r.p, {"t": "use", "id": "tutor", "spot": bad, "want": 5})
	r.sim.message(r.p, {"t": "plan", "up": 5})
	r.sim.message(r.p, {"t": "order", "a": "x", "b": 9})
	r.done()

func test_plan() -> void:
	var r: MagicRig = _shop()
	r.sim.message(r.p, {"t": "plan", "up": "decoy", "on": true})
	eq(_spots(r, "tutor")[0]["id"], "decoy", "my wish comes first")
	r.sim.message(r.p, {"t": "plan", "up": "splat", "on": true})
	eq(_spots(r, "tutor")[0]["id"], "elbows", "what it needs comes before it")
	r.sim.message(r.p, {"t": "plan", "up": "splat", "on": false})
	eq(_spots(r, "tutor")[0]["id"], "far", "changed my mind")
	r.done()

## Two guns change places, the one in my hand stays there, on the host and on my screen.
func test_gun_order() -> void:
	var r: MagicRig = _shop()
	r.run(0.1)
	r.p.weapons = [Guns.fresh("pistol"), Guns.fresh("ak"), Guns.fresh("smg")]
	r.p.cur = 0
	var mine := WeaponSlots.new()
	var ids: Callable = func() -> Array: return r.p.weapons.map(func(w: Dictionary) -> String: return w["id"])
	mine.sync({"weapons": r.p.weapons, "cur": r.p.cur}, false)
	r.sim.message(r.p, {"t": "order", "a": 0, "b": 2})
	eq(ids.call(), ["smg", "ak", "pistol"], "swapped")
	mine.sync({"weapons": r.p.weapons, "cur": r.p.cur}, false)
	eq(mine.active().id, "pistol", "still in my hand")
	r.sim.message(r.p, {"t": "order", "a": 0, "b": 7})
	r.sim.G["quiet"] = false
	r.sim.message(r.p, {"t": "order", "a": 0, "b": 1})
	eq(ids.call(), ["smg", "ak", "pistol"], "not a slot I do not have, and not while they are coming")
	r.done()

## Spells change keys whenever I like, also into an empty place, and their wait goes with them.
func test_spell_order() -> void:
	var r: MagicRig = _shop()
	r.p.spells.assign(["fireball", "thunder", ""])
	r.sim.refresh_stats(r.p)
	r.sim.G["quiet"] = false
	var swap: Callable = func(a: int, b: int) -> Array:
		r.sim.message(r.p, {"t": "order", "spells": true, "a": a, "b": b})
		return Array(r.p.spells)
	eq(swap.call(0, 1), ["thunder", "fireball", ""], "in the middle of a round")
	eq(swap.call(0, 2), ["", "fireball", "thunder"], "into the empty place")
	for bad: Array in [[0, 1], [1, 3], [-1, 1], [1, 1]]:
		eq(swap.call(bad[0], bad[1]), ["", "fireball", "thunder"], "nothing to move: %s" % [bad])
	r.done()

func test_quiet() -> void:
	var r: MagicRig = _shop()
	r.run(0.1)
	ok(Rules.quiet(r.sim.G), "between rounds")
	r.sim.G["inter"] = 0.0
	var st: Stations = r.sim.module("stations")
	r.sim.G["left"] = 2
	st.tick(0.05)
	ok(not Rules.quiet(r.sim.G), "two to go")
	r.sim.G["left"] = 1
	st.tick(0.05)
	ok(Rules.quiet(r.sim.G), "the last one")
	r.dummy(Vector3(50, 0, 50), 100.0, "llama")
	r.sim.G["left"] = 1
	st.tick(0.05)
	ok(not Rules.quiet(r.sim.G), "not when that is the llama")
	r.sim.zombies.clear()
	r.sim.G["quest"]["step"] = 5
	st.tick(0.05)
	ok(not Rules.quiet(r.sim.G), "nor with the boss")
	r.done()
