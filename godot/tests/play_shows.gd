extends Scenario
## The set pieces of the autopilot (scenarios/play_auto.gd): every gun, every spell, going down, losing.

var keys := PlayKeys.new()
var watch := PlayWatch.new()
var pilot: PlayPilot

func _alive() -> bool:
	return App.state == "game" and App.ctx == ctx and ctx != null and not ctx.player.dead

## Every gun in the hand against a real crowd.
func _guns() -> void:
	var list: PackedStringArray = Args.text("guns").split(",")
	if Args.text("guns") == "all" or not Args.all["guns"] is String:
		list = PackedStringArray(E.WEAPONS)
	pilot.toys = false
	for id: String in list:
		if not _alive():
			return
		watch.doing = "gun " + id
		dev("give", {"w": id, "tier": Args.num("tier", -1), "pap": Args.has("pap")})
		if not await until(func() -> bool: return ctx.weapons.current == id, 1.5):
			watch.bad("no_gun", "%s was given but %s is in the hands" % [id, ctx.weapons.current])
			continue
		dev("spawn", {"n": 5, "ty": "walker"})
		var before: int = int(ctx.me.get("kills", 0))
		await wait(0.6)
		watch.picture("gun_%s_hold" % id)
		await until(func() -> bool: return keys.down.get("fire", false), 2.0)
		await wait(0.07)
		watch.picture("gun_%s_fire" % id)
		await wait(1.5)
		watch.picture("gun_%s_mid" % id)
		if ctx.weapons.kind() and (ctx.weapons.kind().uses_ads() or id in ["shield", "cards", "blade"]):
			keys.put("ads", true)
			await wait(0.35)
			watch.picture("gun_%s_ads" % id)
			keys.put("ads", false)
		await wait(0.6)
		watch.log_line("gun %s: %d kills, ammo %s" % [id, int(ctx.me.get("kills", 0)) - before, ctx.weapons.ammo])
	pilot.toys = true

## Every spell: picked on the wheel with the mouse, then cast into a crowd.
func _spells() -> void:
	var list: Array = Data.t("schools").keys() if Args.text("spells") in ["", "all"] else Array(Args.text("spells").split(","))
	pilot.toys = false
	for school: String in list:
		dev("forget")
		await wait(0.2)
		dev("learn", {"school": school})
		if not Args.has("plain"): # with everything a glow-up can make of it
			for spell: String in Data.row("schools", school)["spells"]:
				dev("spell", {"id": spell, "slot": (Data.row("schools", school)["spells"] as Array).find(spell), "with": (Data.row("spells", spell).get("with", {}) as Dictionary).keys()})
		if not await until(func() -> bool: return AbilityRules.schools_in(ctx.me.get("spells", [])).has(school), 1.5):
			watch.bad("no_school", school)
			continue
		await wait(0.3)
		for spell: Variant in (ctx.me["spells"] as Array).duplicate():
			if not _alive():
				return
			watch.doing = "spell %s" % spell
			dev("spawn", {"n": 7, "ty": "walker"})
			ctx.player.mana = ctx.player.max_mana
			await _wheel(str(spell))
			await until(func() -> bool: return pilot.crowd >= 3 and pilot.foe != null and pilot.near < 11.0, 4.0)
			var n: int = watch.counts.get("cast", 0)
			var key: String = SpellInput.KEYS[maxi((ctx.me["spells"] as Array).find(spell), 0)]
			dev("rest")
			keys.put(key, true)
			await wait(0.3)
			watch.picture("cast_%s_aim" % spell)
			await wait(1.4 if str(Data.row("spells", str(spell)).get("target", "")) in ["hold", "line", "charge"] else 0.15)
			keys.put(key, false)
			for i: int in 5:
				await wait(0.22)
				watch.picture("cast_%s_%d" % [spell, i])
			var went: bool = watch.counts.get("cast", 0) > n
			watch.log_line("spell %s: %s, mana %d" % [spell, "cast" if went else "NOTHING HAPPENED", int(ctx.player.mana)])
			if not went:
				watch.bad("dead_button", "spell %s, picked %s" % [spell, ctx.abilities.selected])
			await wait(1.0)
	pilot.toys = true

## Opens the wheel and points at the spell, only to see that it is there. The cast itself uses the spell's own key.
func _wheel(spell: String) -> void:
	var wheel: HudWheel = ctx.hud.part("HudWheel")
	keys.put("wheel", true)
	await wait(0.22)
	var at: int = -1
	for i: int in wheel.items.size():
		if str(wheel.items[i]["id"]) == spell:
			at = i
	if at < 0:
		watch.bad("wheel", "%s is not on the wheel" % spell)
	watch.picture("wheel_" + spell)
	await get_tree().process_frame
	keys.put("wheel", false)
	await wait(0.2)
	ctx.spell_keys.drop()

# ---- down and out ----
func _faint() -> void:
	watch.doing = "letting them have me"
	pilot.passive = true
	if not await until(func() -> bool: return not _alive() or ctx.player.down, 60.0):
		watch.bad("faint", "60 s of standing still and nobody got me")
	pilot.passive = false
	if not _alive():
		return
	for i: int in 3:
		await wait(0.8)
		watch.picture("downed_%d" % i)
	var up: bool = await until(func() -> bool: return not _alive() or not ctx.player.down, 45.0)
	watch.log_line("revived by a friend: %s" % [up and _alive()])
	watch.picture("revived")

func _lose() -> void:
	watch.doing = "losing"
	pilot.passive = true
	keys.let_go()
	if int(ctx.G.get("round", 1)) < 20: # else it takes minutes
		dev("round", {"n": 25})
	dev("spawn", {"n": 16, "ty": "runner"})
	var over: bool = await until(func() -> bool: return App.state == "over", 60.0)
	check(over, "losing leads to the end screen")
	if not over:
		return
	await wait(0.6)
	watch.picture("over_0")
	await wait(1.5)
	watch.picture("over_1")
	var root: UiRoot = App.ui as UiRoot
	var lob: StickerButton = null
	for b: Node in root.base.find_children("*", "StickerButton", true, false):
		if (b as StickerButton).text == Data.text("over_lobby"):
			lob = b
	check(lob != null, "the end screen has a lobby button")
	if lob == null:
		return
	watch.ctx = null
	pilot.queue_free()
	pilot = null
	await wait(0.3)
	await keys.click(lob)
	check(await until(func() -> bool: return App.state == "lobby", 4.0), "back in the lobby by clicking")
	await wait(1.0)
	watch.picture("lobby")
	await wait(0.4)
