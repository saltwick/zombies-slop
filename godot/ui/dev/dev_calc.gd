extends RefCounted
## Numbers the dev pages show, made with the game's own code: WeaponSlot for handling, Guns and Stats for damage
## in the order of sim/damage.gd (tests/test_dev_calc.gd holds them to the real resolver).

## inst: {id, tier, pap, el, mods, sig}; player: effect source ids (perk:, glow:, glove:, up:).
static func weapon(inst: Dictionary, player: Array[String] = []) -> Dictionary:
	var d: Dictionary = Guns.def(inst["id"])
	var slot: WeaponSlot = WeaponSlot.make(inst, player)
	var mine := Stats.new()
	mine.rebuild(player)
	var own := Stats.new()
	own.rebuild(Guns.sources(inst))
	var tags: PackedStringArray = Guns.tags(inst)
	for el: String in ["fire", "ice", "shock"]:
		if not tags.has(el) and own.value("tag_" + el, mine.value("tag_" + el, 0.0, tags), tags) > 0.0:
			tags.append(el)
	var body: float = float(d.get("dmg", 0)) * Guns.damage_mult(inst)
	var more: float = own.value("damage", mine.value("damage", body, tags), tags)
	body = body if more == body else Stats.limit("damage", more, body)
	var base_head: float = float(d.get("head", 1.0))
	var mult: float = maxf(0.01, Stats.limit("head_mult", own.value("head_mult", mine.value("head_mult", base_head, tags), tags), base_head))
	var shot: float = body * slot.pellets
	var cycle: float = slot.capacity * slot.gap + slot.reload_time
	return {
		"body": body, "head": body * mult, "head_mult": mult, "pellets": slot.pellets, "gap": slot.gap, "rpm": 60.0 / slot.gap,
		"mag": slot.capacity, "reserve": slot.reserve_max, "reload": slot.reload_time, "pierce": slot.pierce, "spread": slot.spread,
		"recoil": slot.recoil, "range": float(d.get("range", 0)), "shot": shot, "burst_dps": shot / slot.gap,
		"sustained_dps": shot * slot.capacity / cycle, "tags": tags,
		"hooks": _hooks(player + Guns.sources(inst)),
	}

static func _hooks(sources: Array) -> Array:
	var out: Array = []
	for src: String in sources:
		for e: Dictionary in Effects.of(src):
			if e.has("hook"):
				out.append([src, e])
	return out

## Health of a zombie type in a round, the way sim.add_zombie and the boss modules set it.
static func zombie_hp(diff: Difficulty, type: String, r: int, players: int) -> float:
	match type:
		"boss":
			return diff.boss_hp(r, players)
		"llama":
			return diff.llama_hp(r, players)
		"heart":
			return roundf(diff.boss_hp(r, players) * float(Data.t("boss").get("heart_hp", 0.05)))
	return maxf(1.0, roundf(diff.zombie_hp(r) * float(Data.row("zombies", type).get("hp", 1.0))))

## [shots, seconds] to take `hp` with `shot` damage per trigger pull.
static func kill_time(hp: float, shot: float, gap: float, mag: int, reload: float) -> Array:
	if shot <= 0.0:
		return [0, INF]
	var shots: int = maxi(1, ceili(hp / shot - 0.00001))
	var reloads: int = (shots - 1) / maxi(1, mag)
	return [shots, (shots - 1) * gap + reloads * maxf(0.0, reload - gap)]

## Chance of each box tier above native in a round: [p0, p1, p2, p3], as sim/box.gd rolls it.
static func box_bonus(round_: int, luck: float) -> Array:
	var cfg: Dictionary = Data.t("economy").get("box", {})
	var plus: Array = [0.0, 0.0, 0.0]
	for row: Dictionary in cfg.get("tier_bonus", []):
		if int(row["from"]) <= maxi(1, round_):
			plus = row["plus"]
	var k: float = 1.0 + maxf(0.0, luck) * float(cfg.get("luck_bonus", 0.5))
	var out: Array = [0.0, 0.0, 0.0, 0.0]
	var share: float = 0.0
	for n: int in [3, 2, 1]:
		var p: float = minf(float(plus[n - 1]) * k, 1.0 - share)
		out[n] = p
		share += p
	out[0] = 1.0 - share
	return out

## Tier -> chance for one gun from the box, after the cap.
static func box_tiers(weapon_id: String, round_: int, luck: float) -> Dictionary:
	var native: int = Guns.native_tier(weapon_id)
	var cap: int = maxi(native, E.TIERS.find(str(Data.t("economy").get("box", {}).get("tier_max", "unreal"))))
	var bonus: Array = box_bonus(round_, luck)
	var out: Dictionary = {}
	for n: int in 4:
		if bonus[n] > 0.0:
			var t: String = E.TIERS[mini(native + n, cap)]
			out[t] = float(out.get(t, 0.0)) + float(bonus[n])
	return out

## {id: chance} of a {id: weight} table.
static func shares(weights: Dictionary) -> Dictionary:
	var sum: float = 0.0
	for k: Variant in weights:
		sum += float(weights[k])
	var out: Dictionary = {}
	for k: Variant in weights:
		out[k] = float(weights[k]) / sum if sum > 0.0 else 0.0
	return out

static func pct(v: float) -> String:
	if v <= 0.0:
		return "-"
	return "%d%%" % roundi(v * 100.0) if v >= 0.0995 else "%.1f%%" % (v * 100.0)
