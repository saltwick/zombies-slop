extends TestCase
## Magic is a grenade, not the main weapon: what each spell does to the same crowd, per cast, per mana and for a whole minute, next to guns of that round.
## Prints the table of docs/MAGIC.md, "Numbers". A crowd = ten walkers close together, 8 m away. Unit: health of a walker of that round.

const CROWD := 10
const ROUNDS: Array[int] = [5, 15, 30]
const GUNS := {5: 58.0, 15: 103.0, 30: 55.0}   # kills a minute of the AK people carry by then
const HARMLESS: Array[String] = ["ice_wall", "rush", "ward", "bubble"]          # their worth is not damage

## Health lost by the crowd and by the middle one, and what it cost.
func _measure(spell: String, tricks: Array = [], luck: String = "") -> Dictionary:
	var r := MagicRig.new(1)
	r.p.spells = [spell, ""]
	r.sim.refresh_stats(r.p)
	for t: String in tricks:
		r.trick(r.p, spell, t)
	if luck != "":
		r.p.mem["luck_next"] = luck
	var list: Array[Zom] = []
	for i: int in CROWD:
		var a: float = i * 2.4
		var d: float = 0.0 if i == 0 else 0.75 * sqrt(float(i))
		list.append(r.tank(r.at((3.5 if luck == "mallet" else 8.0) + cos(a) * d, sin(a) * d)))
	var to: Vector3 = list[0].pos
	var before: float = r.magic().ledger(r.p).mana
	r.cast(r.p, spell, to if spell != "chain_lightning" and spell != "fireball" else list[0].chest(), {"at": to, "id": list[0].id})
	var low: float = before
	var row: Dictionary = AbilityRules.numbers(r.p.stats, spell)
	var held: float = float(row["charge"]) + 0.1 if row.has("charge") else 1.1 if spell == "firewall" else 0.1
	var t: float = 0.0
	while t < held: # a wall is drawn across the way, everything else stays on the target
		r.hold(r.p, spell, 0.1, to + (Vector3(0, 0, -3.0 + 6.0 * t / held) if spell == "firewall" else Vector3.UP))
		low = minf(low, r.magic().ledger(r.p).mana)
		t += 0.1
	r.let_go(r.p, spell, to + Vector3.UP)
	for i: int in 24:
		r.run(0.5)
		if i == 0:
			low = minf(low, r.magic().ledger(r.p).mana)
	var all: float = 0.0
	for z: Zom in list:
		all += minf(r.lost(z), 1.2) # more than dead is wasted
	var out: Dictionary = {"all": all, "one": r.lost(list[0]), "mana": maxf(float(row["mana"]), before - low), "cd": float(row.get("nuke_cd", row["cd"]))}
	r.done()
	return out

## Walkers a second that the gun of that round kills, measured with a bot that keeps moving in an endless crowd (tools/balance.sh lab spells, average aim).
func _gun(round_: int) -> float:
	return float(GUNS[round_]) / 60.0

func test_table() -> void:
	var diff: Difficulty = SimRig.new().sim.diff
	var regen: float = AbilityRules.mana_regen(null)
	var rows: Dictionary = {}
	for spell: String in AbilityRules.all_spells():
		if spell in HARMLESS:
			continue
		if spell == "toon_trouble":
			var odds: Dictionary = Data.row("spells", spell)["odds"]
			var a: Dictionary = _measure(spell, [], "anvil")
			var m: Dictionary = _measure(spell, [], "mallet")
			for k: String in ["all", "one"]:
				a[k] = (float(a[k]) * float(odds["anvil"]) + float(m[k]) * float(odds["mallet"])) / 100.0 / (1.0 - pow(float(odds["fizzle"]) / 100.0, 2.0)) # never two fizzles in a row
			rows[spell] = a
		else:
			rows[spell] = _measure(spell)
	rows["fireball, charged"] = _measure("fireball", ["charge"])
	rows["fireball, nuke"] = _measure("fireball", ["charge", "nuke"])
	rows["ice patch, shattering"] = _measure("frost_shot", ["solid", "shatter"])
	rows["chain, ball lightning"] = _measure("chain_lightning", ["ball"])
	rows["holy beam, walking"] = _measure("smite", ["walk"])
	rows["toon trouble, piano"] = _measure("toon_trouble", ["piano"], "anvil")
	print("      | Spell | one target | crowd of %d | per 100 mana | a second, cast all the time | of a gun: round 5 | 15 | 30 |" % CROWD)
	for id: String in rows:
		var q: Dictionary = rows[id]
		var every: float = maxf(q["cd"], float(q["mana"]) / regen)
		var line: String = "      | %s | %.2f | %.1f | %.1f | %.2f |" % [id, q["one"], q["all"], float(q["all"]) / float(q["mana"]) * 100.0, float(q["all"]) / every]
		for n: int in ROUNDS:
			line += " %d%% |" % roundi(float(q["all"]) / every * diff.effect_power(n) / _gun(n) * 100.0)
		print(line)
		ok(float(q["all"]) > 0.3, id + " does something")
		if not id.contains(","):
			if id != "halo": # its fire takes twelve seconds, and only this crowd of dummies stands in it all that time
				ok(float(q["all"]) < 9.5, "%s does not kill a crowd at once: %.1f" % [id, q["all"]])
			ok(float(q["all"]) / every * diff.effect_power(15) < _gun(15) * 1.2, "%s is no main weapon" % id)
	var gamble: float = float(rows["toon_trouble"]["all"]) / float(rows["toon_trouble"]["mana"]) / (float(rows["fireball"]["all"]) / float(rows["fireball"]["mana"]))
	ok(gamble > 1.3 and gamble < 1.8, "the gamble is worth about one and a half Fireballs per mana: %.2f" % gamble)
	print("      guns alone, walkers a second: %s" % ", ".join(ROUNDS.map(func(n: int) -> String: return "round %d %.2f (%d health)" % [n, _gun(n), diff.zombie_hp(n)])))
