extends TestCase
## Normal must be the browser game up to round 12, then steeper; the knobs and the editor surface must work.

const PARITY := 12

func _golden() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/original/curves.json"))

func test_normal_matches_browser_tables_to_round_12() -> void:
	var d := Difficulty.make("normal")
	var g: Dictionary = _golden()
	for r: int in range(1, PARITY + 1):
		var row: Dictionary = g[str(r)]
		eq(d.zombie_hp(r), float(row["hp"]), "hp r%d" % r)
		eq(d.dummies(r), int(row["dummies"]), "dummies r%d" % r)
		eq(d.llama_round(r), bool(row["llama"]), "llama r%d" % r)
		for p: Dictionary in row["n"]:
			var n: int = int(p["players"])
			var at: String = "r%d n%d" % [r, n]
			eq(d.count(r, n), int(p["total"]), "count " + at)
			eq(d.alive_cap(r, n), int(p["alive"]), "alive " + at)
			eq(d.brutes(r, n), int(p["brutes"]), "brutes " + at)
			eq(d.boss_hp(r, n), float(p["bossHp"]), "boss " + at)
			eq(d.llama_hp(r, n), float(p["llamaHp"]), "llama " + at)

func test_normal_matches_browser_formulas_to_round_12() -> void:
	var d := Difficulty.make("normal")
	for r: int in range(1, PARITY + 1):
		near(d.zombie_speed(r, "walker"), 1.0 + minf(0.6, (r - 1) * 0.08) + minf(0.25, maxf(0.0, r - 12) * 0.02), 0.00001, "walker r%d" % r)
		near(d.zombie_speed(r, "runner"), 1.0 + minf(0.34, r * 0.011), 0.00001, "runner r%d" % r)
		eq(d.zombie_speed(r, "brute"), 1.0, "brutes never speed up")
		eq(d.special(r), "hound" if r % 5 == 0 else "", "special r%d" % r)
		var spit: float = 0.0 if r < 7 else minf(0.2, 0.06 + (r - 7) * 0.01)
		var run: float = clampf((r - 2) / 7.0, 0.0, 1.0)
		var m: Dictionary = d.mix(r, 4)
		near(m["spitter"], spit, 0.00001, "spitter r%d" % r)
		near(m["runner"], (1.0 - spit) * run, 0.00001, "runner share r%d" % r)
		near(m["walker"] + m["runner"] + m["spitter"] + m["hound"], 1.0, 0.00001, "mix adds up r%d" % r)
		for n: int in [1, 4, 8]:
			near(d.spawn_interval(r, n), maxf(0.16, 2.2 * pow(0.92, r) / (1.0 + (n - 1) * 0.22)), 0.00001, "interval r%d n%d" % [r, n])
			eq(d.hounds(r, n), mini(6 + n * 4 + r, 70), "hounds r%d n%d" % [r, n])

## Sam, 2026-12-30: "way too much damage at round 4, its like 3 hits to kill you". The browser game took 3 from round 1 on.
func test_hits_a_new_player_survives() -> void:
	var d := Difficulty.make("normal")
	var hits: Array = [1, 4, 5, 6, 9, 10, 12].map(func(r: int) -> int: return ceili(100.0 / roundf(float(Data.row("zombies", "walker")["dmg"]) * d.zombie_dmg(r)))) # a blow is a whole number
	eq(hits, [6, 5, 5, 4, 4, 3, 3], "hits of a normal zombie until 100 health are gone, rounds 1 4 5 6 9 10 12")
	near(d.zombie_dmg(12), 1.2, 0.05, "by round 12 as hard as before")

func test_steeper_after_round_12() -> void:
	var d := Difficulty.make("normal")
	ok(d.zombie_hp(20) > 950.0 * pow(1.118, 11) * 1.4, "hp at 20 well above the browser game")
	ok(d.count(25, 4) > 102, "count past the old cap of a 4 player wave")
	ok(d.alive_cap(30, 1) > 32, "solo crowd grows")
	eq(d.alive_cap(45, 4), 150, "4 players reach the renderer limit late")
	eq(d.alive_cap(30, 8), 150, "8 players reach it sooner")
	ok(d.alive_cap(45, 2) < 150, "2 players do not")
	ok(d.mix(25, 1)["hound"] > 0.0, "hounds join late waves")
	for n: int in [1, 4, 8]:
		for name: String in ["zombie_hp", "count", "alive_cap", "boss_hp", "llama_hp", "zombie_dmg"]:
			var c: PackedFloat32Array = d.curve(name, n)
			eq(c.size(), 60, "curve length")
			var bad: int = 0
			for i: int in range(1, c.size()):
				bad += 1 if c[i] < c[i - 1] else 0
			eq(bad, 0, "%s n%d never falls" % [name, n])

## The model of docs/DIFFICULTY.md: average bullet damage of a gun bought on a sensible schedule.
func _reference_power(r: int) -> float:
	var steps: Array = [[1, 56.0], [5, 120.0], [8, 240.0], [10, 360.0], [12, 436.0], [14, 1850.0], [18, 3130.0], [24, 5460.0], [30, 5900.0], [35, 6200.0]]
	var p: float = 0.0
	for s: Array in steps:
		if r >= int(s[0]):
			p = float(s[1])
	return p

func test_bullets_to_kill_stay_in_band() -> void:
	var d := Difficulty.make("normal")
	for r: int in range(1, 36):
		var bullets: float = d.zombie_hp(r) * 0.9 / _reference_power(r) # runners have 0.9 of round hp
		ok(bullets >= 0.8 and bullets <= 8.0, "r%d takes %.1f bullets" % [r, bullets])

func test_ramp_shifts_everything() -> void:
	var a := Difficulty.make("normal")
	var b := Difficulty.make("normal", {"ramp": 1.5})
	ok(b.zombie_hp(9) > a.zombie_hp(9), "hp")
	ok(b.zombie_dmg(9) > a.zombie_dmg(9), "dmg")
	ok(b.zombie_speed(5) > a.zombie_speed(5), "speed")
	ok(b.count(9, 2) > a.count(9, 2), "count")
	ok(b.alive_cap(15, 2) > a.alive_cap(15, 2), "alive")
	ok(b.spawn_interval(9, 2) < a.spawn_interval(9, 2), "interval")
	ok(b.mix(5, 1)["runner"] > a.mix(5, 1)["runner"], "mix")
	ok(b.brutes(5, 1) > a.brutes(5, 1), "brutes")
	ok(b.boss_hp(9, 1) > a.boss_hp(9, 1), "boss")
	ok(b.tier_luck(9) > a.tier_luck(9), "tier luck")
	eq(b.zombie_hp(1), a.zombie_hp(1), "round 1 is round 1")

func test_master_knobs() -> void:
	var a := Difficulty.make("normal")
	var b := Difficulty.make("normal", {"toughness": 2.0, "cruelty": 0.5, "pressure": 1.5, "offset": 0.0})
	eq(b.zombie_hp(8), a.zombie_hp(8) * 2.0, "toughness")
	near(b.zombie_dmg(8), a.zombie_dmg(8) * 0.5, 0.00001, "cruelty")
	ok(b.count(8, 1) > a.count(8, 1) and b.alive_cap(8, 1) > a.alive_cap(8, 1), "pressure on numbers")
	near(b.spawn_interval(8, 1), a.spawn_interval(8, 1) / 1.5, 0.00001, "pressure on speed")
	eq(Difficulty.make("normal", {"pressure": 3.0}).alive_cap(40, 8), 150, "hard limit holds under pressure")

func test_presets_are_ordered_in_difficulty() -> void:
	var ids: Array = Difficulty.presets().map(func(p: Dictionary) -> String: return p["id"])
	eq(ids, ["casual", "normal", "overtime"], "lobby order")
	var c := Difficulty.make("casual")
	var n := Difficulty.make("normal")
	var o := Difficulty.make("overtime")
	for r: int in [1, 6, 12, 20, 30]:
		for name: String in ["zombie_hp", "zombie_dmg", "count", "alive_cap"]:
			var i: int = r - 1
			ok(c.curve(name, 4)[i] <= n.curve(name, 4)[i] and n.curve(name, 4)[i] <= o.curve(name, 4)[i], "%s r%d ordered" % [name, r])
	eq(c.income(3), 1.15, "casual overrides one curve")
	eq(c.data["curves"]["zombie_hp"], n.data["curves"]["zombie_hp"], "and inherits the rest")

func test_describe_and_set_knob() -> void:
	var d := Difficulty.make("normal")
	var knobs: Array[Dictionary] = d.describe()
	ok(knobs.size() > 100, "lists every knob")
	for k: Dictionary in knobs:
		ok(k["min"] <= k["value"] and k["value"] <= k["max"] and k["step"] > 0.0, "range of " + str(k["path"]))
		ok(k["label"] != "" and k["unit"] != "" and k["desc"] != "", "words for " + str(k["path"]))
		ok(d.set_knob(k["path"], k["value"]), "settable " + str(k["path"]))
	ok(d.set_knob("zombie_hp.segments.1.exp", 1.2), "set a segment")
	ok(d.zombie_hp(12) > 1328.0, "and it takes effect")
	ok(d.set_knob("count.min", 3.0), "a curve can gain a floor")
	ok(not d.set_knob("count.banana", 1.0) and not d.set_knob("nope.base", 1.0) and not d.set_knob("zombie_hp.segments.9.exp", 1.0), "unknown paths refused")
	for name: String in Difficulty.NAMES + (["special", "llama"] as Array[String]):
		var words: String = d.explain(name)
		ok(words.length() > 20 and not words.contains("%") and not words.contains("<"), "explains " + name)

func test_save_round_trip_keeps_inheritance() -> void:
	var d := Difficulty.make("casual")
	eq(d.to_dict()["curves"].keys().size(), 3, "untouched preset saves only its overrides")
	d.set_knob("toughness", 0.5)
	d.set_knob("count.per_player", 0.6)
	var path := "user://difficulty_test.json"
	eq(d.save(path), OK, "saved")
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	eq(file["casual"]["inherits"], "normal", "still inherits")
	eq(file["casual"]["toughness"], 0.5, "master saved")
	eq(file["casual"]["curves"]["count"], {"per_player": 0.6}, "only the changed field")
	eq(Difficulty._resolve(file, "casual")["curves"], d.data["curves"], "reloads to the same curves")
	eq(file["normal"]["curves"]["zombie_hp"]["segments"][3]["exp"], 1.14, "other presets untouched")
	DirAccess.remove_absolute(path)

func test_save_keeps_the_layout_of_the_file() -> void:
	var was: String = FileAccess.get_file_as_string(Difficulty.PATH)
	var d := Difficulty.make("normal")
	eq(d.to_json(), was, "nothing changed, not one line differs")
	d.set_knob("toughness", 1.5)
	d.set_knob("count.per_player", 0.6)
	var now: PackedStringArray = d.to_json().split("\n")
	var before: PackedStringArray = was.split("\n")
	eq(now.size(), before.size(), "as many lines as before")
	var changed: int = 0
	for i: int in mini(now.size(), before.size()):
		if now[i] != before[i]:
			changed += 1
	eq(changed, 2, "one line for each changed knob")

func test_unknown_preset_falls_back() -> void:
	eq(Difficulty.make("_meta").preset, "normal", "meta is not a preset")
