extends TourBase
## Every glow-up of data/glowups.json in the real client: take it, cause its trigger with real keys, look for the effect, find it on Tab.
##   tools/run.sh --scenario=tour_glow --part=stats|quests|weapons|magic|big|down|friends   (--only=id,id)
## Pictures: .shots/tour_glow/<id>.png

const PARTS := {
	"stats": ["thick_skin", "light_feet", "steady_hands", "heavy_handed", "loud_noises", "coupon_book", "brain_juice", "sharp_objects", "new_customer", "high_ground", "slide_reload", "soft_landing", "glass_ego"],
	"quests": ["double_jump", "frequent_flyer", "bum_rush", "through_everybody", "big_game", "chemistry"],
	"weapons": ["sore_loser_up", "talk_over", "doorman", "long_story", "leg_day", "fat_payload", "weird_flex", "spicy_rounds", "water_cooler", "leftover_damage", "pocket_pistolero", "drive_by", "buffet", "couch_potato", "second_bang", "show_off", "point_out", "class_act", "ugly_duckling"],
	"magic": ["hotter", "cold_feet", "jump_start", "good_vibes", "soft_spot", "bubble_wrap", "hot_landing", "pilot_light", "cold_open", "thunder_thighs", "sin_bin", "flat_rate", "spiky"],
	"big": ["everything_gun", "nepotism", "second_stomach", "moon_boots", "triple_major", "on_the_house", "pet_goose", "undo_button", "hydra_breath", "avalanche", "main_fuse", "divine_delivery", "low_ceiling", "mosh_pit", "savings_account", "crowd_surfer"],
	"down": ["mana_shield", "body_double", "not_today", "sore_loser", "human_bomb"],
	"friends": ["pyramid_scheme", "good_neighbour"],
}

var id: String = ""
var row: Dictionary = {}

func run(_c: Ctx) -> void:
	area = "glow"
	await begin()
	var part: String = Args.text("part", "stats")
	var list: Array = Array(Args.text("only", "").split(",", false))
	if list.is_empty():
		list = PARTS.get(part, [])
	for one: String in list:
		id = one.trim_suffix("_up")
		row = Data.row("glowups", id)
		await clean()
		await home_again()
		if one.ends_with("_up"):
			continue
		if has_method("_" + id):
			await call("_" + id)
		else:
			report(id, "could not trigger", "no check written")
	finish_tour()

# ---- taking ----
func mine(list: Array) -> bool:
	return list.any(func(g: Variant) -> bool: return Effects.base_id(str(g)) == id)

## Takes it, says whether the server and the Tab screen know it.
func take(picture: bool = false) -> void:
	dev("glow", {"id": id})
	var has: bool = await until(func() -> bool: return mine(ctx.me.get("glow", [])), 2.0)
	await wait(0.15)
	var quest: bool = row.has("quest")
	var on: bool = ctx.me.get("fx", []).any(func(s: Variant) -> bool: return str(s).begins_with("glow:" + id))
	var named: bool = await tab_shows(str(row["name"]), id + "_tab" if picture else "")
	if not has or not named or (on == quest and not (row.get("effects", []) as Array).is_empty()):
		report(id + ".take", "WRONG", "taken %s, effects on %s, on Tab %s" % [has, on, named])
	else:
		report(id + ".take", "ok", "taken, %s, listed on Tab" % ("waits for its quest" if quest else "effects on"))

func quest() -> Dictionary:
	for q: Dictionary in ctx.me.get("quests", []):
		if Effects.base_id(str(q["id"])) == id:
			return q
	return {}

func quest_at(n: int, most: float = 2.0) -> bool:
	return await until(func() -> bool: return int(quest().get("n", 0)) >= n, most)

## The rest of a long quest by cheat, then the reward is there.
func finish_quest() -> void:
	mark()
	dev("glow_quest", {"id": id})
	var done: bool = await until(func() -> bool: return bool(quest().get("done", false)), 2.0)
	await wait(0.3)
	verdict(id + ".unlock", done and ctx.me.get("fx", []).has("glow:" + id) and not events("glowquest").is_empty(), "rest by cheat: done %s, effects on, glowquest told" % done)

# ---- measures ----
## Walking speed with the key held.
func walk(secs: float = 0.7) -> float:
	await home_again()
	keys.put("move_forward", true)
	await wait(secs)
	var d: float = ctx.player.mover.flat_speed() # the distance wobbles with the frame the key lands in, the speed does not
	keys.put("move_forward", false)
	await home_again()
	return d

## Highest point of one jump, presses = how often the key goes down on the way.
func jump_height(presses: int = 1) -> float:
	await home_again()
	var from: float = ctx.player.pos.y
	var top: float = from
	var left: int = presses - 1
	var next: float = 0.33
	keys.put("jump", true)
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2200:
		var t: float = (Time.get_ticks_msec() - t0) * 0.001
		if t > 0.06 and keys.down.get("jump", false) and t < next - 0.05:
			keys.put("jump", false)
		if left > 0 and t > next:
			left -= 1
			next += 0.33
			keys.put("jump", true)
		top = maxf(top, ctx.player.pos.y)
		if t > 0.4 and left == 0 and ctx.player.on_ground:
			break
		await get_tree().process_frame
	keys.put("jump", false)
	return top - from

func reload_secs() -> float:
	var w: Weapons = ctx.weapons
	await shoot(0.2)
	await wait(0.3)
	await keys.tap("reload")
	await wait(0.08)
	var secs: float = w.reload_total if w.reloading else 0.0
	await until(func() -> bool: return not w.reloading, 6.0)
	return secs

## One shot into a zombie standing `at` metres ahead, fresh each time.
func dmg_at(at: float, gun_id: String, ty: String = "brute", part: float = 0.55, side: float = 0.0) -> int:
	dev("killall")
	await home_again()
	if ctx.weapons.current != gun_id:
		await gun(gun_id)
	var z: int = await put(at, side, ty)
	await freeze()
	await wait(0.3)
	var n: int = await hit_once(z, part, 0.55)
	await freeze(false)
	return n

func mana_after(secs: float) -> float:
	ctx.player.mana = 0.0
	await wait(secs)
	return ctx.player.mana

func buffed(stat: String) -> Dictionary:
	for b: Dictionary in ctx.me.get("buffs", []):
		if b["id"] == "glow:" + id and b["stat"] == stat:
			return b
	return {}

func learn(spell: String) -> void:
	var mine: Array = ctx.me.get("spells", [])
	dev("spell", {"id": spell, "slot": maxi(0, mine.find(""))})
	await until(func() -> bool: return AbilityRules.knows(ctx.me.get("spells", []), spell), 3.0)
	ctx.abilities.select("x", spell)
	await wait(0.2)

func cast(spell: String, hold_secs: float = 0.08) -> void:
	ctx.abilities.select("x", spell)
	ctx.player.mana = ctx.player.max_mana
	await until(func() -> bool: return ctx.abilities.refuses(spell) == "", 8.0)
	mark()
	keys.put("cast", true)
	await wait(hold_secs)
	keys.put("cast", false)

func blip(ahead: float = 6.0) -> void:
	face(ctx.player.pos + Vector3(-sin(ctx.player.yaw), 0.0, -cos(ctx.player.yaw)) * ahead)
	ctx.player.mana = ctx.player.max_mana
	await wait(0.35)
	keys.put("blip", true)
	await wait(0.2)
	keys.put("blip", false)
	await wait(0.25)

## A crowd that stands still, ids returned.
func crowd(spots: Array, ty: String = "walker") -> Array[int]:
	var out: Array[int] = []
	await freeze(false) # while everything is stopped a new one stays "spawning", which nothing can hit
	for s: Vector2 in spots:
		out.append(await put(s.x, s.y, ty))
	await freeze()
	await wait(0.3)
	return out

## Lets zombies hit me until the test is true. God off for that long only.
func get_hurt(test: Callable, most: float = 12.0, n: int = 1) -> bool:
	dev("god")
	await wait(0.15)
	await freeze(false)
	for i: int in n:
		dev("spawn", {"ty": "walker", "pos": ctx.player.pos + Vector3(-sin(ctx.player.yaw), 0.0, -cos(ctx.player.yaw)) * 1.0 + Vector3(0.35 * i, 0, 0)})
	var ok: bool = await until(test, most)
	await freeze(true)
	dev("god")
	await wait(0.15)
	return ok

# ---- plain numbers ----
func _thick_skin() -> void:
	var was: int = int(ctx.me.get("maxHp", 0))
	await take(true)
	verdict(id, await until(func() -> bool: return int(ctx.me.get("maxHp", 0)) == was + 40, 2.0), "max health %d -> %d" % [was, int(ctx.me.get("maxHp", 0))])

func _light_feet() -> void:
	var was: float = await walk()
	await take()
	var now: float = await walk()
	verdict(id, now > was * 1.04, "walking speed %.2f m/s, then %.2f" % [was, now])

func _steady_hands() -> void:
	await gun("smg")
	var s: WeaponSlot = slot()
	var was: Array = [s.spread, s.recoil, await reload_secs()]
	await take()
	await wait(0.2)
	s = slot()
	var now: Array = [s.spread, s.recoil, await reload_secs()]
	verdict(id, now[0] < was[0] and now[1] < was[1] and now[2] < was[2] * 0.9, "spread %.3f->%.3f recoil %.2f->%.2f reload %.2f->%.2f s" % [was[0], now[0], was[1], now[1], was[2], now[2]])

func _heavy_handed() -> void:
	var was: int = await dmg_at(5.0, "smg")
	await take()
	var now: int = await dmg_at(5.0, "smg")
	verdict(id, absf(now - was * 1.2) <= 2.0, "one smg bullet %d -> %d" % [was, now])

## A grenade into a line of Big Lads: what the best hit one took.
func _grenade_dmg() -> Array[int]:
	dev("killall")
	await home_again()
	var z: Array[int] = await crowd([Vector2(3.5, 0.0), Vector2(6.0, 0.0), Vector2(8.5, 0.0), Vector2(11.0, 0.0), Vector2(13.5, 0.0)], "brute")
	mark()
	face(fwd(5.0))
	keys.put("grenade", true)
	await wait(0.12)
	keys.put("grenade", false)
	await saw("zhit", 5.0)
	await wait(0.4)
	await freeze(false)
	var out: Array[int] = [] # per brute in the line, -1 for one that died (no number to compare)
	for one: int in z:
		out.append(-1 if events("zdie").any(func(e: Dictionary) -> bool: return int(e.get("id", -2)) == one) else damage_to(one))
	return out

func _loud_noises() -> void:
	await new_round(2)
	var was: Array[int] = await _grenade_dmg()
	await take()
	await new_round(2)
	var extra: int = (ctx.weapons as Weapons).slots.extra
	var now: Array[int] = await _grenade_dmg()
	var a: int = 0
	var b: int = 0
	for i: int in was.size():
		if was[i] > 0 and now[i] >= 0:
			a += was[i]
			b += now[i]
	verdict(id, extra == 1 and a > 0 and b > a * 1.1, "grenade into Big Lads %s -> %s, extra grenades %d" % [was, now, extra])

func _coupon_book() -> void:
	var it: Dictionary = ctx.grid.items_of("wallbuy")[1]
	var was: int = int(Rules.prompt(it, ctx.G, ctx.me, Data.tables).get("cost", 0))
	await take()
	var now: int = int(Rules.prompt(it, ctx.G, ctx.me, Data.tables).get("cost", 0))
	verdict(id, was > 0 and now < was, "price on the wall %d -> %d" % [was, now])

func _brain_juice() -> void:
	dev("learn", {"school": "fire"})
	await wait(0.4)
	var was: Array = [ctx.player.max_mana, await mana_after(2.0)]
	await take()
	await wait(0.2)
	var now: Array = [ctx.player.max_mana, await mana_after(2.0)]
	verdict(id, now[0] == was[0] + 30 and now[1] > was[1] + 1.5, "max mana %.0f->%.0f, mana in 2 s %.1f->%.1f" % [was[0], now[0], was[1], now[1]])

func _knife_dmg(at: float) -> int:
	dev("killall")
	await home_again()
	var z: int = await put(at, 0.0, "brute")
	await freeze()
	await wait(0.3)
	aim_at(z)
	mark()
	await keys.tap("melee")
	await wait(0.7)
	await freeze(false)
	return damage_to(z)

func _sharp_objects() -> void:
	await gun("pistol")
	var was: int = await _knife_dmg(1.3)
	var was_far: int = await _knife_dmg(3.5)
	await take()
	var now: int = await _knife_dmg(1.3)
	var far: int = await _knife_dmg(3.5)
	verdict(id, now > was * 1.9 and was_far == 0 and far > 0, "knife %d -> %d; at 3.5 m %d -> %d" % [was, now, was_far, far])

func _new_customer() -> void:
	await gun("smg")
	await take()
	dev("killall")
	var z: int = await put(5.0, 0.0, "brute")
	await freeze()
	await wait(0.3)
	var first: int = await hit_once(z)
	var second: int = await hit_once(z)
	verdict(id, second > 0 and absf(first - second * 1.6) <= 2.0, "first hit %d, second %d" % [first, second])

func _high_ground() -> void:
	await gun("smg")
	var level: int = await dmg_at(5.0, "smg")
	await take()
	dev("killall")
	await home_again()
	var z: int = await put(5.0, 0.0, "brute")
	await freeze()
	await wait(0.3)
	await tp(home + Vector3.UP * 3.6, home_yaw)
	mark()
	aim_at(z)
	await frames(2)
	await shoot()
	var up: float = ctx.player.pos.y - home.y
	await shot(id)
	await wait(0.6)
	var now: int = damage_to(z)
	verdict(id, absf(now - level * 1.35) <= 2.0 and up > 2.0, "from the floor %d, from %.1f m up %d" % [level, up, now])

func _slide() -> void:
	keys.put("move_forward", true)
	keys.put("sprint", true)
	await wait(0.6)
	keys.put("slide", true)
	await wait(0.6)

func _slide_done() -> void:
	keys.let_go()
	await home_again()

func _slide_reload() -> void:
	await gun("smg")
	await shoot(1.0)
	await take()
	var was: int = slot().mag
	await _slide()
	var now: int = slot().mag
	await shot(id)
	await _slide_done()
	verdict(id, now > was, "magazine %d -> %d by sliding (of %d)" % [was, now, slot().capacity])

func _soft_landing() -> void:
	await gun("smg")
	await shoot(1.0)
	await take()
	var was: int = slot().mag
	var from: Vector3 = ctx.player.pos
	await blip()
	var now: int = slot().mag
	verdict(id, now > was and ctx.player.pos.distance_to(from) > 3.0, "Blip of %.1f m, magazine %d -> %d" % [ctx.player.pos.distance_to(from), was, now])

func _glass_ego() -> void:
	var was: Array = [int(ctx.me.get("maxHp", 0)), await dmg_at(5.0, "smg")]
	await take()
	await wait(0.2)
	var now: Array = [int(ctx.me.get("maxHp", 0)), await dmg_at(5.0, "smg")]
	verdict(id, now[0] == roundi(was[0] * 0.6) and absf(now[1] - was[1] * 1.6) <= 2.0, "max health %d->%d, bullet %d->%d" % [was[0], now[0], was[1], now[1]])

# ---- quests ----
func _double_jump() -> void:
	await gun("deagle", 3)
	var one: float = await jump_height(1)
	var two_before: float = await jump_height(2)
	await take(true)
	for i: int in 5:
		dev("killall")
		await home_again()
		var z: int = await put(6.0, 0.0)
		await freeze()
		await wait(0.2)
		keys.put("jump", true)
		await wait(0.2)
		keys.put("jump", false)
		aim_at(z, 0.6)
		await frames(2)
		await shoot(0.06)
		var ok: bool = await quest_at(i + 1)
		if i == 0:
			verdict(id + ".count", ok, "1 kill in mid air counted: %s" % quest())
			await tab_shows(str(row["name"]), id + "_progress")
		await wait(0.7)
		await freeze(false)
		if not ok:
			break
	var done: bool = bool(quest().get("done", false))
	verdict(id + ".unlock", done and ctx.me.get("fx", []).has("glow:" + id), "5 real kills in mid air: %s, effects on %s" % [quest(), ctx.me.get("fx", []).has("glow:" + id)])
	await wait(0.4)
	var two: float = await jump_height(2)
	verdict(id, two > one * 1.5 and two_before < one * 1.15, "one jump %.2f m, two presses before %.2f m, after %.2f m" % [one, two_before, two])

func _frequent_flyer() -> void:
	await take()
	await crowd([Vector2(7.0, 1.5)])
	await blip(6.0)
	verdict(id + ".count", await quest_at(1), "one Blip next to a zombie: %s" % quest())
	await finish_quest()
	await home_again()
	await wait(0.5)
	var charges: Dictionary = AbilityRules.charges(ctx.stats, "blip")
	ctx.player.mana = 0.0
	var from: Vector3 = ctx.player.pos
	face(fwd(7.0))
	keys.put("blip", true)
	await wait(0.2)
	keys.put("blip", false)
	await wait(0.3)
	verdict(id, int(charges["n"]) == 1 and ctx.player.pos.distance_to(from) > 3.0, "spare charges %s, Blip with no mana went %.1f m" % [charges, ctx.player.pos.distance_to(from)])

## Speed half a second into a slide (the distance would run into the far wall).
func _slide_speed() -> float:
	await home_again()
	keys.put("move_forward", true)
	keys.put("sprint", true)
	await wait(0.6)
	keys.put("slide", true)
	await wait(0.6)
	var v: float = ctx.player.mover.flat_speed() if ctx.player.sliding else 0.0
	await _slide_done()
	return v

func _bum_rush() -> void:
	var was: float = await _slide_speed()
	await take()
	await crowd([Vector2(7.0, 0.0)])
	mark()
	await _slide()
	await wait(0.2)
	await _slide_done()
	verdict(id + ".count", await quest_at(1), "slid into one zombie: %s" % quest())
	await finish_quest()
	dev("killall")
	await wait(0.2)
	var z: Array[int] = await crowd([Vector2(7.0, 0.0)])
	await freeze(false)
	mark()
	await _slide()
	await shot(id)
	await wait(0.4)
	await _slide_done()
	var bowled: int = damage_to(z[0])
	var now: float = await _slide_speed()
	verdict(id + ".bowl", bowled > 0, "sliding into a walker did %d" % bowled)
	verdict(id + ".far", now > was + 0.8, "speed 0.6 s into a slide %.2f m/s, with the reward %.2f" % [was, now])

func _line(n: int) -> Array:
	var out: Array = []
	for i: int in n:
		out.append(Vector2(4.0 + i * 1.1, 0.0))
	return out

func _through_everybody() -> void:
	await gun("awp") # one bullet through three is sure, a spread of pellets is luck
	await take()
	var got: bool = false
	for i: int in 3:
		dev("killall")
		await home_again()
		await line_up(_line(3), "brute")
		face(fwd(6.0) + Vector3.UP * 1.1)
		await wait(1.4)
		mark()
		await shoot()
		got = await quest_at(1, 0.8)
		if got:
			break
	verdict(id + ".count", got, "one bullet into three in a row: %s, hit %d" % [quest(), events("zhit").size()])
	await finish_quest()
	dev("killall")
	await gun("smg", 3)
	var z: Array[int] = await line_up(_line(6), "brute")
	await hit_once(z[0])
	var hit: int = z.filter(func(i: int) -> bool: return damage_to(i) > 0).size()
	verdict(id, hit >= 5, "one bullet went through %d of 6" % hit)

func _big_game() -> void:
	await gun("golden")
	await take()
	await crowd([Vector2(5.0, 0.0)], "brute")
	await hit_once(ctx.zombies.keys()[0], 0.55, 0.8)
	verdict(id + ".count", await quest_at(1), "one Big Lad shot dead: %s" % quest())
	await finish_quest()
	await gun("smg")
	var elite: int = await dmg_at(5.0, "smg", "brute")
	var small: int = await dmg_at(5.0, "smg", "walker")
	verdict(id, elite > small * 1.4, "bullet into a Big Lad %d, into a walker %d" % [elite, small])

func _chemistry() -> void:
	await learn("fireball")
	await take()
	dev("surf", {"kind": "ice", "r": 2.5})
	await wait(0.7)
	face(fwd(4.0))
	await cast("fireball")
	var react: bool = await saw("react", 3.0)
	verdict(id + ".count", react and await quest_at(1), "fire on ice: react %s, %s" % [react, quest()])
	await finish_quest()
	await home_again()
	await wait(9.0) # what the first one left behind has to go
	mark()
	dev("surf", {"kind": "ice", "r": 2.5})
	await wait(0.7)
	face(fwd(4.0))
	ctx.player.mana = ctx.player.max_mana
	keys.put("cast", true)
	await wait(0.08)
	keys.put("cast", false)
	var back: bool = await saw("boon", 3.0, func(e: Dictionary) -> bool: return e.get("what") == "mana" and float(e.get("n", 0.0)) > 0.0)
	await shot(id)
	verdict(id, back and not events("react").is_empty(), "a later reaction handed mana back: %s" % [events("boon").map(func(e: Dictionary) -> float: return e.get("n", 0.0))])

# ---- guns ----
func _sore_loser() -> void:
	await gun("pistol")
	var was: int = await dmg_at(5.0, "pistol")
	await take()
	dev("perk", {"id": "revive"})
	await home_again()
	if not await get_hurt(func() -> bool: return bool(ctx.me.get("down", false)), 14.0, 4):
		report(id, "could not trigger", "zombies did not down me")
		return
	dev("killall")
	await wait(0.4)
	var z: int = await put(5.0, 0.0, "brute")
	await freeze()
	await wait(0.3)
	var now: int = await hit_once(z)
	verdict(id, now > was * 2.5, "pistol standing %d, downed %d" % [was, now])
	await until(func() -> bool: return not bool(ctx.me.get("down", false)), 20.0)

func _talk_over() -> void:
	await gun("smg", 2)
	await take()
	await crowd([Vector2(5.0, 0.0)], "brute")
	aim_at(ctx.zombies.keys()[0])
	await shoot(1.0)
	var b: Dictionary = buffed("damage")
	verdict(id, int(b.get("stacks", 0)) > 3, "buff after a second of fire: %s" % b)

func _doorman() -> void:
	await gun("shotgun", 3)
	await take()
	var z: Array[int] = await crowd([Vector2(4.0, 0.0)], "brute")
	await crowd([Vector2(4.0, 1.5)])
	var w: int = ctx.zombies.keys()[-1]
	var was: Vector3 = zed(w).pos
	await freeze(false)
	await hit_once(w, 0.55, 0.3)
	var far: float = zed(w).pos.distance_to(was) if zed(w) else 9.0
	verdict(id, far > 0.8, "a shotgun hit threw the zombie %.1f m (died %s)" % [far, zed(w) == null])
	z.clear()

func _long_story() -> void:
	await gun("rifle")
	var was_far: int = await dmg_at(17.0, "rifle")
	var was_near: int = await dmg_at(5.0, "rifle")
	await take()
	var far: int = await dmg_at(17.0, "rifle")
	var near: int = await dmg_at(5.0, "rifle")
	verdict(id, far > was_far * 1.15 and near <= was_near * 1.02, "at 5 m %d -> %d, at 17 m %d -> %d" % [was_near, near, was_far, far])

func _leg_day() -> void:
	await gun("minigun")
	var was: Array = [slot().walk, slot().reload_time]
	await take()
	await wait(0.2)
	verdict(id, is_equal_approx(slot().walk, 1.0) and was[0] < 1.0 and slot().reload_time < was[1] * 0.8, "walk factor %.2f->%.2f, reload %.2f->%.2f s" % [was[0], slot().walk, was[1], slot().reload_time])

func _fat_payload() -> void:
	await gun("crossbow")
	var was: int = slot().reserve_max
	await take()
	await wait(0.2)
	verdict(id, slot().reserve_max > was, "spare bolts %d -> %d (wider blast is the sim's, tested headless)" % [was, slot().reserve_max])

func _weird_flex() -> void:
	await gun("blade", 3)
	await take()
	ctx.player.mana = 0.0
	await crowd([Vector2(1.5, 0.0)])
	aim_at(ctx.zombies.keys()[0])
	mark()
	await shoot()
	await wait(0.6)
	var bonus: Array = events("pts").filter(func(e: Dictionary) -> bool: return str(e.get("why", "")) == "bonus")
	var mana: Array = events("boon").filter(func(e: Dictionary) -> bool: return e.get("what") == "mana")
	verdict(id, not bonus.is_empty() and not mana.is_empty(), "blade kill: bonus %s, mana %s" % [bonus.map(func(e: Dictionary) -> int: return e["n"]), mana.size()])

func _spicy_rounds() -> void:
	await gun("smg", 2)
	await take()
	await crowd([Vector2(5.0, 0.0)], "brute")
	var z: int = ctx.zombies.keys()[0]
	aim_at(z)
	await shoot(1.2)
	await wait(0.3)
	await shot(id)
	verdict(id, has_status(z, "burning"), "after a burst the zombie burns: %s" % has_status(z, "burning"))

func _water_cooler() -> void:
	dev("learn", {"school": "lightning"})
	await gun("smg", 2)
	await take()
	await crowd([Vector2(6.0, 0.0)], "brute")
	var z: int = ctx.zombies.keys()[0]
	aim_at(z)
	mark()
	await shoot(1.3)
	await wait(0.3)
	await shot(id)
	var water: bool = events("surf").any(func(e: Dictionary) -> bool: return e.get("kind") == "water")
	verdict(id, water and has_status(z, "wet"), "13 hits: puddle %s, wet %s" % [water, has_status(z, "wet")])

func _leftover_damage() -> void:
	await gun("deagle", 4)
	await take()
	var z: Array[int] = await crowd([Vector2(6.0, 0.0), Vector2(7.0, 1.6)])
	await hit_once(z[0])
	verdict(id, damage_to(z[1]) > 0 and not events("chain").is_empty(), "overkill jumped on: %d to the neighbour" % damage_to(z[1]))

func _pocket_pistolero() -> void:
	await gun("pistol", 3)
	await take()
	var gap: float = slot().gap
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)])
	for i: int in 8:
		if zed(z[0]) == null:
			break
		await hit_once(z[0], 0.92, 0.3)
	await wait(0.3)
	verdict(id, not buffed("fire_rate").is_empty() and slot().mag == slot().capacity and slot().gap < gap * 0.95, "headshot kill: buff %s, magazine %d/%d, %.3f -> %.3f s between shots" % [buffed("fire_rate").get("stacks"), slot().mag, slot().capacity, gap, slot().gap])

func _drive_by() -> void:
	await gun("smg")
	keys.put("sprint", true)
	keys.put("move_forward", true)
	await wait(0.5)
	var was: float = (ctx.weapons as Weapons).spread_now()
	keys.let_go()
	await home_again()
	var level: int = await dmg_at(5.0, "smg")
	await take()
	keys.put("sprint", true)
	keys.put("move_forward", true)
	await wait(0.5)
	var now: float = (ctx.weapons as Weapons).spread_now()
	keys.let_go()
	await home_again()
	dev("killall")
	var z: Array[int] = await crowd([Vector2(7.0, 0.0)], "brute")
	mark()
	keys.put("jump", true)
	await wait(0.22)
	keys.put("jump", false)
	aim_at(z[0])
	await shoot()
	await wait(0.6)
	var air: int = damage_to(z[0])
	verdict(id, now < was * 0.6 and air > level * 1.4, "sprint spread %.3f->%.3f; bullet %d, in mid air %d" % [was, now, level, air])

func _buffet() -> void:
	await gun("shotgun", 4)
	await take()
	await crowd([Vector2(2.8, -0.45), Vector2(2.8, 0.45)])
	face(fwd(2.8) + Vector3.UP * 1.1)
	var cap: int = slot().capacity
	mark()
	await shoot()
	await wait(0.5)
	var boons: Array = events("boon").filter(func(e: Dictionary) -> bool: return e.get("what") == "ammo")
	verdict(id, not boons.is_empty(), "two kills with one blast: shells %d/%d, ammo gift %d" % [slot().mag, cap, boons.size()])

func _couch_potato() -> void:
	await gun("minigun")
	var was: int = await dmg_at(5.0, "minigun")
	await take()
	await wait(1.6)
	var now: int = await dmg_at(5.0, "minigun")
	await wait(1.6)
	verdict(id, now > was * 1.4 and not buffed("damage_taken").is_empty(), "bullet %d -> %d standing still, armour buff %s" % [was, now, buffed("damage_taken").get("mul")])

func _second_bang() -> void:
	await gun("crossbow", 3)
	await take()
	var booms: int = 0
	for i: int in 3:
		dev("killall")
		await home_again()
		face(fwd(8.0))
		await until(func() -> bool: return not (ctx.weapons as Weapons).reloading and (ctx.weapons as Weapons).cd <= 0.0, 5.0)
		mark()
		await shoot()
		await wait(1.8)
		booms = events("boom").size()
	verdict(id, booms >= 1, "third bolt: %d more blast(s) from the server" % booms)

func _show_off() -> void:
	await gun("blade", 3)
	await learn("bubble")
	await take()
	await crowd([Vector2(1.5, 0.0)])
	aim_at(ctx.zombies.keys()[0])
	mark()
	await shoot()
	await wait(0.5)
	var cd: Array = events("boon").filter(func(e: Dictionary) -> bool: return str(e.get("what", "")).begins_with("cooldown"))
	verdict(id, not cd.is_empty(), "blade kill shortened the cooldowns: %d" % cd.size())

func _point_out() -> void:
	await gun("rifle", 4)
	await take()
	var z: Array[int] = await crowd([Vector2(6.0, 0.0), Vector2(7.0, 1.8)])
	await hit_once(z[0], 0.92, 0.6)
	await shot(id)
	verdict(id, has_status(z[1], "marked"), "headshot kill marked the neighbour: %s" % has_status(z[1], "marked"))

func _class_act() -> void:
	await gun("smg")
	var was: int = Guns.tier_of(slot().inst)
	var was_dmg: int = await dmg_at(5.0, "smg")
	await take()
	await wait(0.3)
	var now: int = await dmg_at(5.0, "smg")
	var tier: int = Guns.tier_of(slot().inst)
	await shot(id)
	verdict(id, tier == was + 1 and now > was_dmg, "smg tier %d -> %d, bullet %d -> %d" % [was, tier, was_dmg, now])

func _ugly_duckling() -> void:
	await gun("pistol")
	var was: int = await dmg_at(5.0, "pistol")
	await take()
	await wait(0.3)
	var sig: bool = bool(slot().inst.get("sig", false))
	var now: int = await dmg_at(5.0, "pistol")
	verdict(id, sig and now > was * 1.2, "plain pistol has its signature %s, bullet %d -> %d" % [sig, was, now])

# ---- magic ----
func _spell_dmg(spell: String, at: float = 6.0, ty: String = "brute", status: String = "") -> int:
	dev("killall")
	await home_again()
	var z: int = await put(at, 0.0, ty)
	await freeze()
	if status != "":
		dev("status", {"id": status, "secs": 8.0})
	await wait(0.4)
	aim_at(z, 0.5)
	await cast(spell)
	await wait(1.5)
	await freeze(false)
	return damage_to(z)

func _hotter() -> void:
	await learn("fireball")
	var was: int = await _spell_dmg("fireball")
	await take()
	var now: int = await _spell_dmg("fireball")
	verdict(id, now > was * 1.2, "Fireball on a Big Lad %d -> %d (with burning)" % [was, now])

func _on_patch(kind: String) -> void:
	await home_again()
	dev("surf", {"kind": kind, "r": 2.5})
	await wait(0.5)
	await tp(fwd(4.0), home_yaw)
	await wait(0.4)

func _cold_feet() -> void:
	await learn("frost_shot")
	await take()
	var plain: float = await mana_after(2.0)
	await _on_patch("ice")
	var on_ice: float = await mana_after(2.0)
	await shot(id)
	verdict(id, on_ice > plain + 5.0, "mana in 2 s: %.1f off the ice, %.1f on it" % [plain, on_ice])
	await wait(6.0)

func _jump_start() -> void:
	await learn("chain_lightning")
	await take()
	var was: float = await walk()
	dev("learn", {"school": "lightning"}) # fresh, no cooldown
	await crowd([Vector2(5.0, 0.0)], "brute")
	aim_at(ctx.zombies.keys()[0])
	await cast("chain_lightning")
	await wait(0.2)
	var b: Dictionary = buffed("move_speed")
	var now: float = await walk()
	verdict(id, not b.is_empty() and now > was * 1.2, "lightning cast gave x%s, walking %.2f -> %.2f m/s" % [b.get("mul"), was, now])

func _good_vibes() -> void:
	await learn("smite")
	await take()
	await home_again()
	if not await get_hurt(func() -> bool: return int(ctx.me.get("hp", 100)) < 80, 10.0, 1):
		report(id, "could not trigger", "nobody hurt me")
		return
	dev("killall")
	var was: int = int(ctx.me.get("hp", 0))
	face(fwd(6.0))
	await cast("smite")
	await wait(0.4)
	verdict(id, int(ctx.me.get("hp", 0)) >= was + 20, "health %d -> %d right after a holy cast" % [was, int(ctx.me.get("hp", 0))])

func _soft_spot() -> void:
	await learn("toon_trouble")
	var was: int = await _spell_dmg("boxing_glove", 4.0)
	await take()
	var now: int = await _spell_dmg("boxing_glove", 4.0)
	verdict(id, now > was * 1.15, "Glove on a Stick on a Big Lad %d -> %d" % [was, now])

func _bubble_wrap() -> void:
	await learn("bubble")
	var was: float = AbilityRules.mana_cost(ctx.stats, "bubble", false, false)
	await take()
	var now: float = AbilityRules.mana_cost(ctx.stats, "bubble", false, false)
	await home_again()
	await get_hurt(func() -> bool: return int(ctx.me.get("hp", 100)) < 80, 10.0, 1)
	dev("killall")
	var hp: int = int(ctx.me.get("hp", 0))
	await cast("bubble")
	await wait(0.4)
	verdict(id, now < was * 0.8 and int(ctx.me.get("hp", 0)) >= hp + 20, "bubble costs %.0f->%.0f, health %d->%d on the cast" % [was, now, hp, int(ctx.me.get("hp", 0))])

func _hot_landing() -> void:
	await take()
	var z: Array[int] = await crowd([Vector2(7.0, 0.8)], "brute")
	mark()
	await blip(6.0)
	await shot(id)
	await wait(0.4)
	var boom: bool = not events("boom").is_empty()
	verdict(id, boom and damage_to(z[0]) > 0 and has_status(z[0], "burning"), "Blip landing: blast %s, %d damage, burning %s" % [boom, damage_to(z[0]), has_status(z[0], "burning")])

func _pilot_light() -> void:
	await learn("firewall")
	await take()
	var was: float = await walk()
	await _on_patch("fire")
	await wait(0.6)
	var b: Dictionary = buffed("move_speed")
	keys.put("move_forward", true) # a few steps, still in the fire
	await wait(0.35)
	var now: float = ctx.player.mover.flat_speed()
	keys.put("move_forward", false)
	verdict(id, not b.is_empty() and now > was * 1.1, "standing in my own fire: x%s, walking %.2f -> %.2f m/s" % [b.get("mul"), was, now])
	await wait(5.0)

func _cold_open() -> void:
	await learn("frost_shot")
	await gun("smg")
	await take()
	var was: int = await dmg_at(5.0, "smg")
	dev("killall")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)], "brute")
	dev("status", {"id": "chilled", "secs": 10.0})
	await wait(0.4)
	var now: int = await hit_once(z[0])
	verdict(id, now > was * 1.25, "bullet %d, on a chilled zombie %d" % [was, now])

func _thunder_thighs() -> void:
	await learn("chain_lightning")
	await take()
	mark()
	await tp(home + Vector3.UP * 3.0, home_yaw)
	await until(func() -> bool: return ctx.player.on_ground, 3.0)
	var cast_: bool = await saw("cast", 2.0, func(e: Dictionary) -> bool: return e.get("spell") == "thunderclap" and e.get("free", false))
	await wait(0.15)
	await shot(id)
	verdict(id, cast_, "a 3 m fall set off a free Thunderclap: %s" % cast_)

func _sin_bin() -> void:
	await learn("smite")
	await gun("deagle", 3)
	await take()
	await crowd([Vector2(5.0, 0.0)])
	dev("status", {"id": "marked", "secs": 10.0})
	await wait(0.4)
	var z: int = ctx.zombies.keys()[0]
	await hit_once(z, 0.92, 0.6)
	var holy: bool = events("surf").any(func(e: Dictionary) -> bool: return e.get("kind") == "holy")
	await shot(id)
	verdict(id, holy, "killing a marked one left holy ground: %s" % holy)
	await wait(5.0)

func _flat_rate() -> void:
	await gun("deagle", 3)
	await crowd([Vector2(5.0, 0.0)])
	var p0: int = int(ctx.me.get("points", 0))
	await hit_once(ctx.zombies.keys()[0], 0.55, 0.6)
	var was: int = int(ctx.me.get("points", 0)) - p0
	await learn("toon_trouble")
	await take()
	await crowd([Vector2(5.0, 0.0)])
	dev("status", {"id": "flattened", "secs": 10.0})
	await wait(0.4)
	p0 = int(ctx.me.get("points", 0))
	await hit_once(ctx.zombies.keys()[0], 0.3, 0.6)
	var now: int = int(ctx.me.get("points", 0)) - p0
	verdict(id, was > 0 and now >= was * 2, "points for a kill %d, flat %d" % [was, now])

func _spiky() -> void:
	await learn("bubble")
	await take()
	await home_again()
	await cast("bubble")
	await wait(0.5)
	await freeze(false)
	mark()
	dev("spawn", {"ty": "brute", "pos": fwd(3.4)})
	var back: bool = await saw("zhit", 9.0)
	await shot(id)
	await freeze()
	verdict(id, back, "zombie beating on the bubble got hurt back: %s (%d)" % [back, damage_to()])

# ---- big ones ----
func _everything_gun() -> void:
	await gun("smg", 2)
	var was: Array = [(slot().inst.get("mods", []) as Array).size(), Guns.slots_of(slot().inst, ctx.stats)]
	await take()
	await wait(0.4)
	var now: Array = [(slot().inst.get("mods", []) as Array).size(), Guns.slots_of(slot().inst, ctx.stats)]
	await shot(id)
	await gun("pistol") # an empty gun: Tab has to offer the extra slot
	var free: String = Data.text("tab_free", {"n": Guns.mod_slots("pistol") + 1})
	var listed: bool = await tab_shows(free, id + "_slots")
	verdict(id, now[0] == was[0] + 2 and now[1] >= maxi(was[1] + 1, now[0]) and listed, "mods %d->%d, slots %d->%d, Tab says '%s' for an empty pistol: %s" % [was[0], now[0], was[1], now[1], free, listed])

func _nepotism() -> void:
	await gun("smg")
	var was: int = Guns.tier_of(slot().inst)
	var bananas: int = int(ctx.me.get("bananas", 0))
	await take()
	await wait(0.4)
	await shot(id)
	verdict(id, Guns.tier_of(slot().inst) == was + 2 and int(ctx.me.get("bananas", 0)) == bananas + 1, "tier %d->%d, bananas %d->%d" % [was, Guns.tier_of(slot().inst), bananas, int(ctx.me.get("bananas", 0))])

func _second_stomach() -> void:
	var was: int = (ctx.me.get("perks", []) as Array).size()
	await take(true)
	for p: String in ["jug", "speed", "stam", "dtap", "revive", "mule", "luck"]:
		dev("perk", {"id": p})
	await wait(0.6)
	var held: int = (ctx.me.get("perks", []) as Array).size()
	await tab_shows("x", id + "_perks")
	verdict(id, was == 0 and held == 7 and int(ctx.stats.value("perk_slots", 5.0)) == 7, "a free snack and room for %d (held %d)" % [int(ctx.stats.value("perk_slots", 5.0)), held])

func _moon_boots() -> void:
	var one: float = await jump_height(1)
	await take()
	var moon: float = await jump_height(1)
	var three: float = await jump_height(3)
	verdict(id, moon > one * 1.3 and three > moon * 1.35, "jump %.2f m, floaty %.2f m, with two more %.2f m" % [one, moon, three])

func _triple_major() -> void:
	await learn("fireball")
	await learn("frost_shot")
	await take()
	await wait(0.3)
	var slots: int = AbilityRules.slots(ctx.stats)
	await learn("smite")
	verdict(id, slots == 3 and not (ctx.me["spells"] as Array).has(""), "%d spell slots, carried %s" % [slots, ctx.me["spells"]])

func _on_the_house() -> void:
	await learn("frost_shot")
	await take()
	var casts: int = 0
	var back: int = 0
	for i: int in 4:
		face(fwd(8.0) + Vector3.UP)
		await cast("frost_shot")
		await wait(1.3)
		casts = events("cast").size()
		back = events("boon").filter(func(e: Dictionary) -> bool: return e.get("what") == "mana").size()
	verdict(id, casts >= 2 and back > 0, "4th cast: %d casts seen, mana back %d" % [casts, back])

func _pet_goose() -> void:
	await take()
	mark()
	await new_round(2) # taken between rounds, it moves in when the next one starts
	var came: bool = await saw("summon", 3.0, func(e: Dictionary) -> bool: return e.get("what") == "goose")
	var z: Array[int] = await crowd([Vector2(4.0, 0.0)], "brute")
	await wait(3.0)
	face(fwd(3.0) + Vector3.UP * 0.3)
	await shot(id)
	verdict(id, came and damage_to(z[0]) > 0, "goose arrived %s, pecked for %d" % [came, damage_to(z[0])])

func _undo_button() -> void:
	await take()
	await home_again()
	var from: Vector3 = ctx.player.pos
	await blip(7.0)
	var there: float = ctx.player.pos.distance_to(from)
	await wait(0.4)
	keys.put("blip", true)
	await wait(0.15)
	keys.put("blip", false)
	await wait(0.4)
	verdict(id, there > 3.0 and ctx.player.pos.distance_to(from) < 1.0, "went %.1f m, pressed again: %.1f m from the start" % [there, ctx.player.pos.distance_to(from)])

func _hydra_breath() -> void:
	await learn("fireball")
	await take()
	face(fwd(10.0) + Vector3.UP)
	await cast("fireball")
	await wait(0.18)
	await shot(id)
	await wait(0.6)
	var n: int = events("cast").size()
	verdict(id, n >= 3, "%d Fireballs from one cast" % n)

func _avalanche() -> void:
	await learn("frost_shot")
	await gun("deagle", 3)
	await take()
	var got: bool = false
	await crowd([Vector2(9.0, 0.0), Vector2(10.0, 1.0)], "brute")
	mark()
	for i: int in 6:
		var z: int = await put(5.0, 0.0)
		await freeze()
		dev("status", {"id": "chilled", "secs": 10.0})
		await wait(0.3)
		await hit_once(z, 0.92, 0.5)
		got = got or events("cast").any(func(e: Dictionary) -> bool: return e.get("spell") == "snowball")
		heard = heard.filter(func(e: Dictionary) -> bool: return str(e.get("k", "")) != "zhit")
		if got:
			break
		await freeze(false)
	await wait(0.4)
	await shot(id)
	verdict(id, got, "6th chilled kill rolled a free snowball: %s" % got)

func _main_fuse() -> void:
	await learn("chain_lightning")
	await gun("pistol", 3)
	await take()
	await crowd([Vector2(5.0, 0.0)], "brute")
	aim_at(ctx.zombies.keys()[0])
	for i: int in 20:
		if slot().mag <= 0 or (ctx.weapons as Weapons).reloading:
			break
		await shoot()
		await wait(0.2)
	mark()
	var cast_: bool = await saw("cast", 4.0, func(e: Dictionary) -> bool: return e.get("spell") == "chain_lightning")
	await shot(id)
	verdict(id, cast_, "emptied magazine set off Chain Lightning: %s" % cast_)

func _divine_delivery() -> void:
	await learn("smite")
	await gun("deagle", 4)
	await take()
	await crowd([Vector2(11.0, 2.0)], "brute")
	mark()
	var got: bool = false
	for i: int in 8:
		var z: int = await put(5.0, 0.0)
		await freeze()
		await hit_once(z, 0.92, 0.4)
		got = events("cast").any(func(e: Dictionary) -> bool: return e.get("spell") == "smite") or got
		if got:
			break
		await freeze(false)
	await wait(0.3)
	await shot(id)
	verdict(id, got, "8th kill called the light: %s" % got)

func _low_ceiling() -> void:
	await learn("toon_trouble")
	await gun("smg", 2)
	await take()
	await crowd([Vector2(6.0, 0.0)], "brute")
	aim_at(ctx.zombies.keys()[0])
	mark()
	await shoot(1.6)
	var got: bool = await saw("cast", 2.0, func(e: Dictionary) -> bool: return e.get("spell") == "toon_trouble")
	await wait(0.6)
	await shot(id)
	verdict(id, got, "15 hits dropped an anvil: %s" % got)

func _mosh_pit() -> void:
	await learn("bubble")
	await take()
	await home_again()
	await cast("bubble")
	await wait(0.5)
	var b: Dictionary = buffed("damage")
	await freeze(false)
	var z: Array[int] = await crowd([Vector2(2.5, 0.0)])
	var from: Vector3 = zed(z[0]).pos
	await freeze(false) # a stopped one cannot be thrown
	keys.put("move_forward", true)
	keys.put("sprint", true)
	await wait(0.6)
	keys.let_go()
	await wait(0.4)
	var threw: float = (zed(z[0]).pos - from).dot(-Basis(Vector3.UP, home_yaw).z) if zed(z[0]) != null else -99.0
	verdict(id, not b.is_empty() and threw > 1.0, "after a Shield cast: damage buff %s, running into one threw it %.1f m ahead" % [b.get("mul"), threw])

func _savings_account() -> void:
	await take()
	await wait(0.3)
	var was: int = int(ctx.me.get("points", 0))
	mark()
	await new_round(3)
	var bonus: int = 0
	for e: Dictionary in events("pts"):
		if str(e.get("why", "")) == "bonus":
			bonus += int(e["n"])
	verdict(id, bonus > 0, "round start on %d points paid %d" % [was, bonus])

func _crowd_surfer() -> void:
	await take()
	var z: Array[int] = await crowd([Vector2(3.0, 0.0)])
	mark()
	await tp(zed(z[0]).pos + Vector3.UP * 3.6, home_yaw)
	var top: float = -9.0
	var low: bool = false
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1500:
		low = low or ctx.player.vel.y < -3.0
		if low and ctx.player.vel.y > 2.0:
			top = maxf(top, ctx.player.vel.y)
		await get_tree().process_frame
	var launched: bool = events("boon").any(func(e: Dictionary) -> bool: return e.get("what") == "launch")
	verdict(id, launched and top > 3.0 and damage_to(z[0]) > 0, "fell on a walker: bounced %s (%.1f m/s up), %d damage" % [launched, maxf(0.0, top), damage_to(z[0])])

# ---- hurt, down, friends ----
func _mana_shield() -> void:
	dev("learn", {"school": "fire"})
	await take()
	await home_again()
	ctx.player.mana = ctx.player.max_mana
	mark()
	await get_hurt(func() -> bool: return not events("dmg").is_empty(), 10.0, 1)
	var drain: bool = events("boon").any(func(e: Dictionary) -> bool: return e.get("what") == "mana" and float(e.get("n", 0.0)) < 0.0)
	await wait(0.2)
	verdict(id, drain, "a hit cost mana: %s (health %d, mana %.0f)" % [drain, int(ctx.me.get("hp", 0)), ctx.player.mana])

func _body_double() -> void:
	await take()
	await home_again()
	mark()
	await get_hurt(func() -> bool: return int(ctx.me.get("hp", 100)) < 35 or not events("summon").is_empty(), 14.0, 3)
	var cut: bool = events("summon").any(func(e: Dictionary) -> bool: return e.get("what") == "cutout")
	await wait(0.2)
	face(ctx.player.pos + Vector3(-sin(ctx.player.yaw), 0.3, -cos(ctx.player.yaw)) * 2.0)
	await shot(id)
	verdict(id, cut, "below 35%% left a cut-out: %s" % cut)

func _not_today() -> void:
	await take()
	await home_again()
	mark()
	await get_hurt(func() -> bool: return not events("ring").is_empty() or bool(ctx.me.get("down", false)), 16.0, 3)
	var up: bool = not bool(ctx.me.get("down", false))
	verdict(id, up and not events("ring").is_empty(), "the downing blow left me standing %s with %d health, ring %d" % [up, int(ctx.me.get("hp", 0)), events("ring").size()])

func _human_bomb() -> void:
	await take()
	for i: int in 3:
		dev("perk", {"id": "revive"})
		await home_again()
		mark()
		var down_: bool = await get_hurt(func() -> bool: return bool(ctx.me.get("down", false)), 16.0, 4)
		if not down_:
			report(id, "could not trigger", "zombies did not down me")
			return
		if i == 2:
			await wait(0.2)
			await shot(id)
			break
		dev("killall")
		await until(func() -> bool: return not bool(ctx.me.get("down", false)), 25.0)
		verdict(id + ".count%d" % (i + 1), await quest_at(i + 1), "downed and up again: %s" % quest())
	verdict(id, bool(quest().get("done", false)) and not events("boom").is_empty(), "after two real revivals, going down exploded: %d blast(s), %s" % [events("boom").size(), quest()])

func _pyramid_scheme() -> void:
	await take()
	mark()
	var mine_bonus := func(e: Dictionary) -> bool: return str(e.get("why", "")) == "bonus" and int(e.get("pid", -1)) == ctx.my_id
	var paid: bool = false
	for i: int in 12: # the tour is calm: somebody has to be there for the friend to shoot
		dev("spawn", {"ty": "walker", "pos": fwd(4.0, 1.5 * (i % 3 - 1))})
		paid = await saw("pts", 2.0, mine_bonus)
		if paid:
			break
	if ctx.players.is_empty():
		report(id, "could not trigger", "needs --bots=1")
		return
	verdict(id, paid, "a bot's kill next to me paid me: %s" % paid)

func _good_neighbour() -> void:
	await learn("frost_shot")
	await take()
	report(id + ".count", "could not trigger", "needs a patch a second human made; counted headless in tests/test_fx_*")
	face(fwd(6.0))
	await cast("frost_shot")
	var ttl: float = 0.0
	if await saw("surf", 3.0, func(e: Dictionary) -> bool: return e.get("kind") == "ice"):
		ttl = float(events("surf").filter(func(e: Dictionary) -> bool: return e.get("kind") == "ice")[0].get("ttl", 0))
	await wait(0.5)
	await finish_quest()
	face(fwd(6.0))
	await cast("frost_shot")
	var now: float = 0.0
	if await saw("surf", 3.0, func(e: Dictionary) -> bool: return e.get("kind") == "ice"):
		now = float(events("surf").filter(func(e: Dictionary) -> bool: return e.get("kind") == "ice")[0].get("ttl", 0))
	verdict(id, now > ttl * 1.7, "my ice lasted %.0f s, with the reward %.0f s" % [ttl, now])
