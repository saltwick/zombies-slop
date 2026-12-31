extends TestCase
## Host, predicted keys and the view of someone who arrives in the middle.

const ID := "chain_lightning"

func _start() -> MagicRig:
	var r := MagicRig.new(2)
	r.p.spells.assign([ID, "ward"])
	r.sim.refresh_stats(r.p)
	return r

func _spells(r: MagicRig, a: String) -> Array:
	r.read()
	return SimRig.events(r.log, "spell").filter(func(e: Dictionary) -> bool: return e.a == a)

func test_tap_and_full_bar() -> void:
	var r := _start()
	var z: Zom = r.tank(r.at(7, 0))
	var q: Zom = r.tank(r.at(7, 3))
	r.at_zom(r.p, ID, z)
	r.run(0.1)
	r.let_go(r.p, ID)
	near(r.lost(z), 0.3, 0.001, "tap")
	near(r.lost(q), 0.285, 0.001, "jump")
	near(r.magic().ledger(r.p).mana, 65.0, 0.01, "35 mana")
	near(r.magic().ledger(r.p).ready[ID] - r.sim.now, 6.0, 0.001, "wait starts on release")
	r.rest(r.p)
	r.at_zom(r.p, ID, z)
	var after_tap: int = r.p.points
	r.hold(r.p, ID, 2.9, z.chest())
	eq(r.p.points, after_tap, "no extra hit points on each pulse")
	ok(r.p.mem.has("channel") and not r.magic().ledger(r.p).ready.has(ID), "still going")
	r.hold(r.p, ID, 0.1, z.chest())
	ok(not r.p.mem.has("channel"), "stopped at three seconds")
	near(r.magic().ledger(r.p).mana, 0.0, 0.01, "nothing left")
	near((r.lost(z) - 0.3) / 100.0, 0.3 / 35.0, 0.0001, "same damage per mana as a tap")
	near(r.lost(q), 0.95 * r.lost(z), 0.001, "jumps all the way through")
	eq(r.magic().refuses(r.p, ID), "cooldown", "spent")
	near(r.magic().ledger(r.p).ready[ID] - r.sim.now, 8.0, 0.01, "empty bar")
	eq(_spells(r, "stream").size(), 15, "five updates a second")
	r.done()

func test_search_and_steer() -> void:
	var r := _start()
	var a: Zom = r.tank(r.at(8, 0))
	var b: Zom = r.tank(r.at(-8, 0))
	var air: Vector3 = r.at(0, 9)
	r.cast(r.p, ID, air, {"seek": true})
	r.hold(r.p, ID, 0.6, air)
	r.let_go(r.p, ID)
	near(r.magic().ledger(r.p).mana, 100.0, 0.01, "no hit, no charge")
	r.cast(r.p, ID, air, {"seek": true})
	r.hold(r.p, ID, 0.4, a.chest())
	var first: float = r.lost(a)
	ok(first > 0.3, "found the first target")
	var left: float = r.magic().ledger(r.p).mana
	r.hold(r.p, ID, 1.0, air)
	near(r.magic().ledger(r.p).mana, left, 0.01, "no drain or regen between targets")
	r.hold(r.p, ID, 0.4, b.chest())
	near(r.lost(a), first, 0.001, "left behind")
	ok(r.lost(b) > 0.0, "follows the look")
	r.done()

func test_caps_both_direct_and_jump() -> void:
	var r := _start()
	r.sim.G["round"] = 40
	var a: Zom = r.dummy(r.at(6, 0), 2000.0)
	var b: Zom = r.dummy(r.at(6, 3), 2000.0)
	a.big = true
	b.big = true
	r.at_zom(r.p, ID, a)
	r.hold(r.p, ID, 3.0, a.chest())
	for z: Zom in [a, b]:
		near(1.0 - z.hp / z.max_hp, 0.006 * 100.0 / 35.0, 0.0001, "cap scales with the last partial hit too")
	r.done()

func test_one_bill_one_ball_and_longer_chain() -> void:
	var r := _start()
	for id: String in ["chain_more", "chain_ball"]:
		(r.sim.module("glowups") as Glowups).take(r.p, id)
	r.p.stats.hooks["cast"] = [{"source": "test", "e": {"hook": "cast", "do": "mana", "n": 1}}]
	var z: Zom = r.tank(r.at(8, 0))
	for i: int in 11:
		r.tank(r.at(8, 2 + i * 1.6))
	r.at_zom(r.p, ID, z)
	r.hold(r.p, ID, 1.0, z.chest())
	eq(_spells(r, "stream")[-1].targets.size(), 10, "nine jumps")
	eq(SimRig.events(r.log, "boon").size(), 1, "cast hook once")
	eq(r.magic().ledger(r.p).bills.size(), 1, "one multikill counter")
	eq(_spells(r, "ball").size(), 1, "one ball")
	r.let_go(r.p, ID)
	r.run(6.1)
	r.at_zom(r.p, ID, z)
	r.hold(r.p, ID, 0.4, z.chest())
	r.let_go(r.p, ID)
	eq(_spells(r, "ball").size(), 1, "the first ball stays")
	eq(_spells(r, "stream_end").size(), 2, "release reaches the hand both times")
	r.done()

func test_brain_fizz_and_on_the_house() -> void:
	var r := _start()
	r.p.perks.append("mana")
	r.sim.refresh_stats(r.p)
	var z: Zom = r.tank(r.at(7, 0))
	for i: int in 4:
		r.dummy(r.at(7, 1.7 + i * 1.2), r.rh * 0.45)
	r.at_zom(r.p, ID, z)
	r.hold(r.p, ID, 1.4, z.chest())
	var b: Dictionary = r.magic().ledger(r.p).bills[0]
	eq(b.kills, 4, "one running kill count")
	near(b.back, 0.5 * (35.0 + 2 * 4.4), 0.01, "half the spend when the third dies")
	eq(SimRig.events(r.log, "boon").size(), 1, "one refund")
	r.done()

	r = _start()
	(r.sim.module("glowups") as Glowups).take(r.p, "on_the_house")
	z = r.tank(r.at(8, 0))
	for i: int in 4:
		r.rest(r.p)
		r.at_zom(r.p, ID, z)
		r.hold(r.p, ID, 0.8, z.chest())
		r.let_go(r.p, ID)
	r.read()
	eq(SimRig.events(r.log, "cast").filter(func(e: Dictionary) -> bool: return e.free).size(), 1, "one echo on fourth press")
	eq(_spells(r, "stream_end").size(), 4, "echo stays a tap")
	near(r.magic().ledger(r.p).bills[0].back, 35.0, 0.01, "only the opener refunded")
	r.done()

func test_interruptions() -> void:
	for why: String in ["down", "dead", "lost", "leave", "blip", "swap", "slot", "fists"]:
		var r := _start()
		var z: Zom = r.tank(r.at(6, 0))
		r.at_zom(r.p, ID, z)
		r.hold(r.p, ID, 0.4, z.chest())
		match why:
			"down": r.sim.damage_player(r.p, 9999.0, z.pos)
			"dead": r.p.dead = true
			"lost": r.run(0.8)
			"leave": r.sim.leave(r.p)
			"blip": r.sim.message(r.p, {"t": "blip", "from": r.p.pos, "to": r.at(-5, 0)})
			"swap": r.magic().dropped(r.p, ID)
			"slot": r.p.cur += 1
			"fists": r.sim.module("gum").call("give", r.p)
		r.run(0.05)
		ok(not r.p.mem.has("channel") and r.magic().ledger(r.p).ready.has(ID), why + " starts the wait")
		eq(_spells(r, "stream_end").size(), 1, "one end on " + why)
		r.done()

func _rig() -> SpellRig:
	var rig := SpellRig.new()
	tree.root.add_child(rig)
	rig.start()
	rig.lag = 0.1
	rig.carry([ID, "ward"])
	var z: Zom = rig.magic.tank(rig.magic.at(0, -8))
	rig.face(z.chest())
	rig.run(0.2)
	return rig

func test_predict_blip_and_reset_at_100_ms_each_way() -> void:
	await tree.process_frame
	var rig := _rig()
	rig.face(rig.magic.at(0, -8))
	rig.tap("blip")
	var pos: Vector3 = rig.ctx.player.pos
	rig.run(0.5)
	rig.face(rig.magic.at(0, 8))
	rig.key("blip", true)
	near(rig.ab._deny_t, rig.ab.clock, 0.01, "early warning on press")
	rig.key("blip", false)
	eq(rig.ctx.player.pos, pos, "an early press never moves me")
	rig.run(4.5)
	rig.tap("blip")
	rig.run(0.4)
	eq(rig.heard("blip").size(), 2, "two accepted")
	eq(rig.heard("tp").size(), 0, "no rubber-band")
	eq(rig.heard("nocast").size(), 0, "early press stayed local")
	rig.ctx.send({"t": "dev", "cmd": "rest"})
	rig.run(0.4)
	eq(rig.ab.refuses("blip"), "", "Ready again clears the client too")
	near(rig.ctx.player.mana, 100.0, 0.01, "restored")
	rig.free()

func test_double_tap_before_the_first_reply() -> void:
	await tree.process_frame
	var rig := _rig()
	(rig.magic.sim.module("glowups") as Glowups).take(rig.p, "undo_button")
	var from: Vector3 = rig.ctx.player.pos
	rig.face(rig.magic.at(0, -8))
	rig.tap("blip")
	ok(rig.ab.blip.can_return(), "tap again right away")
	rig.tap("blip")
	rig.run(0.5)
	eq(rig.heard("blip").size(), 2, "there and back")
	ok(rig.ctx.player.pos.distance_to(from) < 0.1, "back at the start")
	eq(rig.ab.refuses("blip"), "cooldown", "ordinary wait still running")
	ok(not rig.ab.blip.can_return(), "only once")
	rig.free()

func test_client_channels_and_stops_at_100_ms_each_way() -> void:
	await tree.process_frame
	var rig := _rig()
	rig.key("cast", true)
	rig.run(1.0)
	ok(rig.ab.input.arms_full(), "same gun lock as Ward")
	ok(rig.ctx.player.mana < 50.0 and rig.ctx.player.mana > 41.0, "visible drain")
	ok(rig.ab.schools.lightning._arcs.visible_instance_count > 0, "continuous geometry")
	rig.run(2.5)
	ok(rig.ab.running == null and rig.ab.input.key == "", "hands free when empty")
	ok(rig.ctx.player.mana < 5.0, "drained")
	ok(rig.ab.cds[ID] > 0.0, "cooling from the end")
	eq(rig.ab.schools.lightning._arcs.visible_instance_count, 0, "nothing left hanging")
	eq(rig.heard("cast").size(), 1, "one cast")
	ok(rig.ctx.said.filter(func(m: Dictionary) -> bool: return m.t == "cast").size() <= 18, "no per-frame traffic")
	rig.free()

func test_menu_chat_pause_and_swaps() -> void:
	await tree.process_frame
	for why: String in ["menu", "chat", "pause", "wheel", "blip", "ward", "release"]:
		var rig := _rig()
		var hud := Hud.new()
		hud.chat = ChatBox.new()
		rig.ctx.hud = hud
		rig.key("cast", true)
		rig.run(0.6)
		match why:
			"menu": hud.pause_open = true
			"chat": hud.chat.typing = true
			"pause": rig.ab.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"wheel": rig.ab.wheel_open = true
			"blip": rig.key("blip", true)
			"ward": rig.key("cast2", true)
			"release": rig.key("cast", false)
		rig.run(0.4)
		ok(not rig.ab.input.channeling() and not rig.p.mem.has("channel"), why + " stops both")
		eq(rig.heard("spell", "stream_end").size(), 1, why + " once")
		hud.chat.free()
		hud.free()
		rig.free()

## "i should be able to cast chain lightning without a target to electrify this water"
func test_into_water() -> void:
	var made: Dictionary = preload("res://tests/test_magic_reactions.gd").pool_map()
	for held: bool in [false, true]:
		var r := _start()
		r.sim.grid = MapGrid.compile(made)
		r.sim.nav.setup(r.sim.grid)
		r.sim.surfaces.call("reset", "play")
		r.sim.surfaces.call("on_start")
		r.p.pos = Vector3(44, 0, 40)
		var at := Vector3(54, 1, 40)
		r.cast(r.p, ID, at, {"seek": true})
		if held:
			r.hold(r.p, ID, 1.0, Vector3(54, 1, 40))
		else:
			r.run(0.1)
		r.let_go(r.p, ID, at)
		r.run(0.05)
		ok(r.surf(at, "live_water") != null, "the water is live")
		if held:
			ok(r.magic().ledger(r.p).mana < 50.0, "holding costs as much as on a zombie")
			ok(_spells(r, "stream")[-1].has("at"), "everybody sees where it goes in")
		else:
			near(r.magic().ledger(r.p).mana, 65.0, 0.5, "one tap, one price")
		ok(r.magic().ledger(r.p).ready.has(ID), "and the wait starts")
		var z: Zom = r.tank(Vector3(54, 0, 40))
		r.run(1.0)
		ok(r.lost(z) > 0.0, "whoever comes in later gets it too")
		r.done()
	var r := _start()
	r.sim.grid = MapGrid.compile(made)
	r.p.pos = Vector3(44, 0, 40)
	ok(not AbilityRules.water_aim(r.sim.grid, r.eye(r.p), Vector3(1, 0.1, 0).normalized(), 26.0).is_finite(), "not when I look over it")
	ok(not AbilityRules.water_aim(r.sim.grid, r.eye(r.p), Vector3(-1, -0.2, 0).normalized(), 26.0).is_finite(), "not on dry floor")
	r.done()
