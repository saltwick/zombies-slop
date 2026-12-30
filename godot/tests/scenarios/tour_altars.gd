extends TourBase
## OLD: made for the altars with upgrade trees that docs/MAGIC.md took away. Only --part=blip still means something. Magic now: magic_tour.gd.
## The altars on screen: every school, spell, upgrade and capstone bought with real clicks, then each upgrade cast with and without it.
##   tools/run.sh --scenario=tour_altars --part=buy|fire|ice|lightning|holy|toon|shield|blip|swap [--only=id,id] [--bots=1 for get_up_all and house_call]

const PARTS := {
	"buy": ["buy_fire", "buy_ice", "buy_lightning", "buy_holy", "buy_toon", "buy_shield"],
	"fire": ["extra_meat", "slow_cook", "wide_wall", "hot_floor", "short_fuse", "backdraft", "chain_reaction"],
	"ice": ["wide_ice", "colder", "full_stop", "good_skates", "packed_snow", "splinters", "thin_ice"],
	"lightning": ["more_jumps", "long_arcs", "encore", "loose_wire", "marathon", "overload", "storm"],
	"holy": ["wide_halo", "pillars", "confession", "tithe", "choir", "overtime_angel", "get_up_all"],
	"toon": ["bigger_shadow", "extra_flat", "deep_pockets", "big_ones_too", "come_back", "rubber", "heavy_things"],
	"shield": ["roomy", "quiet_car", "cowcatcher", "with_interest", "leftovers", "pop_goes", "hamster"],
	"blip": ["buy_blip", "far", "farther", "quick", "elbows", "spare", "decoy", "splat", "house_call"],
	"swap": ["swap", "triple_major", "wheel"],
}
const TOUGH := 25

var id: String = ""
var part: String = ""

func run(_c: Ctx) -> void:
	area = "altars"
	await begin()
	part = Args.text("part", "buy")
	dev("power")
	var list: Array = Array(Args.text("only", "").split(",", false))
	if list.is_empty():
		list = PARTS.get(part, [])
	if part != "buy" and part != "swap" and part != "blip":
		await new_round(TOUGH)
	for one: String in list:
		id = one
		await clean()
		await home_again()
		if one.begins_with("buy_") and one != "buy_blip":
			await _buy(one.trim_prefix("buy_"))
		else:
			await call("_" + one)
	finish_tour()

# ---- shared ----
func schools() -> Dictionary:
	return ctx.me.get("schools", {})

func have(school: String, key: String, what: String) -> bool:
	return ((schools().get(school, {}) as Dictionary).get(key, []) as Array).has(what)

func points() -> int:
	return int(ctx.me.get("points", 0))

func altar(school: String) -> Dictionary:
	for it: Dictionary in ctx.grid.items_of("altar"):
		if str(it.get("school", "")) == school:
			return it
	return {}

## These spells and upgrades and nothing else, no cooldowns.
func school(s: String, spells: Array = [], ups: Array = []) -> void:
	dev("forget")
	await wait(0.2)
	dev("learn", {"school": s})
	for x: String in spells + ups:
		dev("learn", {"school": s, "up": x})
	await wait(0.4)

func learn_up(s: String, up: String) -> void:
	dev("learn", {"school": s, "up": up})
	await until(func() -> bool: return have(s, "ups", up), 2.0)
	await wait(0.3)

## Casts with the real key at a point and returns the server's `cast` event, which carries the numbers it used.
func cast(spell: String, at: Vector3 = Vector3.INF, hold_secs: float = 0.08) -> Dictionary:
	ctx.abilities.select("x", spell)
	face(at if at.is_finite() else fwd(6.0))
	ctx.abilities.book.cds.clear()
	ctx.player.mana = ctx.player.max_mana
	dev("rest")
	await wait(0.25)
	mark()
	keys.put("cast", true)
	await wait(hold_secs)
	keys.put("cast", false)
	var mine := func(e: Dictionary) -> bool: return e.get("spell") == spell
	await saw("cast", 3.0, mine)
	var got: Array = events("cast").filter(mine)
	return got[0] if not got.is_empty() else {}

func crowd(spots: Array, ty: String = "brute") -> Array[int]:
	var out: Array[int] = []
	await freeze(false) # while everything is stopped a new one stays "spawning", which nothing can hit
	for s: Vector2 in spots:
		out.append(await put(s.x, s.y, ty))
	await freeze()
	await wait(0.2)
	return out

## How long a status stays, from now. 0 when it is not there.
func lasts(z: int, status: String, most: float = 14.0) -> float:
	await until(func() -> bool: return has_status(z, status), 2.0)
	var t0: float = ctx.time
	await until(func() -> bool: return not has_status(z, status), most)
	return ctx.time - t0

func boom_seen(secs: float = 1.5) -> bool:
	return await saw("boom", secs, func(e: Dictionary) -> bool: return str(e.get("w", "")) == "hook")

func surfs(kind: String) -> Array:
	return events("surf").filter(func(e: Dictionary) -> bool: return str(e.get("kind", "")) == kind)

func bonus_points(n: int) -> int:
	return events("pts").filter(func(e: Dictionary) -> bool: return str(e.get("why", "")) == "bonus" and int(e.get("n", 0)) == n).size()

func my_buff(stat: String) -> Dictionary:
	for b: Dictionary in ctx.me.get("buffs", []):
		if str(b["stat"]) == stat:
			return b
	return {}

func gun_damage(z: int, weapon: String = "pistol") -> int:
	if ctx.weapons.current != weapon:
		await gun(weapon)
	slot().mag = slot().capacity
	return await hit_once(z)

## Seconds of walking the key held, the speed at the end.
func walk() -> float:
	keys.put("move_forward", true)
	await wait(0.6)
	var v: float = ctx.player.mover.flat_speed()
	keys.put("move_forward", false)
	await wait(0.2)
	return v

func compare(a: float, b: float, factor: float, what: String) -> void:
	verdict(id, a > 0.0 and absf(b / a - factor) <= factor * 0.12, "%s %.2f -> %.2f (want x%.2f)" % [what, a, b, factor])

## One number of the cast event before and after the upgrade.
func number(s: String, spell: String, field: String, at: Vector3 = Vector3.INF, hold: float = 0.08) -> Array:
	await school(s, [spell])
	var a: Dictionary = await cast(spell, at, hold)
	await wait(1.0)
	dev("killall")
	await learn_up(s, id)
	var b: Dictionary = await cast(spell, at, hold)
	await shot(id)
	return [float(a.get(field, 0.0)), float(b.get(field, 0.0))]

# ---- buying with real clicks ----
func _buy(s: String) -> void:
	dev("forget")
	dev("points", {"n": 200000})
	await wait(0.3)
	var row: Dictionary = Data.row("schools", s)
	var had: int = points()
	if not await use_item(altar(s), false): # the first F buys, the next one opens the page
		report(id, "WRONG", "the altar gives no prompt")
		return
	await until(func() -> bool: return schools().has(s), 2.0)
	await wait(0.6)
	verdict("%s.school" % s, schools().has(s) and have(s, "spells", row["spells"][0]), "F at the altar: school and first spell, paid %d" % (had - points()))
	await shot(id + "_prompt")
	if not await use_item(altar(s)):
		report(id, "WRONG", "the altar gives no page")
		return
	await wait(0.5)
	await shot(id + "_fresh")
	var bad: PackedStringArray = []
	for sp: String in (row["spells"] as Array).slice(1):
		had = points()
		var pressed: bool = await press_button("spell_" + sp)
		var got: bool = await until(func() -> bool: return have(s, "spells", sp), 1.5)
		verdict("%s.%s" % [s, sp], pressed and got and points() < had, "spell bought by click for %d" % (had - points()))
	var ups: Dictionary = row["ups"]
	var cap: String = ""
	var todo: Array = []
	for u: String in ups:
		if ups[u].get("capstone", false):
			cap = u
		else:
			todo.append(u)
	verdict("%s.%s.locked" % [s, cap], (ctx.hud.shop.find_child("up_" + cap, true, false) as Button).disabled, "the capstone is grey before three upgrades")
	var moved: bool = true
	while moved and not todo.is_empty():
		moved = false
		for u: String in todo.duplicate():
			var b: Button = ctx.hud.shop.find_child("up_" + u, true, false)
			if b == null or b.disabled:
				continue
			had = points()
			await press_button("up_" + u)
			var got2: bool = await until(func() -> bool: return have(s, "ups", u), 1.5)
			verdict("%s.%s.buy" % [s, u], got2 and had - points() == int(ups[u]["cost"]), "bought by click for %d" % (had - points()))
			if got2:
				todo.erase(u)
				moved = true
	if not todo.is_empty():
		bad.append_array(todo)
	had = points()
	await press_button("up_" + cap)
	var capped: bool = await until(func() -> bool: return have(s, "ups", cap), 1.5)
	verdict("%s.%s.buy" % [s, cap], capped and had - points() == int(ups[cap]["cost"]), "capstone bought by click for %d" % (had - points()))
	if not bad.is_empty():
		report(id, "WRONG", "never became buyable: %s" % ", ".join(bad))
	await shot(id + "_full")
	ctx.hud.shop.close()
	await wait(0.3)
	var name_: String = str((ups[cap] as Dictionary)["name"])
	verdict("%s.tab" % s, await tab_shows(name_, id + "_tab", true), "Tab lists what I learned (%s)" % name_)

# ---- fire ----
func _extra_meat() -> void:
	var n: Array = await number("fire", "fireball", "r")
	compare(n[0], n[1], 1.35, "explosion radius")

func _slow_cook() -> void:
	var t: Array[float] = []
	for up: bool in [false, true]:
		await school("fire", ["fireball"])
		if up:
			await learn_up("fire", id)
		var z: Array[int] = await crowd([Vector2(7.0, 0.0)])
		var ev: Dictionary = await cast("fireball", zed(z[0]).pos + Vector3.UP * 1.2)
		t.append(await lasts(z[0], "burning"))
		dev("killall")
	compare(t[0], t[1], 1.5, "burns for (s)")

func _wide_wall() -> void:
	await school("fire", ["firewall"])
	var a: Dictionary = await cast("firewall", fwd(3.0), 0.6)
	await wait(1.0)
	await learn_up("fire", id)
	var b: Dictionary = await cast("firewall", fwd(3.0), 0.6)
	await wait(1.6)
	face(fwd(8.0))
	await shot(id)
	verdict(id, float(b.get("len", 0)) >= float(a.get("len", 0)) + 5.9 and float(b.get("ttl", 0)) > float(a.get("ttl", 0)) * 1.4, "length %s -> %s m, burns %s -> %s s" % [a.get("len"), b.get("len"), a.get("ttl"), b.get("ttl")])

func _hot_floor() -> void:
	var fires: Array[int] = []
	for up: bool in [false, true]:
		await school("fire", ["fireball"])
		if up:
			await learn_up("fire", id)
		await cast("fireball", fwd(6.0))
		await wait(0.8)
		fires.append(surfs("fire").size())
	face(fwd(6.0))
	await shot(id)
	verdict(id, fires[0] == 0 and fires[1] > 0, "fire patches after a Fireball: %d without, %d with" % fires)

func _short_fuse() -> void:
	var secs: Array = []
	var speed: Array[float] = []
	for up: bool in [false, true]:
		await school("fire", ["mini_nuke"])
		if up:
			await learn_up("fire", id)
		ctx.abilities.select("x", "mini_nuke")
		ctx.abilities.book.cds.clear()
		ctx.player.mana = ctx.player.max_mana
		face(fwd(8.0))
		await wait(0.2)
		keys.put("cast", true)
		keys.put("move_forward", true)
		await wait(0.7)
		speed.append(ctx.player.mover.flat_speed())
		keys.put("move_forward", false)
		secs.append(float(AbilityRules.numbers(ctx.stats, "mini_nuke")["charge"]))
		await shot(id + ("_with" if up else "_without"))
		keys.put("cast", false)
		await wait(2.5)
		await home_again()
	verdict(id, secs[1] < secs[0] * 0.75 and speed[1] > speed[0] * 1.5, "charge %.2f -> %.2f s, walking while charging %.2f -> %.2f m/s" % [secs[0], secs[1], speed[0], speed[1]])

func _backdraft() -> void:
	await school("fire", [], [id])
	await gun("deagle")
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)], "walker")
	dev("status", {"id": "burning", "secs": 30.0})
	dev("god") # nothing else
	dev("god")
	ctx.player.mana = 20.0
	mark()
	for i: int in 20:
		if zed(z[0]) == null:
			break
		slot().mag = slot().capacity
		await hit_once(z[0], 0.92, 0.2)
	await wait(0.4)
	var gift: Array = events("boon").filter(func(e: Dictionary) -> bool: return e.get("what") == "mana")
	verdict(id, not gift.is_empty(), "killing a burning one gave %s mana" % (gift[0].get("n") if not gift.is_empty() else 0))

func _chain_reaction() -> void:
	await school("fire", [], [id])
	await gun("deagle")
	await new_round(1)
	var z: Array[int] = await crowd([Vector2(5.0, 0.0), Vector2(5.0, 1.5), Vector2(5.0, -1.5)], "walker")
	dev("status", {"id": "burning", "secs": 30.0})
	mark()
	aim_at(z[0], 0.92)
	await frames(2)
	await shoot()
	var bang: bool = await boom_seen()
	await wait(0.2)
	await shot(id)
	await wait(0.4)
	verdict(id, bang and damage_to(z[1]) > 0 and damage_to(z[2]) > 0, "a burning one exploded %s, neighbours took %d and %d" % [bang, damage_to(z[1]), damage_to(z[2])])
	await new_round(TOUGH)

# ---- ice ----
func _wide_ice() -> void:
	var r: Array[float] = []
	var ttl: Array[float] = []
	for up: bool in [false, true]:
		await school("ice", ["frost_shot"])
		if up:
			await learn_up("ice", id)
		await cast("frost_shot", fwd(6.0))
		await saw("surf", 2.0)
		var got: Array = surfs("ice")
		r.append(float(got[0].get("r", 0)) if not got.is_empty() else 0.0)
		ttl.append(float(got[0].get("ttl", 0)) if not got.is_empty() else 0.0)
		await wait(0.4)
	face(fwd(6.0))
	await shot(id)
	verdict(id, r[0] > 0.0 and r[1] > r[0] * 1.4 and ttl[1] > ttl[0] * 1.4, "patch %.1f -> %.1f m, stays %.0f -> %.0f s" % [r[0], r[1], ttl[0], ttl[1]])

func _colder() -> void:
	var t: Array[float] = []
	var went: Array[float] = []
	for up: bool in [false, true]:
		await school("ice", ["frost_shot"])
		if up:
			await learn_up("ice", id)
		var z: Array[int] = await crowd([Vector2(9.0, 0.0)])
		await cast("frost_shot", zed(z[0]).pos + Vector3.UP * 1.2)
		t.append(await lasts(z[0], "chilled", 22.0)) # the patch under it keeps chilling it until it melts
		dev("killall")
		await wait(1.0)
		z = await crowd([Vector2(9.0, 0.0)])
		await cast("frost_shot", zed(z[0]).pos + Vector3.UP * 1.2)
		await wait(0.3)
		await freeze(false)
		var from: Vector3 = zed(z[0]).pos
		await wait(1.5)
		went.append(zed(z[0]).pos.distance_to(from))
		dev("killall")
		await wait(10.0)
	verdict(id, t[0] > 3.0 and went[1] < went[0] * 0.95, "chilled %.1f -> %.1f s on its own patch (the patch hides the longer chill, checked headless), walks %.2f -> %.2f m in 1.5 s" % [t[0], t[1], went[0], went[1]])

func _full_stop() -> void:
	await school("ice", ["frost_shot"], ["colder"])
	await learn_up("ice", id)
	var z: Array[int] = await crowd([Vector2(7.0, 0.0)])
	await cast("frost_shot", zed(z[0]).pos + Vector3.UP * 1.2)
	await wait(0.5)
	var first: bool = has_status(z[0], "frozen")
	await cast("frost_shot", zed(z[0]).pos + Vector3.UP * 1.2)
	await wait(0.4)
	aim_at(z[0])
	await shot(id)
	verdict(id, not first and has_status(z[0], "frozen"), "first hit chills, the second freezes: %s" % has_status(z[0], "frozen"))

func _good_skates() -> void:
	var v: Array[float] = []
	for up: bool in [false, true]:
		await school("ice")
		if up:
			await learn_up("ice", id)
		await home_again()
		dev("surf", {"kind": "ice", "r": 3.0})
		await wait(0.4)
		await tp(fwd(2.5), home_yaw)
		await wait(0.3)
		v.append(await walk())
		await wait(1.0)
		await home_again()
		dev("killall")
		await wait(8.0) # the patch melts before the next
	verdict(id, v[1] > v[0] * 1.08, "walking on ice %.2f -> %.2f m/s" % v)

func _packed_snow() -> void:
	await school("ice", ["snowball"])
	var a: Dictionary = await cast("snowball", fwd(5.0))
	await wait(2.0)
	await learn_up("ice", id)
	var carry: float = float(AbilityRules.numbers(ctx.stats, "snowball")["carry"])
	var b: Dictionary = await cast("snowball", fwd(5.0))
	await wait(0.4)
	await shot(id)
	var base: float = float(Data.row("spells", "snowball")["carry"])
	verdict(id, float(b.get("range", 0)) >= float(a.get("range", 0)) + 7.9 and carry >= base + 5.9, "rolls %s -> %s m, takes %.0f -> %.0f zombies" % [a.get("range"), b.get("range"), base, carry])

func _splinters() -> void:
	await school("ice", ["ice_lance"])
	await cast("ice_lance", fwd(8.0))
	var slow: float = float(ctx.abilities.book.cds.get("ice_lance", 0.0))
	await wait(0.5)
	await learn_up("ice", id)
	await new_round(1)
	var z: Array[int] = await crowd([Vector2(7.0, 0.0)], "walker")
	await cast("ice_lance", zed(z[0]).pos + Vector3.UP * 1.2)
	var fast: float = float(ctx.abilities.book.cds.get("ice_lance", 0.0))
	await wait(1.0)
	var gift: bool = false
	for i: int in 3: # until it is a kill
		gift = gift or events("boon").any(func(e: Dictionary) -> bool: return e.get("what") == "mana")
		if gift or zed(z[0]) == null:
			break
		await cast("ice_lance", zed(z[0]).pos + Vector3.UP * 1.2)
		await wait(1.0)
	gift = gift or events("boon").any(func(e: Dictionary) -> bool: return e.get("what") == "mana")
	verdict(id, fast < slow * 0.8 and gift, "ready again in %.1f -> %.1f s, a kill gave mana %s" % [slow, fast, gift])
	await new_round(TOUGH)

func _thin_ice() -> void:
	await school("ice", [], [id])
	verdict(id + ".spell", have("ice", "spells", "slip_n_slay"), "the capstone brought its spell")
	await home_again()
	await cast("slip_n_slay", fwd(10.0))
	keys.put("move_forward", true)
	await wait(0.8)
	await shot(id)
	var moved: float = ctx.player.pos.distance_to(home)
	keys.put("move_forward", false)
	verdict(id, moved > 4.0 and not events("ice").is_empty(), "riding: %.1f m in 0.8 s, %d pieces of ribbon" % [moved, events("ice").size()])
	keys.tap("jump")
	await wait(1.0)

# ---- lightning ----
func _more_jumps() -> void:
	var n: Array[int] = []
	for up: bool in [false, true]:
		await school("lightning")
		if up:
			await learn_up("lightning", id)
		var spots: Array = []
		for i: int in 11:
			spots.append(Vector2(6.0 + (i / 4) * 1.6, ((i % 4) - 1.5) * 1.6))
		var z: Array[int] = await crowd(spots)
		await cast("chain_lightning", zed(z[1]).pos + Vector3.UP * 1.4)
		await wait(1.2)
		n.append(z.filter(func(i: int) -> bool: return damage_to(i) > 0).size())
		if up:
			aim_at(z[1])
			await shot(id)
		dev("killall")
	verdict(id, n[0] == 7 and n[1] == 10, "zombies hit by one Chain Lightning: %d without, %d with" % n)

func _long_arcs() -> void:
	var got: Array[bool] = []
	var stun: Array[float] = []
	for up: bool in [false, true]:
		await school("lightning")
		if up:
			await learn_up("lightning", id)
		var z: Array[int] = await crowd([Vector2(6.0, -3.8), Vector2(6.0, 3.8)])
		await cast("chain_lightning", zed(z[0]).pos + Vector3.UP * 1.4)
		stun.append(await lasts(z[0], "shocked", 6.0))
		got.append(damage_to(z[1]) > 0)
		dev("killall")
	verdict(id, not got[0] and got[1] and stun[1] > stun[0], "a jump of 7.6 m: %s without, %s with; shocked %.2f -> %.2f s" % [got[0], got[1], stun[0], stun[1]])

func _encore() -> void:
	var n: Array[int] = []
	for up: bool in [false, true]:
		await school("lightning", ["thunderclap"])
		if up:
			await learn_up("lightning", id)
		await cast("thunderclap")
		await wait(1.8)
		n.append(events("cast").filter(func(e: Dictionary) -> bool: return e.get("spell") == "thunderclap" and str(e.get("a", "")) == "start").size())
	verdict(id, n[0] == 1 and n[1] == 2, "claps per cast: %d without, %d with" % n)

func _loose_wire() -> void:
	await school("lightning", [], [id])
	await gun("pistol")
	var z: Array[int] = await crowd([Vector2(6.0, -1.0), Vector2(6.0, 1.5)])
	await gun_damage(z[0])
	var before: int = damage_to(z[1])
	await cast("chain_lightning", zed(z[0]).pos + Vector3.UP * 1.4)
	await wait(1.5)
	var buff: Dictionary = my_buff("tag_shock")
	await gun_damage(z[0])
	await shot(id)
	verdict(id, before == 0 and damage_to(z[1]) > 0, "a bullet's neighbour took %d before a cast, %d after (buff %s)" % [before, damage_to(z[1]), buff.get("stat", "none")])

func _marathon() -> void:
	var n: Array = await number("lightning", "lightning_sprint", "secs")
	verdict(id, n[1] >= n[0] + 2.9, "Lightning Sprint lasts %.1f -> %.1f s" % n)

func _overload() -> void:
	var d: Array[int] = []
	for up: bool in [false, true]:
		await school("lightning")
		if up:
			await learn_up("lightning", id)
		await gun("pistol")
		var z: Array[int] = await crowd([Vector2(5.0, 0.0)])
		dev("status", {"id": "shocked", "secs": 8.0})
		await wait(0.2)
		d.append(await gun_damage(z[0]))
		dev("killall")
	compare(d[0], d[1], 1.3, "a bullet into a shocked Big Lad")

func _storm() -> void:
	await school("lightning", [], [id])
	var z: Array[int] = await crowd([Vector2(5.0, 0.0), Vector2(6.0, 2.0)])
	mark()
	var called: Array[bool] = []
	for i: int in 3:
		await cast("chain_lightning", zed(z[0]).pos + Vector3.UP * 1.4)
		await wait(0.3)
		called.append(events("summon").any(func(e: Dictionary) -> bool: return e.get("what") == "storm"))
	await wait(1.0)
	face(fwd(5.0) + Vector3.UP * 3.0)
	await shot(id)
	verdict(id, not called[0] and not called[1] and called[2], "storm after cast 1, 2, 3: %s" % [called])

# ---- holy ----
func _wide_halo() -> void:
	await school("holy", ["halo"])
	var a: Dictionary = await cast("halo")
	await wait(1.0)
	await learn_up("holy", id)
	var b: Dictionary = await cast("halo")
	await wait(0.6)
	face(fwd(3.0))
	await shot(id)
	verdict(id, float(b.get("r", 0)) >= float(a.get("r", 0)) + 1.4 and float(b.get("ttl", b.get("secs", 0))) > float(a.get("ttl", a.get("secs", 0))) + 0.9, "ring %s -> %s m, %s/%s -> %s/%s s" % [a.get("r"), b.get("r"), a.get("secs"), a.get("ttl"), b.get("secs"), b.get("ttl")])

func _pillars() -> void:
	var n: Array[int] = []
	for up: bool in [false, true]:
		await school("holy")
		if up:
			await learn_up("holy", id)
		var z: Array[int] = await crowd([Vector2(8.0, 0.0), Vector2(8.0, 4.5), Vector2(8.0, -4.5)])
		await cast("smite", zed(z[0]).pos) # it goes where the floor is aimed at, not the zombie
		await wait(0.5)
		if up:
			await shot(id)
		await wait(0.8)
		n.append(z.filter(func(i: int) -> bool: return damage_to(i) > 0).size())
		dev("killall")
	verdict(id, n[1] == 3 and n[0] < 3, "one Holy Beam hits %d without, %d with" % n)

func _confession() -> void:
	var t: Array[float] = []
	var d: Array[int] = []
	for up: bool in [false, true]:
		await school("holy")
		if up:
			await learn_up("holy", id)
		await gun("pistol")
		var z: Array[int] = await crowd([Vector2(7.0, 0.0)])
		await cast("smite", zed(z[0]).pos) # it goes where the floor is aimed at, not the zombie
		await wait(1.2)
		d.append(await gun_damage(z[0]))
		t.append(lasts_from(await lasts(z[0], "marked", 20.0)))
		dev("killall")
	verdict(id, d[0] > 0 and d[1] > d[0] * 1.15 and t[1] > t[0] * 1.3, "bullet on the marked one %d -> %d, mark %.1f -> %.1f s" % [d[0], d[1], t[0], t[1]])

## The mark was already about 2 s old when the watching started.
func lasts_from(left: float) -> float:
	return left + 2.0

func _tithe() -> void:
	await school("holy", [], [id])
	await gun("deagle")
	await new_round(1)
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)], "walker")
	dev("status", {"id": "marked", "secs": 30.0})
	mark()
	for i: int in 10:
		if zed(z[0]) == null:
			break
		slot().mag = slot().capacity
		aim_at(z[0], 0.92)
		await frames(2)
		await shoot()
		await wait(0.3)
	verdict(id, bonus_points(15) >= 1, "a marked kill paid 15 extra: %d time(s)" % bonus_points(15))
	await new_round(TOUGH)

func _choir() -> void:
	await school("holy", ["halo"])
	await gun("pistol")
	var z: Array[int] = await crowd([Vector2(7.5, 0.0)])
	await cast("halo", fwd(1.0))
	await wait(0.6)
	var plain: int = await gun_damage(z[0])
	var reload_a: float = _reload_now()
	await wait(9.0)
	await learn_up("holy", id)
	await cast("halo", fwd(1.0))
	await wait(0.6)
	var sung: int = await gun_damage(z[0])
	var reload_b: float = _reload_now()
	await shot(id)
	verdict(id, plain > 0 and absf(float(sung) / maxi(1, plain) - 1.2) < 0.08 and reload_b < reload_a * 0.85, "inside the ring: bullet %d -> %d, reload %.2f -> %.2f s" % [plain, sung, reload_a, reload_b])
	await wait(8.0)

func _reload_now() -> float:
	return slot().reload_time * (ctx.ground.reload_at(ctx.player.pos) if ctx.ground else 1.0)

func _overtime_angel() -> void:
	await school("holy", ["guardian_angel"])
	var a: Dictionary = await cast("guardian_angel", fwd(2.0))
	var slow: float = float(ctx.abilities.book.cds.get("guardian_angel", 0.0))
	await wait(1.5)
	await learn_up("holy", id)
	var b: Dictionary = await cast("guardian_angel", fwd(2.0))
	var fast: float = float(ctx.abilities.book.cds.get("guardian_angel", 0.0))
	await wait(0.6)
	await shot(id)
	verdict(id, not a.is_empty() and not b.is_empty() and fast < slow * 0.8, "ready again %.0f -> %.0f s (the second visit needs a friend, see the part with bots)" % [slow, fast])

## Waits for the friend's bot to go down: god off for them, a few walkers on them. -1 when it never happens.
func down_bot() -> int:
	if ctx.players.is_empty():
		return -1
	var other: Object = ctx.players.values()[0]
	await new_round(TOUGH) # or the bot shoots them all before they reach it
	await freeze(false)
	var t0: float = ctx.time
	var next: Array[float] = [0.0]
	var downed: bool = await until(func() -> bool:
		if ctx.time >= next[0]:
			next[0] = ctx.time + 3.0
			for i: int in 4:
				dev("spawn", {"ty": "brute", "pos": other.pos + Vector3(0.8 * cos(i * 1.6), 0.0, 0.8 * sin(i * 1.6))})
		return bool(ctx.row(other.id).get("down", false)), 40.0)
	dev("killall")
	return other.id if downed else -1

func _get_up_all() -> void:
	await school("holy", ["halo"], [id])
	var who: int = await down_bot()
	if who < 0:
		report(id, "could not trigger", "needs --bots=1 and the bot going down")
		return
	var at: Vector3 = ctx.players[who].pos
	await tp(at + Vector3(2.0, 0.0, 0.0), home_yaw)
	await cast("halo", at) # the ring on them
	await wait(1.5)
	face(at + Vector3.UP * 0.5)
	await shot(id)
	var up: bool = await until(func() -> bool: return not bool(ctx.row(who).get("down", false)), 8.0)
	verdict(id, up, "the downed friend was up again from my ring: %s, health %s" % [up, ctx.row(who).get("hp")])

# ---- toon ----
func _bigger_shadow() -> void:
	await school("toon", ["anvil"])
	var a: Dictionary = await cast("anvil", fwd(6.0))
	await wait(2.0)
	await learn_up("toon", id)
	var b: Dictionary = await cast("anvil", fwd(6.0))
	await wait(0.2)
	face(fwd(6.0))
	await shot(id)
	verdict(id, float(b.get("r", 0)) > float(a.get("r", 0)) * 1.3 and float(b.get("delay", 9)) < float(a.get("delay", 0)) * 0.8, "radius %s -> %s m, lands after %s -> %s s" % [a.get("r"), b.get("r"), a.get("delay"), b.get("delay")])

func _extra_flat() -> void:
	var t: Array[float] = []
	for up: bool in [false, true]:
		await school("toon", ["anvil"])
		if up:
			await learn_up("toon", id)
		var z: Array[int] = await crowd([Vector2(7.0, 0.0)])
		await cast("anvil", zed(z[0]).pos)
		t.append(await lasts(z[0], "flattened"))
		dev("killall")
	compare(t[0], t[1], 1.6, "flat for (s)")

func _deep_pockets() -> void:
	await school("toon", ["pocket_hole"])
	var most: Array[int] = [int(AbilityRules.numbers(ctx.stats, "pocket_hole")["most"])]
	var a: Dictionary = await cast("pocket_hole", fwd(7.0))
	await wait(5.0)
	await learn_up("toon", id)
	most.append(int(AbilityRules.numbers(ctx.stats, "pocket_hole")["most"]))
	var b: Dictionary = await cast("pocket_hole", fwd(7.0))
	await wait(0.6)
	face(fwd(7.0))
	await shot(id)
	verdict(id, most[1] == most[0] + 8 and float(b.get("ttl", b.get("secs", 0))) >= float(a.get("ttl", a.get("secs", 0))) + 3.9, "takes %d -> %d, open %s/%s -> %s/%s s" % [most[0], most[1], a.get("secs"), a.get("ttl"), b.get("secs"), b.get("ttl")])
	await wait(6.0)

func _big_ones_too() -> void:
	var gone: Array[bool] = []
	var dmg: Array[int] = []
	for up: bool in [false, true]:
		await school("toon", ["pocket_hole"])
		if up:
			await learn_up("toon", id)
		var z: Array[int] = await crowd([Vector2(7.0, 0.0)])
		var at: Vector3 = zed(z[0]).pos
		await freeze(false)
		await cast("pocket_hole", at)
		await wait(1.2)
		gone.append(zed(z[0]) == null or absf(zed(z[0]).pos.y - at.y) > 1.0)
		if up:
			await shot(id)
		await wait(7.0)
		dmg.append(damage_to(z[0]))
		dev("killall")
	verdict(id, not gone[0] and gone[1], "a Big Lad fell in: %s without, %s with (damage %d -> %d)" % [gone[0], gone[1], dmg[0], dmg[1]])

func _come_back() -> void:
	await school("toon", ["boxing_glove"])
	var a: Dictionary = await cast("boxing_glove", fwd(8.0) + Vector3.UP)
	await wait(1.5)
	await learn_up("toon", id)
	await home_again()
	var wall: float = ctx.grid.ray(home + Vector3.UP * 1.0, -Basis(Vector3.UP, home_yaw).z, 30.0)
	var z: Array[int] = await crowd([Vector2(wall - 2.5, 0.0)], "walker")
	await tp(fwd(wall - 8.0), home_yaw)
	await freeze(false)
	var b: Dictionary = await cast("boxing_glove", zed(z[0]).pos + Vector3.UP)
	var flat: bool = await until(func() -> bool: return has_status(z[0], "flattened"), 2.5)
	aim_at(z[0], 0.3)
	await shot(id)
	verdict(id, float(b.get("range", 0)) >= float(a.get("range", 0)) + 5.9 and flat, "reaches %s -> %s m, punched into the wall it is flat: %s" % [a.get("range"), b.get("range"), flat])

func _rubber() -> void:
	var cost: Array[float] = []
	for up: bool in [false, true]:
		await school("toon", ["anvil"])
		if up:
			await learn_up("toon", id)
		await home_again()
		ctx.abilities.select("x", "anvil")
		ctx.abilities.book.cds.clear()
		ctx.player.mana = ctx.player.max_mana
		face(fwd(6.0))
		keys.tap("jump")
		await wait(0.2)
		var was: float = ctx.player.mana
		keys.put("cast", true)
		await frames(3)
		keys.put("cast", false)
		await frames(3)
		cost.append(was - ctx.player.mana)
		await wait(2.0)
	verdict(id, cost[0] > 25.0 and cost[1] < cost[0] * 0.75, "mana for a Anvil in mid air %.1f -> %.1f" % cost)

func _heavy_things() -> void:
	await school("toon", ["anvil"], [id])
	await new_round(TOUGH)
	var seen: Dictionary = {}
	for i: int in 24:
		await cast("anvil", fwd(7.0))
		face(fwd(7.0) + Vector3.UP * 0.6)
		var what: String = ""
		for e: Dictionary in events("spell"):
			what = str(e.get("what", what))
		if what != "" and not seen.has(what):
			seen[what] = i + 1
			await wait(0.55) # on the floor and not yet gone
			await shot(id + "_" + what)
			await wait(5.5) # a cow stays: not in the next one's picture
		else:
			await wait(1.6)
		if seen.size() == 4:
			break
	verdict(id, seen.size() == 4, "seen in %s casts: %s" % [seen.values().max() if not seen.is_empty() else 24, ", ".join(seen.keys())])

# ---- shield ----
func _roomy() -> void:
	await school("shield", ["bubble"])
	var a: Dictionary = await cast("bubble")
	await wait(7.0) # one at a time: the first has to be gone
	await learn_up("shield", id)
	var b: Dictionary = await cast("bubble")
	await wait(0.5)
	await shot(id)
	verdict(id, float(b.get("r", 0)) >= float(a.get("r", 0)) + 0.9 and float(b.get("hits", 0)) >= float(a.get("hits", 0)) + 9.9, "bubble %s -> %s m, takes %s -> %s hits" % [a.get("r"), b.get("r"), a.get("hits"), b.get("hits")])
	await wait(7.0)

func _quiet_car() -> void:
	var reload: Array[float] = []
	var healed: Array[int] = []
	for up: bool in [false, true]:
		await school("shield", ["bubble"])
		if up:
			await learn_up("shield", id)
		await gun("smg")
		var z: Array[int] = await crowd([Vector2(1.0, 0.0)], "walker")
		dev("god")
		await wait(0.15)
		await freeze(false)
		await until(func() -> bool: return int(ctx.me.get("hp", 100)) < 80, 8.0)
		dev("god")
		dev("killall")
		var hp: int = int(ctx.me.get("hp", 100))
		await cast("bubble")
		await wait(1.0)
		healed.append(int(ctx.me.get("hp", 100)) - hp)
		reload.append(_reload_now())
		await wait(6.5)
		z.clear()
	verdict(id, healed[1] >= healed[0] + 6 and reload[1] < reload[0] * 0.8, "1 s in the bubble heals %d -> %d, reload %.2f -> %.2f s" % [healed[0], healed[1], reload[0], reload[1]])

func _cowcatcher() -> void:
	var n: Array = await number("shield", "shove_it", "range", fwd(8.0) + Vector3.UP)
	verdict(id, n[1] >= n[0] + 5.9, "Shield Charge runs %.1f -> %.1f m" % n)
	await wait(1.0)

func _with_interest() -> void:
	await school("shield", ["return_to_sender"])
	var a: Dictionary = await cast("return_to_sender")
	await wait(4.0) # the first one has to be over
	await learn_up("shield", id)
	var b: Dictionary = await cast("return_to_sender")
	await shot(id)
	var n: Array = [float(a.get("r", 0.0)), float(b.get("r", 0.0))]
	verdict(id, n[1] >= n[0] + 1.9, "Return to Sender reaches %.1f -> %.1f m" % n)
	await wait(3.0)

func _leftovers() -> void:
	await school("shield", ["bubble"], [id])
	await cast("bubble")
	await wait(0.5)
	var b: Dictionary = my_buff("damage_taken")
	verdict(id, absf(float(b.get("mul", 1.0)) - 0.65) < 0.01, "after a cast I take x%s damage" % b.get("mul"))
	await wait(7.0)

func _pop_goes() -> void:
	await school("shield", ["bubble"], [id])
	var z: Array[int] = await crowd([Vector2(4.0, 0.0)], "walker")
	await cast("bubble")
	mark()
	var bang: bool = await boom_seen(9.0)
	await wait(0.15)
	await shot(id)
	await wait(0.3)
	verdict(id, bang and damage_to(z[0]) > 0, "the ending bubble burst %s, a walker 4 m off took %d" % [bang, damage_to(z[0])])

func _hamster() -> void:
	await school("shield", ["bubble"], [id])
	await new_round(1)
	var z: Array[int] = await crowd([Vector2(5.0, 0.0)], "walker")
	await home_again()
	await cast("bubble")
	await wait(0.4)
	mark()
	keys.put("move_forward", true)
	keys.put("sprint", true)
	await wait(0.25)
	await shot(id)
	await wait(0.6)
	keys.let_go()
	await wait(0.4)
	var went: float = ctx.player.pos.distance_to(home)
	verdict(id, went > 4.0 and damage_to(z[0]) > 0, "rolled %.1f m inside it, the walker on the way took %d" % [went, damage_to(z[0])])
	await new_round(TOUGH)
	await wait(5.0)

# ---- Blip ----
## Longer Legs and its friend reach further than the usual room is long: home moves to the longest clear line there is.
func _long_line() -> void:
	var from: Vector3 = home
	var best: float = 0.0
	var at: Vector3 = home
	var yaw: float = home_yaw
	for ix: int in range(-24, 25):
		for iz: int in range(-24, 25):
			var p: Vector3 = from + Vector3(ix * 1.5, 0.0, iz * 1.5)
			if ctx.grid.blocked(p, 0.5, 1.8, 0.1) or absf(ctx.grid.floor_at(p + Vector3(0, 0.5, 0), p.y) - from.y) > 0.1:
				continue
			for n: int in 16:
				var y: float = n * TAU / 16.0
				var d := Vector3(-sin(y), 0.0, -cos(y))
				var l: float = INF
				for s: float in [-0.5, 0.0, 0.5]:
					l = minf(l, ctx.grid.ray(p + Vector3(d.z, 0.0, -d.x) * s + Vector3(0, 0.3, 0), d, 30.0))
				if l > best:
					best = l
					at = p
					yaw = y
	home = at
	home_yaw = yaw
	print("[tour] longest line %.1f m" % best)

func _blip_dist() -> float:
	await home_again()
	face(fwd(30.0) + Vector3.UP * 1.0)
	ctx.abilities.book.cds.clear()
	ctx.player.mana = ctx.player.max_mana
	await wait(0.3)
	keys.put("blip", true)
	await wait(0.2)
	keys.put("blip", false)
	await wait(0.4)
	return ctx.player.pos.distance_to(home)

func _buy_blip() -> void:
	dev("forget")
	dev("points", {"n": 200000})
	await wait(0.3)
	if not await use_item(ctx.grid.items_of("tutor")[0]):
		report(id, "WRONG", "the tutor gives no page")
		return
	var tree: Dictionary = Data.t("blip").get("tree", {})
	var todo: Array = tree.keys()
	var moved: bool = true
	while moved and not todo.is_empty():
		moved = false
		for u: String in todo.duplicate():
			var b: Button = ctx.hud.shop.find_child("up_" + u, true, false)
			if b == null or b.disabled:
				continue
			var had: int = points()
			await press_button("up_" + u)
			var got: bool = await until(func() -> bool: return have("blip", "ups", u), 1.5)
			verdict("blip.%s.buy" % u, got and had - points() == int(tree[u]["cost"]), "bought at the tutor by click for %d" % (had - points()))
			if got:
				todo.erase(u)
				moved = true
	if not todo.is_empty():
		report(id, "WRONG", "never became buyable: %s" % ", ".join(todo))
	await shot(id)
	ctx.hud.shop.close()
	await wait(0.3)
	verdict("blip.tab", await tab_shows(str(tree["spare"]["name"]), id + "_tab", true), "Tab lists the Blip upgrades")

func _blip_with(ups: Array) -> void:
	dev("forget")
	await wait(0.2)
	for u: String in ups:
		dev("learn", {"school": "blip", "up": u})
	await wait(0.4)

func _far() -> void:
	_long_line()
	await _blip_with([])
	var a: float = await _blip_dist()
	await _blip_with(["far"])
	var b: float = await _blip_dist()
	verdict(id, b >= a + 3.0, "Blip %.1f -> %.1f m" % [a, b])

func _farther() -> void:
	_long_line()
	await _blip_with(["far"])
	var a: float = await _blip_dist()
	await _blip_with(["far", "farther"])
	var b: float = await _blip_dist()
	verdict(id, b >= a + 4.0, "Blip %.1f -> %.1f m" % [a, b])

func _quick() -> void:
	var mana: Array[float] = []
	var cd: Array[float] = []
	for up: bool in [false, true]:
		await _blip_with([id] if up else [])
		await home_again()
		face(fwd(20.0) + Vector3.UP)
		ctx.abilities.book.cds.clear()
		ctx.player.mana = ctx.player.max_mana
		await wait(0.3)
		var was: float = ctx.player.mana
		keys.put("blip", true)
		await frames(3)
		keys.put("blip", false)
		await frames(3)
		mana.append(was - ctx.player.mana)
		cd.append(float(ctx.abilities.book.cds.get("blip", 0.0)))
		await wait(0.5)
	verdict(id, mana[1] < mana[0] * 0.85 and cd[1] < cd[0] * 0.7, "mana %.1f -> %.1f, ready again %.2f -> %.2f s" % [mana[0], mana[1], cd[0], cd[1]])

func _elbows() -> void:
	await _blip_with([id])
	await home_again()
	var z: Array[int] = await crowd([Vector2(14.5, 0.8)], "walker")
	await freeze(false)
	mark()
	await _blip_dist()
	var ring: bool = await saw("ring", 1.0)
	await shot(id)
	verdict(id, ring, "landing knocked around it: ring %s (walker at %s)" % [ring, zed(z[0]).pos if zed(z[0]) else "gone"])

func _spare() -> void:
	await _blip_with([id])
	await home_again()
	ctx.abilities.book.cds.clear()
	ctx.player.mana = 0.0
	face(fwd(20.0) + Vector3.UP)
	await wait(0.3)
	ctx.player.mana = 0.0
	keys.put("blip", true)
	await wait(0.2)
	keys.put("blip", false)
	await wait(0.4)
	var went: float = ctx.player.pos.distance_to(home)
	await shot(id)
	verdict(id, went > 5.0, "with no mana at all the spare Blip went %.1f m" % went)

func _decoy() -> void:
	await _blip_with([id])
	mark()
	await _blip_dist()
	var cut: bool = await saw("summon", 1.0, func(e: Dictionary) -> bool: return e.get("what") == "cutout")
	face(home + Vector3.UP)
	await wait(0.2)
	await shot(id)
	verdict(id, cut, "a cut-out stayed where I left: %s" % cut)

func _splat() -> void:
	await _blip_with(["elbows", id])
	await home_again()
	await new_round(TOUGH) # or the knock of Elbows Out finishes it
	var z: Array[int] = await crowd([Vector2(14.0, 0.5)], "walker")
	await _blip_dist()
	await wait(0.3)
	var flat: bool = has_status(z[0], "flattened")
	aim_at(z[0], 0.3)
	await shot(id)
	verdict(id, flat, "landed %.1f m from a walker, it is flat: %s" % [ctx.player.pos.distance_to(zed(z[0]).pos) if zed(z[0]) else -1.0, flat])

func _house_call() -> void:
	await _blip_with([id])
	var who: int = await down_bot()
	if who < 0:
		report(id, "could not trigger", "needs --bots=1 and the bot going down")
		return
	var at: Vector3 = ctx.players[who].pos
	var from: Vector3 = at + Basis(Vector3.UP, home_yaw).z * 8.0
	await tp(from, home_yaw)
	face(at + Vector3.UP * 0.3)
	ctx.abilities.book.cds.clear()
	ctx.player.mana = ctx.player.max_mana
	await wait(0.3)
	keys.put("blip", true)
	await wait(0.2)
	keys.put("blip", false)
	await wait(0.5)
	var refunded: bool = ctx.player.mana >= ctx.player.max_mana - 4.0
	var b: Dictionary = my_buff("revive_speed")
	verdict(id, not b.is_empty() and refunded, "landed %.1f m from the downed friend: mana back %s, revive x%s" % [ctx.player.pos.distance_to(at), refunded, b.get("mul")])

# ---- two schools, and a third ----
func _swap() -> void:
	dev("forget")
	dev("points", {"n": 200000})
	await wait(0.3)
	dev("learn", {"school": "fire", "up": "extra_meat"})
	dev("learn", {"school": "ice"})
	await wait(0.4)
	if not await use_item(altar("lightning")):
		report(id, "WRONG", "no page")
		return
	await wait(0.4)
	await shot(id + "_offer")
	var both: bool = ctx.hud.shop.find_child("swap_fire", true, false) != null and ctx.hud.shop.find_child("swap_ice", true, false) != null
	var had: int = points()
	await press_button("swap_fire")
	await until(func() -> bool: return schools().has("lightning"), 1.5)
	verdict(id, both and schools().has("lightning") and schools().has("ice") and not schools().has("fire") and had - points() == int(Data.row("schools", "lightning")["cost"]), "both offered %s; now %s, paid %d" % [both, schools().keys(), had - points()])
	ctx.hud.shop.close()
	await wait(0.3)
	if not await use_item(altar("fire")):
		return
	await press_button("swap_ice")
	await until(func() -> bool: return schools().has("fire"), 1.5)
	verdict(id + ".back", have("fire", "ups", "extra_meat"), "bought fire back: the old upgrade is still there %s" % have("fire", "ups", "extra_meat"))
	ctx.hud.shop.close()

func _triple_major() -> void:
	dev("forget")
	dev("points", {"n": 200000})
	await wait(0.3)
	dev("learn", {"school": "fire"})
	dev("learn", {"school": "ice"})
	dev("glow", {"id": "triple_major"})
	await wait(0.6)
	await use_item(altar("lightning"), false)
	await until(func() -> bool: return schools().has("lightning"), 1.5)
	verdict(id + ".third", schools().size() == 3, "a third school without giving one up: %s" % [schools().keys()])
	await wait(0.6)
	if not await use_item(altar("lightning")):
		report(id, "WRONG", "no page")
		return
	await wait(0.4)
	await shot(id)
	var paid: Array[int] = []
	for u: String in ["long_arcs", "loose_wire", "overload"]:
		var had: int = points()
		await press_button("up_" + u)
		await until(func() -> bool: return have("lightning", "ups", u), 1.5)
		paid.append(had - points())
	verdict(id + ".free", paid[0] == 0 and paid[1] == 0 and paid[2] > 0, "three upgrades cost %s" % [paid])
	ctx.hud.shop.close()

## The spell wheel with the real key: hold, move the mouse, let go.
func _wheel() -> void:
	await school("fire", ["fireball", "firewall", "mini_nuke"])
	ctx.abilities.select("x", "fireball")
	face(fwd(6.0))
	var was: String = ctx.abilities.selected
	keys.put("wheel", true)
	await wait(0.4)
	var open: bool = ctx.abilities.wheel_open
	for i: int in 6:
		keys.look(Vector2(30.0, 30.0))
		await frames(2)
	await shot(id)
	keys.put("wheel", false)
	await wait(0.3)
	verdict(id, open and ctx.abilities.selected != was, "wheel opened %s, picked %s -> %s" % [open, was, ctx.abilities.selected])
