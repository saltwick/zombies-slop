extends TourBase
## Guns on screen: every tier bought at the Tinker Bench, the Gun Wash, every mod and every signature, fired with a real trigger.
##   tools/run.sh --scenario=tour_guns --part=bench|wash|mods|sigs|sigs2|sigs3 [--only=id,id]
## Damage is read from the server's `zhit`, which only names zombies still standing: targets are tough ones.

const PARTS := {
	"bench": ["tiers", "bench_mods"],
	"wash": ["wash_common", "wash_epic", "wash_unreal", "wash_bananas", "wash_again"],
	"mods": ["ricochet", "fifth_bang", "last_word", "snack_reload", "vampire", "puddle", "headbanger", "sky_feed", "slow_fat", "crowd_pleaser"],
	"mods2": ["pinata", "bouncer", "nosy", "needle", "hot_sauce", "overtime", "mercy_rule", "jogger", "el_fire", "el_ice", "el_shock"],
	"sigs": ["pistol", "smg", "shotgun", "rifle", "ak", "minigun", "crossbow", "raygun", "goose", "voidstaff"],
	"sigs2": ["blade", "golden", "seeker", "deagle", "bigiron", "p90", "famas", "m60", "awp", "inlaws"],
	"sigs3": ["dualies", "gust", "freezer", "hole", "bees", "shrink", "yeet", "shield", "cards", "violet"],
}
const TOUGH := 25       # round whose zombies survive what is measured

var id: String = ""

func run(_c: Ctx) -> void:
	area = "guns"
	await begin()
	var part: String = Args.text("part", "bench")
	var list: Array = Array(Args.text("only", "").split(",", false))
	if list.is_empty():
		list = PARTS.get(part, [])
	for one: String in list:
		id = one
		await clean()
		await home_again()
		if (PARTS["sigs"] as Array).has(one) or (PARTS["sigs2"] as Array).has(one) or (PARTS["sigs3"] as Array).has(one):
			await call("sig_" + one)
		elif (PARTS["mods"] as Array).has(one) or (PARTS["mods2"] as Array).has(one):
			await call("mod_" + one)
		else:
			await call("_" + one)
	finish_tour()

# ---- shared ----
## Zombies at these spots (metres ahead, to the right), standing still.
func crowd(spots: Array, ty: String = "brute") -> Array[int]:
	var out: Array[int] = []
	await freeze(false) # while everything is stopped a new one stays "spawning", which nothing can hit
	for s: Vector2 in spots:
		out.append(await put(s.x, s.y, ty))
	await freeze()
	await wait(0.2)
	return out

func alive(z: int) -> bool:
	return zed(z) != null and not events("zdie").any(func(e: Dictionary) -> bool: return int(e.get("id", -2)) == z)

## One shot straight down a line of them. They drift a little before they are stopped, aiming at the first would miss the last.
func down_the_line() -> void:
	var w: Weapons = ctx.weapons
	await until(func() -> bool: return w.cd <= 0.0 and not w.reloading, 3.0)
	face(fwd(10.0) + Vector3.UP * 1.2)
	await frames(2)
	mark()
	await shoot()
	await wait(0.5)

## A fresh magazine without waiting for a reload.
func full_mag() -> void:
	var s: WeaponSlot = slot()
	s.mag = s.capacity
	s.reserve = s.reserve_max

## Holds the trigger on a zombie until it is dead. Returns the number of trigger pulls.
func kill(z: int, part: float = 0.55, most: int = 30) -> int:
	var w: Weapons = ctx.weapons
	for i: int in most:
		if not alive(z):
			return i
		await until(func() -> bool: return w.cd <= 0.0 and not w.reloading, 3.0)
		if slot().mag <= 0:
			full_mag()
		aim_at(z, part)
		await frames(2)
		await shoot()
		await wait(0.12)
	return most

func boom_seen(most: float = 1.0) -> bool:
	return await saw("boom", most, func(e: Dictionary) -> bool: return str(e.get("w", "")) == "hook")

func surf_seen(kind: String, most: float = 1.5) -> bool:
	return await saw("surf", most, func(e: Dictionary) -> bool: return str(e.get("kind", "")) == kind)

func my_buff(source: String, stat: String) -> Dictionary:
	for b: Dictionary in ctx.me.get("buffs", []):
		if str(b["id"]) == source and str(b["stat"]) == stat:
			return b
	return {}

func look_forward() -> void:
	face(fwd(8.0) + Vector3.UP * 1.0)

# ---- the Tinker Bench ----
func _bench() -> Dictionary:
	return ctx.grid.items_of("bench")[0]

func _tiers() -> void:
	dev("power")
	await new_round(TOUGH)
	await gun("pistol")
	dev("points", {"n": 200000})
	dev("banana", {"n": 20})
	var base: int = 0
	for step: int in 6:
		await home_again()
		var z: Array[int] = await crowd([Vector2(5.0, 0.0)])
		var dmg: int = await hit_once(z[0])
		if step == 0:
			base = dmg
		var want: float = float(Guns.tier_row(step)["damage"])
		verdict("tier_%s.damage" % E.TIERS[step], base > 0 and absf(float(dmg) / base - want) < 0.06 * want, "%d on a Big Lad, %.2f x common (want %.1f)" % [dmg, float(dmg) / maxi(1, base), want])
		look_forward()
		await wait(0.4)
		await shot("tier_%d_hands" % step)
		if step == 5:
			break
		dev("killall")
		if not await use_item(_bench()):
			report("tier_%s.buy" % E.TIERS[step + 1], "WRONG", "the bench does not open")
			return
		await wait(0.3)
		await shot("tier_%d_bench" % step)
		var had: Array = [int(ctx.me.get("points", 0)), int(ctx.me.get("bananas", 0))]
		var pressed: bool = await press_button("tier")
		await until(func() -> bool: return Guns.tier_of(slot().inst) == step + 1, 1.5)
		verdict("tier_%s.buy" % E.TIERS[step + 1], pressed and Guns.tier_of(slot().inst) == step + 1, "clicked %s, paid %d points and %d bananas" % [pressed, had[0] - int(ctx.me.get("points", 0)), had[1] - int(ctx.me.get("bananas", 0))])
		ctx.hud.shop.close()
		await wait(0.3)
	if await use_item(_bench()):
		await wait(0.3)
		await shot("tier_top_bench")
		verdict("tier_top", ctx.hud.shop.find_child("tier", true, false) == null and find_label(ctx.hud.shop, Data.text("bench_top")), "a bananas gun is offered nothing further")
		ctx.hud.shop.close()

func _bench_mods() -> void:
	dev("power")
	await gun("pistol")
	dev("points", {"n": 200000})
	for i: int in 5:
		if not await use_item(_bench()):
			report("bench_mods", "WRONG", "the bench does not open")
			return
		await until(func() -> bool: return ctx.hud.shop.find_child("mod0", true, false) != null, 2.0)
		var have: int = (slot().inst.get("mods", []) as Array).size()
		await shot("bench_mods_%d" % i)
		if have == Guns.slots_of(slot().inst, ctx.stats):
			verdict("bench_mods.full", ctx.hud.shop.find_child("mod0", true, false) == null and find_label(ctx.hud.shop, Data.text("bench_full")), "%d mods on, the table says full" % have)
			ctx.hud.shop.close()
			return
		var pressed: bool = await press_button("mod%d" % (i % 2))
		await until(func() -> bool: return (slot().inst.get("mods", []) as Array).size() == have + 1, 1.5)
		verdict("bench_mods.buy%d" % (i + 1), pressed and (slot().inst.get("mods", []) as Array).size() == have + 1, "clicked a mod, the gun has %s" % [slot().inst.get("mods", [])])
		ctx.hud.shop.close()
		await wait(0.3)

# ---- the Gun Wash ----
func _wash(weapon: String, tier: int) -> void:
	dev("power")
	await new_round(TOUGH)
	await gun(weapon, tier)
	dev("points", {"n": 200000})
	var z: Array[int] = await crowd([Vector2(6.0, 0.0)])
	var before: int = await hit_once(z[0], 0.55, 1.2)
	dev("killall")
	var name_was: String = UiData.gun_name(slot().inst)
	var mag_was: int = slot().capacity
	if not await use_item(ctx.grid.items_of("machine")[0], false):
		report(id, "WRONG", "no prompt at the machine")
		return
	await wait(1.0)
	await home_again()
	var w: Dictionary = slot().inst
	var epic: bool = Guns.tier_of(w) >= E.TIERS.find("epic")
	z = await crowd([Vector2(6.0, 0.0)])
	var after: int = await hit_once(z[0], 0.55, 1.2)
	await wait(0.3)
	look_forward()
	await shot(id + "_hands")
	var named: String = UiData.name_of("sig", weapon)
	var listed: bool = await tab_shows(UiData.gun_name(w), id + "_tab")
	listed = listed and await tab_shows(named + ": ", "", true) == epic # the trick is listed exactly when it is awake
	var ok: bool = bool(w.get("pap", false)) and bool(w.get("sig", false)) == epic and (str(w.get("el", "")) != "") == (not epic) and listed and after > before * 1.8
	verdict(id, ok, "%s -> %s (%s), damage %d -> %d, mag %d -> %d, %s" % [name_was, UiData.gun_name(w), E.TIERS[Guns.tier_of(w)], before, after, mag_was, slot().capacity,
		"signature '%s'" % named if epic else "element " + str(w.get("el", ""))])

func _wash_common() -> void:
	await _wash("smg", -1)

func _wash_epic() -> void:
	await _wash("minigun", -1)

func _wash_unreal() -> void:
	await _wash("raygun", -1)

func _wash_bananas() -> void:
	await _wash("deagle", 5)

func _wash_again() -> void:
	dev("power")
	await gun("smg")
	dev("points", {"n": 200000})
	var seen: PackedStringArray = []
	for i: int in 3:
		await use_item(ctx.grid.items_of("machine")[0], false)
		await wait(1.0)
		seen.append(str(slot().inst.get("el", "")))
	verdict(id, seen.size() == 3 and seen[0] != seen[1] and seen[1] != seen[2], "elements after three washes: %s" % ", ".join(seen))

# ---- mods ----
func modded(weapon: String, mod: String, tier: int = -1) -> void:
	await gun(weapon, tier, false, [mod])

func mod_ricochet() -> void:
	await new_round(TOUGH)
	await modded("pistol", "ricochet")
	var z: Array[int] = await crowd([Vector2(5.0, -1.0), Vector2(5.0, 1.5)])
	var a: int = await hit_once(z[0])
	await shot(id)
	var b: int = damage_to(z[1])
	verdict(id, b > 0 and absf(float(b) / maxi(1, a) - 0.6) < 0.15, "%d on the target, %d bounced to the neighbour" % [a, b])

func mod_fifth_bang() -> void:
	await new_round(TOUGH)
	await modded("pistol", "fifth_bang")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0), Vector2(5.0, 1.4)])
	var other: Array[int] = []
	for i: int in 5:
		await hit_once(z[0], 0.55, 0.25)
		other.append(damage_to(z[1]))
	await shot(id)
	verdict(id, other[4] > 0 and other.slice(0, 4).max() == 0, "neighbour's damage per shot %s" % [other])

func mod_last_word() -> void:
	await new_round(TOUGH)
	await modded("pistol", "last_word")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)])
	var first: int = await hit_once(z[0])
	slot().mag = 1
	var last: int = await hit_once(z[0])
	verdict(id, last > first * 2.5, "%d with a full magazine, %d with the last bullet" % [first, last])

func mod_snack_reload() -> void:
	await new_round(1)
	await modded("pistol", "snack_reload")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)], "walker")
	slot().mag = 8
	mark()
	var pulls: int = await kill(z[0])
	await wait(0.6)
	verdict(id, slot().mag == 8 - pulls + 3, "8 in the magazine, %d shots, a kill, now %d" % [pulls, slot().mag])

func mod_vampire() -> void:
	await modded("pistol", "vampire", 3)
	var z: Array[int] = await crowd([Vector2(1.0, 0.0)], "walker")
	dev("god")
	await wait(0.15)
	await freeze(false)
	await until(func() -> bool: return int(ctx.me.get("hp", 100)) < 100, 6.0)
	await freeze()
	dev("god")
	await wait(0.15)
	var hp: int = int(ctx.me.get("hp", 100))
	await kill(z[0])
	await wait(0.3)
	var now: int = int(ctx.me.get("hp", 100))
	verdict(id, now >= hp + 8, "health %d, after a kill %d" % [hp, now])

func mod_puddle() -> void:
	await new_round(TOUGH)
	await modded("pistol", "puddle")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)])
	mark()
	for i: int in 6:
		aim_at(z[0])
		await wait(0.2)
		await shoot()
	var ice: bool = await surf_seen("ice")
	await wait(0.4)
	face(zed(z[0]).pos)
	await shot(id)
	verdict(id, ice, "sixth hit left an ice patch: %s" % ice)

func mod_headbanger() -> void:
	await new_round(TOUGH)
	await modded("pistol", "headbanger")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0), Vector2(5.0, 1.6), Vector2(5.0, -1.6)])
	var head: int = await hit_once(z[0], 0.92, 0.15)
	await shot(id)
	await wait(0.3)
	var others: Array = [damage_to(z[1]), damage_to(z[2])]
	await hit_once(z[0], 0.45)
	verdict(id, others[0] > 0 and others[1] > 0 and damage_to(z[1]) == 0, "headshot %d sent %s to two neighbours, a body shot %d" % [head, others, damage_to(z[1])])

func mod_sky_feed() -> void:
	await modded("smg", "sky_feed")
	slot().mag = 5
	face(fwd(6.0) + Vector3.UP * 2.0)
	var was: int = slot().mag
	var most: int = 0
	for i: int in 3:
		keys.tap("jump")
		await wait(1.0)
		most = maxi(most, slot().mag)
	verdict(id, most > was, "magazine %d, after three jumps %d of %d" % [was, most, slot().capacity])

func mod_slow_fat() -> void:
	await new_round(TOUGH)
	await gun("smg")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)])
	var plain: int = await hit_once(z[0])
	var gap: float = slot().gap
	await modded("smg", "slow_fat")
	var fat: int = await hit_once(z[0])
	verdict(id, absf(float(fat) / maxi(1, plain) - 1.8) < 0.2 and slot().gap > gap * 1.4 and slot().bullet_size > 0.2, "damage %d -> %d, gap %.3f -> %.3f s, bullet +%.2f m" % [plain, fat, gap, slot().gap, slot().bullet_size])

func mod_crowd_pleaser() -> void:
	await new_round(TOUGH)
	await modded("pistol", "crowd_pleaser")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)])
	var alone: int = await hit_once(z[0])
	for s: Vector2 in [Vector2(7, 1), Vector2(7, -1), Vector2(8, 0), Vector2(6.5, 2)]:
		await put(s.x, s.y, "brute")
	await freeze()
	var among: int = await hit_once(z[0])
	verdict(id, among > alone * 1.2, "%d alone, %d with four more around" % [alone, among])

func mod_pinata() -> void:
	await new_round(1)
	await modded("golden", "pinata")
	var got: bool = false
	var kills: int = 0
	mark()
	for i: int in 30:
		var z: int = await put(4.0, 0.0)
		await freeze()
		await kill(z)
		kills += 1
		await wait(0.2)
		got = (ctx.G.get("drops", []) as Array).any(func(d: Dictionary) -> bool: return d["kind"] == "candy") or not events("candy").is_empty()
		await freeze(false)
		if got:
			break
	await wait(0.3)
	face(fwd(4.0))
	await shot(id)
	verdict(id, got, "sweets after %d kills: %s" % [kills, got])

func mod_bouncer() -> void:
	await new_round(TOUGH)
	await modded("pistol", "bouncer")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)], "walker")
	var from: Vector3 = zed(z[0]).pos
	await freeze(false)
	for i: int in 3:
		aim_at(z[0])
		await wait(0.2)
		if i == 2:
			from = zed(z[0]).pos
			mark()
		await shoot()
	await wait(0.4)
	var back: float = (zed(z[0]).pos - from).dot(-Basis(Vector3.UP, home_yaw).z)
	verdict(id, back > 0.3, "the third hit (%d damage) threw it %.1f m back" % [damage_to(z[0]), back])

func mod_nosy() -> void:
	await new_round(TOUGH)
	await modded("pistol", "nosy")
	var z: Array[int] = await crowd([Vector2(10.0, 0.0)], "walker")
	var off: Vector3 = zed(z[0]).pos + Vector3.UP * 1.55 + Basis(Vector3.UP, home_yaw).x * 0.75
	face(off)
	mark()
	await shoot()
	await wait(0.5)
	var bent: int = damage_to(z[0])
	await gun("pistol")
	face(off)
	await frames(3)
	mark()
	await shoot()
	await wait(0.5)
	verdict(id, bent > 0 and damage_to(z[0]) == 0, "aimed 0.75 m beside it at 10 m: %d with the mod, %d without" % [bent, damage_to(z[0])])

func mod_needle() -> void:
	await new_round(TOUGH)
	await modded("pistol", "needle")
	var z: Array[int] = await crowd([Vector2(4.0, 0.0), Vector2(6.0, 0.0), Vector2(8.0, 0.0), Vector2(10.0, 0.0)])
	await down_the_line()
	var each: Array = z.map(func(i: int) -> int: return damage_to(i))
	await shot(id)
	verdict(id, each[1] > each[0] and each[2] > each[1] and each[3] == 0, "one bullet on a line of four: %s" % [each])

func mod_hot_sauce() -> void:
	await new_round(TOUGH)
	await modded("pistol", "hot_sauce")
	var z: Array[int] = await crowd([Vector2(4.0, 0.0)])
	for i: int in 4:
		await hit_once(z[0], 0.55, 0.2)
	await wait(0.4)
	aim_at(z[0])
	await shot(id)
	verdict(id, has_status(z[0], "burning"), "burning after the fourth hit: %s" % has_status(z[0], "burning"))

func mod_overtime() -> void:
	await gun("smg")
	var was: Array = [slot().capacity, slot().reload_time]
	await modded("smg", "overtime")
	var now: Array = [slot().capacity, slot().reload_time]
	look_forward()
	await shot(id)
	verdict(id, now[0] == roundi(was[0] * 1.6) and absf(now[1] / was[1] - 1.2) < 0.02, "magazine %d -> %d, reload %.2f -> %.2f s" % [was[0], now[0], was[1], now[1]])

func mod_mercy_rule() -> void:
	await new_round(12)
	await gun("pistol")
	var z: Array[int] = await crowd([Vector2(4.0, 0.0)], "walker")
	var plain: int = await kill(z[0], 0.55, 60)
	await modded("pistol", "mercy_rule")
	z = await crowd([Vector2(4.0, 0.0)], "walker")
	var mercy: int = await kill(z[0], 0.55, 60)
	verdict(id, mercy < plain, "shots to kill a round 12 walker: %d, with the mod %d" % [plain, mercy])

func _walk_speed() -> float:
	await home_again()
	keys.put("move_forward", true)
	await wait(0.6)
	var v: float = ctx.player.mover.flat_speed()
	keys.let_go()
	await wait(0.2)
	return v

func mod_jogger() -> void:
	await gun("smg")
	var was: float = await _walk_speed()
	await modded("smg", "jogger")
	var now: float = await _walk_speed()
	verdict(id, now > was * 1.03 and slot().sprint_fire, "walking %.2f -> %.2f m/s, steady while sprinting %s" % [was, now, slot().sprint_fire])

## An element from the Gun Wash: shoot until it shows.
func _element(el: String, status: String) -> void:
	await new_round(TOUGH)
	await gun("smg")
	dev("give", {"w": "smg", "el": el, "pap": true})
	await wait(0.6)
	var z: Array[int] = await crowd([Vector2(4.0, 0.0), Vector2(4.0, 1.6), Vector2(4.0, -1.6)])
	mark()
	var got: bool = false
	for i: int in 30:
		full_mag()
		aim_at(z[0])
		await shoot()
		await wait(0.1)
		got = has_status(z[0], status) if status != "" else damage_to(z[1]) > 0
		if got:
			break
	aim_at(z[0])
	await shot(id)
	var listed: bool = str(slot().inst.get("el", "")) == el
	verdict(id, got and listed, "%s shows on the zombie: %s" % [status if status != "" else "lightning to the neighbours", got])

func mod_el_fire() -> void:
	await _element("fire", "burning")

func mod_el_ice() -> void:
	await _element("ice", "chilled")

func mod_el_shock() -> void:
	await _element("shock", "")

# ---- signatures ----
## The gun out of the Gun Wash, epic at least.
func sig_gun(weapon: String) -> bool:
	await gun(weapon, maxi(E.TIERS.find("epic"), Guns.native_tier(weapon)), true)
	await until(func() -> bool: return slot().inst.get("sig", false), 1.0)
	if not slot().inst.get("sig", false):
		report(id, "WRONG", "no signature on an epic washed gun")
		return false
	return true

func sig_pistol() -> void:
	await new_round(TOUGH)
	await sig_gun("pistol")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0), Vector2(5.0, 1.6), Vector2(5.0, -1.6)])
	var other: Array[int] = []
	for i: int in 5:
		await hit_once(z[0], 0.55, 0.2)
		other.append(damage_to(z[1]))
	await wait(0.2)
	face(zed(z[0]).pos + Vector3.UP)
	await shot(id)
	verdict(id, other[4] > 0 and other.slice(0, 4).max() == 0 and has_status(z[1], "pinned"), "neighbour per shot %s, pinned %s" % [other, has_status(z[1], "pinned")])

func sig_smg() -> void:
	await new_round(TOUGH)
	await sig_gun("smg")
	var z: Array[int] = await crowd([Vector2(4.0, -0.8), Vector2(4.0, 0.8), Vector2(5.5, 0.0)])
	face(fwd(3.0) + Vector3.UP * 6.0)
	await shoot(1.0)
	await wait(0.3)
	face(zed(z[2]).pos + Vector3.UP)
	mark()
	keys.tap("reload")
	var bang: bool = await boom_seen(4.0) # the burp comes when the reload is done
	await wait(0.15)
	await shot(id)
	await wait(0.4)
	var lit: int = z.filter(func(i: int) -> bool: return has_status(i, "burning")).size()
	verdict(id, bang and lit == 3, "reload after %d bullets: burp %s, %d of 3 burning" % [slot().capacity, bang, lit])

func sig_shotgun() -> void:
	await new_round(60) # so tough that the pellets alone barely show
	await sig_gun("shotgun")
	var z: Array[int] = await crowd([Vector2(3.0, 0.0)])
	await hit_once(z[0])
	var near_hp: int = zed(z[0]).hp
	dev("killall")
	z = await crowd([Vector2(10.0, 0.0)])
	await hit_once(z[0])
	var far_hp: int = zed(z[0]).hp
	verdict(id, near_hp < far_hp - 20 and damage_to(z[0]) > 0, "Big Lad's health after one blast: %d%% from 3 m, %d%% from 10 m" % [near_hp, far_hp])

func sig_rifle() -> void:
	await new_round(TOUGH)
	await sig_gun("rifle")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)])
	var d: Array[int] = []
	for i: int in 4:
		d.append(await hit_once(z[0], 0.92))
	var body: int = await hit_once(z[0], 0.45)
	var again: int = await hit_once(z[0], 0.92)
	verdict(id, d[3] > d[0] * 1.4 and again < d[3], "headshots in a row %s, then body %d, head again %d" % [d, body, again])

func sig_ak() -> void:
	await sig_gun("ak")
	face(fwd(3.0) + Vector3.UP * 1.5)
	await shoot(2.0)
	await wait(0.2)
	mark()
	keys.tap("reload")
	var steam: bool = await surf_seen("steam", 4.0)
	face(fwd(3.0))
	await wait(0.5)
	await shot(id)
	verdict(id, steam, "reload after a long burst let off steam: %s" % steam)

func sig_minigun() -> void:
	await sig_gun("minigun")
	var walk: float = slot().walk
	await new_round(TOUGH)
	var z: Array[int] = await crowd([Vector2(5.0, 0.6)], "walker")
	await freeze(false)
	face(fwd(5.0, -1.5) + Vector3.UP)
	mark()
	var from: Vector3 = zed(z[0]).pos
	keys.put("fire", true)
	var blown: bool = await saw("ring", 6.0)
	await wait(0.2)
	await shot(id)
	keys.put("fire", false)
	var back: float = (zed(z[0]).pos - from).dot(-Basis(Vector3.UP, home_yaw).z) if zed(z[0]) else 0.0
	verdict(id, blown and walk >= 1.0, "twentieth shot blew: %s (walker moved %.1f m), carrying it costs no speed: %.2f" % [blown, back, walk])

func sig_crossbow() -> void:
	await new_round(40)
	await sig_gun("crossbow")
	var z: Array[int] = await crowd([Vector2(7.0, 0.0), Vector2(7.0, 2.0)], "walker")
	await hit_once(z[0], 0.55, 1.0)
	aim_at(z[0])
	await shot(id)
	var down: bool = has_status(z[1], "tripped")
	verdict(id, down, "the one 2 m beside fell over: %s" % down)

func sig_raygun() -> void:
	await new_round(TOUGH)
	await sig_gun("raygun")
	var z: Array[int] = await crowd([Vector2(7.0, 0.0), Vector2(7.0, 2.5)])
	await hit_once(z[0], 0.55, 1.0)
	var chilled: bool = has_status(z[0], "chilled")
	await hit_once(z[0], 0.55, 0.6)
	var ding: bool = await boom_seen(1.0)
	await wait(0.2)
	aim_at(z[0])
	await shot(id)
	verdict(id, chilled and ding and has_status(z[1], "burning"), "first blast chills %s, second goes ding %s, neighbour burns %s" % [chilled, ding, has_status(z[1], "burning")])

func sig_goose() -> void:
	await new_round(TOUGH)
	await sig_gun("goose")
	var z: Array[int] = await crowd([Vector2(8.0, 0.0), Vector2(8.0, 2.0)])
	mark()
	aim_at(z[0])
	await shoot()
	var came: bool = await saw("summon", 3.0, func(e: Dictionary) -> bool: return e.get("what") == "goose")
	await wait(1.2)
	face(zed(z[0]).pos + Vector3.UP * 0.4)
	await shot(id)
	verdict(id, came, "a goose survived the landing: %s" % came)

func sig_voidstaff() -> void:
	await new_round(TOUGH)
	await sig_gun("voidstaff")
	var z: Array[int] = await crowd([Vector2(10.0, 0.0)])
	mark()
	for i: int in 3:
		await hit_once(z[0], 0.55, 0.9)
	var pool: bool = await surf_seen("water", 1.0)
	await wait(0.3)
	face(zed(z[0]).pos)
	await shot(id)
	verdict(id, pool, "third blast left a pool: %s" % pool)

func sig_blade() -> void:
	await sig_gun("blade")
	await crowd([Vector2(1.3, 0.0)], "walker")
	face(fwd(1.3) + Vector3.UP * 1.2)
	mark()
	keys.tap("jump")
	await wait(0.2)
	await shoot()
	var up: bool = await saw("boon", 1.5, func(e: Dictionary) -> bool: return e.get("what") == "launch")
	await wait(0.2)
	await shot(id)
	verdict(id, up, "kill in the air threw me up again: %s (%.1f m up)" % [up, ctx.player.pos.y - home.y])

func sig_golden() -> void:
	await new_round(1)
	await sig_gun("golden")
	var z: Array[int] = await crowd([Vector2(5.0, -1.5), Vector2(5.0, 0.0), Vector2(5.0, 1.5)], "walker")
	mark()
	for one: int in z:
		slot().mag = 1
		await kill(one)
		await wait(0.4)
	var pile: bool = (ctx.G.get("drops", []) as Array).any(func(d: Dictionary) -> bool: return d["kind"] == "coins")
	face(fwd(5.0, 1.5))
	await shot(id)
	verdict(id, pile, "third kill dropped coins: %s" % pile)

func sig_seeker() -> void:
	await sig_gun("seeker")
	var z: Array[int] = await crowd([Vector2(9.0, -0.6), Vector2(9.0, 0.0), Vector2(9.0, 0.6), Vector2(9.6, 0.0)], "walker")
	var mag: int = slot().mag
	mark()
	aim_at(z[1], 0.3)
	await shoot()
	var back: bool = await saw("boon", 3.0, func(e: Dictionary) -> bool: return e.get("what") == "ammo")
	await wait(0.2)
	verdict(id, back and slot().mag >= mag, "one rocket, %d dead, rockets %d -> %d" % [events("zdie").size(), mag, slot().mag])

func sig_deagle() -> void:
	await sig_gun("deagle")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0), Vector2(5.0, 1.8)], "walker")
	mark()
	aim_at(z[0], 0.92)
	await frames(2)
	await shoot()
	var bang: bool = await boom_seen(1.0)
	await shot(id)
	verdict(id, bang, "headshot kill burst: %s" % bang)

func sig_bigiron() -> void:
	await new_round(TOUGH)
	await gun("smg") # something else to draw the handgun from
	await sig_gun("bigiron")
	var iron: int = (ctx.weapons as Weapons).slots.index
	var z: Array[int] = await crowd([Vector2(5.0, 0.0), Vector2(7.0, 0.0), Vector2(9.0, 0.0), Vector2(11.0, 0.0), Vector2(13.0, 0.0)])
	await wait(1.6)
	var calm_one: int = await hit_once(z[0])
	await keys.tap("slot%d" % (2 if iron == 0 else 1))
	await wait(0.8)
	await keys.tap("slot%d" % (iron + 1))
	await wait(0.4)
	await down_the_line()
	var drawn: int = damage_to(z[0])
	var through: int = z.filter(func(i: int) -> bool: return damage_to(i) > 0).size()
	verdict(id, drawn > calm_one * 3 and through == 5, "%d normally, %d just after drawing it, through %d of 5" % [calm_one, drawn, through])

func sig_p90() -> void:
	await new_round(1)
	await sig_gun("p90")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)], "walker")
	mark()
	await kill(z[0])
	var gas: bool = await surf_seen("gas")
	face(fwd(5.0))
	await wait(0.4)
	await shot(id)
	verdict(id, gas, "a kill left bug spray: %s" % gas)

func sig_famas() -> void:
	await sig_gun("famas")
	mark()
	var loaf: bool = false
	for i: int in 10:
		var z: int = await put(5.0, 0.0)
		await freeze()
		await kill(z)
		await freeze(false)
	loaf = await saw("summon", 1.0, func(e: Dictionary) -> bool: return e.get("what") == "bread")
	face(fwd(5.0))
	await wait(0.3)
	await shot(id)
	verdict(id, loaf, "tenth kill left a loaf: %s" % loaf)

func sig_m60() -> void:
	await sig_gun("m60")
	var price := func() -> int: return int(Rules.prompt(ctx.grid.items_of("wallbuy")[1], ctx.G, ctx.me, Data.tables).get("cost", 0))
	var was: int = price.call()
	for i: int in 3:
		var z: int = await put(5.0, 0.0)
		await freeze()
		await kill(z)
		await freeze(false)
	await wait(1.2)
	var now: int = price.call()
	var b: Dictionary = my_buff("sig:m60", "price")
	await tab_shows("x", id + "_tab")
	verdict(id, not b.is_empty() and now < was, "after three kills a wall gun costs %d instead of %d (%s stacks)" % [now, was, b.get("stacks")])

func sig_awp() -> void:
	await new_round(1)
	await sig_gun("awp")
	var z: Array[int] = await crowd([Vector2(10.0, 0.0), Vector2(10.0, 3.0)], "walker")
	await kill(z[0])
	await freeze(false)
	var from: Vector3 = zed(z[1]).pos
	await wait(1.5)
	var went: float = zed(z[1]).pos.distance_to(from) if zed(z[1]) else 99.0
	face(zed(z[1]).pos + Vector3.UP if zed(z[1]) else fwd(10.0))
	await shot(id)
	verdict(id, went < 0.3, "the one beside the body moved %.2f m in 1.5 s" % went)

func sig_inlaws() -> void:
	await sig_gun("inlaws")
	look_forward()
	var from: Vector3 = ctx.player.pos
	await shoot()
	await wait(0.6)
	var back: float = (from - ctx.player.pos).dot(-Basis(Vector3.UP, home_yaw).z)
	verdict(id, back > 0.8, "one shot threw me %.1f m backwards" % back)

func sig_dualies() -> void:
	await new_round(TOUGH)
	await sig_gun("dualies")
	var z: Array[int] = await crowd([Vector2(5.0, -0.8), Vector2(5.0, 0.8)])
	await hit_once(z[0])
	var same: int = await hit_once(z[0])
	var other: int = await hit_once(z[1])
	verdict(id, absf(float(other) / maxi(1, same) - 1.8) < 0.2, "%d on the same zombie, %d on the next one" % [same, other])

func sig_gust() -> void:
	await sig_gun("gust")
	face(fwd(6.0))
	mark()
	await shoot()
	var gas: bool = await surf_seen("gas", 2.5)
	await wait(0.6)
	face(fwd(6.0))
	await shot(id)
	verdict(id, gas, "the gust left gas: %s" % gas)

func sig_freezer() -> void:
	await sig_gun("freezer")
	var z: Array[int] = await crowd([Vector2(6.0, 0.0), Vector2(6.0, 2.0)], "walker")
	await new_round(20)
	z = await crowd([Vector2(6.0, 0.0), Vector2(6.0, 2.0)], "walker")
	var burst: bool = false
	for i: int in 8:
		dev("status", {"id": "frozen", "secs": 8.0})
		await wait(0.2)
		full_mag()
		mark()
		aim_at(z[0])
		await shoot()
		burst = await boom_seen(1.0)
		if burst or zed(z[0]) == null:
			break
	await shot(id)
	verdict(id, burst, "a frozen one broken by the gun burst: %s" % burst)

func sig_hole() -> void:
	await new_round(TOUGH)
	await sig_gun("hole")
	var z: Array[int] = await crowd([Vector2(9.0, 0.0), Vector2(9.0, 2.0)])
	mark()
	aim_at(z[0])
	await shoot()
	await wait(1.5)
	await shot(id + "_open")
	var spat: bool = await boom_seen(8.0)
	await shot(id)
	verdict(id, spat, "the hole spat on closing: %s" % spat)

func sig_bees() -> void:
	await new_round(1)
	await sig_gun("bees")
	var swarms: bool = false
	var kills: int = 0
	mark()
	for i: int in 30:
		var z: int = await put(6.0, 0.0)
		await freeze()
		full_mag()
		await kill(z)
		await wait(0.8)
		kills += 1
		await freeze(false)
		swarms = events("summon").filter(func(e: Dictionary) -> bool: return e.get("what") == "bees").size() > 0
		if swarms:
			break
	face(fwd(6.0))
	await shot(id)
	verdict(id, swarms, "a new swarm after %d kills: %s" % [kills, swarms])

func sig_shrink() -> void:
	await new_round(TOUGH)
	await sig_gun("shrink")
	var z: Array[int] = await crowd([Vector2(4.0, 0.0)], "walker")
	await hit_once(z[0], 0.55, 1.0)
	aim_at(z[0], 0.2)
	await shot(id + "_tiny")
	var tiny: bool = has_status(z[0], "tiny")
	mark()
	face(fwd(10.0))
	keys.put("move_forward", true)
	await wait(1.1)
	keys.let_go()
	await wait(0.4)
	var b: Dictionary = my_buff("sig:shrink", "damage")
	verdict(id, tiny and not b.is_empty(), "shrunk %s, stepped on it, damage buff %s" % [tiny, b.get("mul")])

func sig_yeet() -> void:
	await new_round(TOUGH)
	await sig_gun("yeet")
	await crowd([Vector2(8.0, 0.0)])
	face(fwd(8.0) + Vector3.UP * 0.5)
	await shoot(0.4) # a full one cannot be thrown away
	await wait(0.2)
	mark()
	keys.tap("reload")
	await boom_seen(4.0) # my own bang is drawn here, the ones after it come from the server
	await shot(id)
	await wait(1.5)
	var booms: int = events("boom").size()
	verdict(id, booms >= 2, "after its own bang a thrown gun went off %d more times" % booms)

func sig_shield() -> void:
	await new_round(TOUGH)
	await sig_gun("shield")
	var z: Array[int] = await crowd([Vector2(4.0, 0.0), Vector2(6.0, 0.0), Vector2(8.0, 0.0), Vector2(10.0, 0.0)])
	aim_at(z[3])
	await frames(2)
	mark()
	await shoot()
	await wait(0.35)
	await shot(id)
	await wait(2.0)
	var each: Array = z.map(func(i: int) -> int: # the first blow each took, the lid hits again on the way home
		for e: Dictionary in events("zhit"):
			if int(e.get("id", -2)) == i:
				return int(e.get("n", 0))
		return 0)
	var paid: int = 0
	for e: Dictionary in events("pts"):
		if int(e.get("n", 0)) == 10 and str(e.get("why", "")) == "bonus":
			paid += 1
	verdict(id, each[1] > each[0] and paid >= 1, "lid through four: %s, paid 10 points %d times" % [each, paid])

func sig_cards() -> void:
	await new_round(TOUGH)
	await sig_gun("cards")
	dev("card", {"l": ["monitor", "bunny", "moth", "bill", "mat", "debt", "clamp"]})
	await crowd([Vector2(8.0, 0.0)])
	face(fwd(8.0) + Vector3.UP)
	mark()
	var w: Weapons = ctx.weapons
	for i: int in 4:
		await until(func() -> bool: return w.cd <= 0.0 and not w.reloading, 3.0)
		await shoot()
		await wait(0.9)
	await wait(1.0)
	var all: int = events("card").size()
	var twice: int = events("card").filter(func(e: Dictionary) -> bool: return int(e.get("left", 0)) == -1).size()
	await shot(id)
	verdict(id, twice == 1, "four cards drawn, %d played, the fourth again: %d" % [all, twice])

func sig_violet() -> void:
	await sig_gun("violet")
	face(fwd(6.0))
	mark()
	keys.put("fire", true)
	var fire: bool = await surf_seen("fire", 3.0)
	await wait(0.8)
	await shot(id)
	keys.put("fire", false)
	verdict(id, fire, "the flame left fire on the floor: %s" % fire)
