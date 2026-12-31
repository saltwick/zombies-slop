extends TestCase
## The client side of Blip and spells against the real sim: what I see at once is what the sim says a moment later.

var rig: SpellRig

func _start(school: String = "", ups: Array = []) -> void:
	await tree.process_frame
	rig = SpellRig.new()
	tree.root.add_child(rig)
	rig.start()
	if school != "":
		rig.learn(school, ups)

func _done() -> void:
	rig.queue_free()
	await tree.process_frame

func _at(x: float, z: float) -> Vector3:
	return rig.p.pos + Vector3(x, 0, z)

func test_blip_lands_where_the_sim_lets_it_at_any_frame_rate() -> void:
	for fps: float in [30.0, 60.0, 240.0]:
		await _start()
		rig.face(_at(0, -9))
		var from: Vector3 = rig.ctx.player.pos
		rig.key("blip", true)
		rig.run(0.3, fps)
		rig.key("blip", false)
		var mine: Vector3 = rig.ctx.player.pos
		ok(mine.distance_to(from) > 6.0, "moved in the same frame at %d fps" % fps)
		rig.run(0.5, fps)
		eq(rig.heard("blip").size(), 1, "one Blip")
		eq(rig.heard("nocast").size(), 0, "not refused")
		ok(rig.p.pos.distance_to(mine) < 0.3, "the sim has me where I am: %s %s" % [rig.p.pos, mine])
		near(rig.ctx.player.mana, float(rig.magic.magic().ledger(rig.p).mana) if rig.magic.magic().ledger(rig.p).get("mana") is float else rig.ctx.player.mana, 4.0, "same mana")
		await _done()

func test_a_refused_blip_gives_everything_back() -> void:
	await _start()
	var from: Vector3 = rig.ctx.player.pos
	rig.magic.magic().ledger(rig.p).ready["blip"] = rig.magic.sim.now + 60.0 # the sim knows of a wait that I do not
	rig.face(_at(0, -9))
	rig.key("blip", true)
	rig.frame(0.016)
	rig.key("blip", false)
	var after: float = rig.ctx.player.mana
	rig.run(0.6)
	ok(rig.heard("nocast").size() >= 1, "refused")
	ok(rig.ctx.player.pos.distance_to(from) < 1.0, "back where I was: %s" % rig.ctx.player.pos.distance_to(from))
	ok(rig.ctx.player.mana > after, "mana is back")
	near(float(rig.ab.cds.get("blip", 0.0)), 0.0, 0.01, "no wait")
	await _done()

## Presses the key of the slot it is in for so long.
func _cast(spell: String, secs: float = 0.05) -> void:
	rig.key(rig.slot_key(spell), true)
	rig.run(secs)
	rig.key(rig.slot_key(spell), false)

func test_every_spell_is_accepted_and_ends() -> void:
	var hold: Dictionary = {"firewall": 0.8, "ward": 1.5, "smite": 0.2, "ice_wall": 0.3}
	var tricks: Dictionary = {"fireball": ["", "charge", "nuke"], "frost_shot": ["", "slide"], "chain_lightning": ["", "ball"], "toon_trouble": ["", "piano"], "ward": ["", "throw"]}
	for spell: String in AbilityRules.all_spells():
		for trick: String in tricks.get(spell, [""]):
			await _start()
			rig.carry(["", spell] if spell != "fireball" else [spell])
			if trick != "":
				rig.magic.trick(rig.p, spell, trick)
			var what: String = spell + " " + trick
			rig.magic.tank(_home() + Vector3(0, 0, -6))
			rig.ctx.player.mover.place(_home())
			rig.p.pos = _home()
			rig.run(0.2)
			rig.face(_home() + Vector3(0, 0.05, -6) if str(Data.row("spells", spell)["target"]) in ["spot", "paint", "wall"] else _home() + Vector3(0, 1.1, -6))
			rig.log.clear()
			_cast(spell, 2.6 if trick in ["charge", "nuke"] else 1.4 if trick == "slide" else float(hold.get(spell, 0.05)))
			rig.run(0.5)
			eq(rig.heard("nocast").size(), 0, what + " is not refused: " + str(rig.heard("nocast")))
			ok(rig.heard("cast").any(func(m: Dictionary) -> bool: return m["spell"] == spell), what + " was cast")
			var theirs: float = rig.magic.magic().ledger(rig.p).mana
			ok(absf(rig.ctx.player.mana - theirs) < 6.0, "%s: my mana is the host's: %.1f %.1f" % [what, rig.ctx.player.mana, theirs])
			rig.run(3.0, 20.0)
			ok(rig.ab.running == null and rig.ab.input.key == "", what + " lets go of my hands")
			eq(rig.ab.moves.mode, SpellMoves.NONE, what + " lets go of my legs")
			near(rig.ab.moves.slow * rig.ab.moves.fast, 1.0, 0.001, what + " leaves my speed alone")
			rig.run(SpellCasting.FORGET + 1.0, 20.0)
			eq(rig.ab._shows.values().map(func(q: SpellShow) -> String: return q.spell), [], what + ": no cast is remembered for ever")
			await _done()

func _home() -> Vector3:
	return Vector3(40, 0, 50)

func test_no_mana_costs_nothing_and_sends_nothing() -> void:
	await _start()
	rig.carry(["fireball"])
	rig.ctx.player.mana = 1.0
	rig.ctx.said.clear()
	rig.tap("cast")
	ok(not rig.ctx.said.any(func(m: Dictionary) -> bool: return m["t"] == "cast"), "nothing is sent")
	rig.ctx.player.mana = 100.0
	rig.tap("cast")
	near(rig.ctx.player.mana, 100.0 - AbilityRules.mana_cost(rig.ctx.stats, "fireball", false, false), 1.0, "one price")
	rig.ctx.said.clear()
	rig.tap("cast")
	ok(not rig.ctx.said.any(func(m: Dictionary) -> bool: return m["t"] == "cast"), "and one wait")
	rig.tap("cast2")
	ok(not rig.ctx.said.any(func(m: Dictionary) -> bool: return m["t"] == "cast"), "an empty slot casts nothing")
	await _done()

func test_each_key_its_spell_and_the_left_mouse_what_is_in_hand() -> void:
	await _start()
	rig.carry(["fireball", "thunder"])
	rig.face(_at(0, -9))
	rig.tap("cast2")
	rig.run(0.3)
	eq(rig.heard("cast").map(func(m: Dictionary) -> String: return m["spell"]), ["thunder"], "the second key")
	rig.tap("cast")
	rig.run(0.3)
	eq(rig.heard("cast").size(), 2, "and the first, in the same second")
	rig.run(8.0)
	rig.ab.input.take_in_hand("fireball")
	ok(rig.ab.input.arms_full(), "the gun is away")
	rig.tap("fire")
	rig.run(0.3)
	eq(rig.heard("cast").size(), 3, "the left mouse casts it")
	ok(not rig.ab.input.arms_full(), "and the gun is back")
	await _done()

func test_the_ward_slows_me_and_too_many_push_me() -> void:
	await _start()
	rig.carry(["ward"])
	rig.lag = 0.05
	var m: Mover = rig.ctx.player.mover
	rig.ctx.player.yaw = 0.0
	m.yaw = 0.0
	rig.key("cast", true)
	m.fwd = 1.0
	m.can = true
	var from: Vector3 = m.pos
	rig.run(1.0)
	near(from.z - m.pos.z, 4.3, 0.9, "nobody there: nearly walking speed")
	for i: int in 24:
		var z: Zom = rig.magic.sim.add_zombie("walker", m.pos + Vector3((i % 6) * 0.8 - 2.0, 0, -2.6 - floori(i / 6.0) * 0.8), 0.0)
		z.state = E.ZS.CHASE
		z.hp = 1.0e7
		z.max_hp = 1.0e7
	rig.run(0.6)
	from = m.pos
	rig.run(1.5)
	ok(from.z - m.pos.z < 2.0, "a crowd holds me: %.1f m" % (from.z - m.pos.z))
	for i: int in 8:
		var z: Zom = rig.magic.sim.add_zombie("brute", m.pos + Vector3((i % 4) * 1.4 - 2.1, 0, -3.0 - floori(i / 4.0) * 1.6), 0.0)
		z.state = E.ZS.CHASE
		z.hp = 1.0e7
		z.max_hp = 1.0e7
	rig.ctx.player.mana = 100.0
	rig.magic.rest(rig.p)
	rig.run(0.8)
	from = m.pos
	rig.run(1.0)
	ok(m.pos.z > from.z, "and Big Lads push me back: %.2f m" % (m.pos.z - from.z))
	rig.key("cast", false)
	rig.run(0.3)
	eq(rig.ab.moves.mode, SpellMoves.NONE, "free again")
	await _done()

func test_the_wall_lifts_me_and_carries_me() -> void:
	await _start()
	rig.carry(["ice_wall"])
	var m: Mover = rig.ctx.player.mover
	rig.ctx.player.pitch = -1.4
	rig.ctx.player.yaw = 0.0
	_cast("ice_wall")
	rig.run(1.2)
	ok(m.pos.y > 2.0 and m.pos.y < 3.4, "up I go: %.2f" % m.pos.y)
	ok(m.on_ground, "and stand on it")
	ok(rig.p.pos.distance_to(m.pos) < 0.5, "the host agrees")
	var blocks: IceBlocks = rig.ab.input.blocks
	ok(blocks.mine(rig.p.id) != 0, "mine")
	rig.run(12.5, 30.0)
	ok(m.pos.y < 0.1, "and down again when it goes: %.2f" % m.pos.y)
	eq(blocks.mine(rig.p.id), 0, "no trace")
	await _done()

func test_hurry_shortens_only_what_it_names() -> void:
	await _start("fire")
	rig.ab.book.cds = {"blip": 3.0, "fireball": 5.0, "anvil": 4.0}
	rig.ctx.emit("boon", {"k": "boon", "what": "cooldown:fire", "n": 2.0})
	near(rig.ab.cds["fireball"], 3.0, 0.001, "fire waits less")
	near(rig.ab.cds["anvil"], 4.0, 0.001, "toon does not")
	rig.ctx.emit("boon", {"k": "boon", "what": "cooldown:spells", "n": 1.0})
	near(rig.ab.cds["blip"], 3.0, 0.001, "Blip is no spell")
	near(rig.ab.cds["anvil"], 3.0, 0.001, "all spells")
	await _done()

func test_the_wall_i_paint_is_the_wall_that_burns() -> void:
	await _start()
	rig.carry(["firewall"])
	rig.face(_at(-4, -6))
	rig.key("cast", true)
	for i: int in 60:
		rig.face(_at(-4 + i * 0.12, -6) + Vector3(0, 0.02, 0))
		rig.frame(1.0 / 60.0)
	var head: Vector3 = Vector3.INF
	for s: SpellShow in rig.ab.schools["fire"].get("_paint"):
		head = (s.bag["stream"] as FireStream).head()
	rig.key("cast", false)
	rig.run(0.4)
	ok(head.is_finite(), "I see the head")
	var fire: SurfacePatch = rig.magic.surf(head, "fire")
	ok(fire != null or rig.magic.surf(head + Vector3(-0.8, 0, 0), "fire") != null, "fire lies where the head was")
	await _done()

func test_the_ride_goes_and_ends_the_same_on_both_sides() -> void:
	await _start()
	rig.carry(["frost_shot"])
	rig.magic.trick(rig.p, "frost_shot", "slide")
	rig.face(_at(0, -20) + Vector3(0, 6, 0))
	var from: Vector3 = rig.ctx.player.pos
	rig.key("cast", true)
	rig.run(1.7)
	eq(rig.ab.moves.mode, SpellMoves.RIDE, "riding")
	ok(rig.ctx.player.pos.distance_to(from) > 6.0, "fast: %.1f m" % rig.ctx.player.pos.distance_to(from))
	ok(rig.ctx.player.pos.y > 0.4, "and up")
	ok(rig.p.pos.distance_to(rig.ctx.player.pos) < 2.0, "the sim follows")
	rig.ctx.player.mover.press_jump()
	rig.run(0.3)
	eq(rig.ab.moves.mode, SpellMoves.NONE, "a jump gets me off")
	ok(not rig.magic.sim.module("ice_ride").call("riding", rig.p), "the sim knows")
	rig.key("cast", false)
	rig.run(8.1)
	rig.key("cast", true)
	rig.run(1.3)
	eq(rig.ab.moves.mode, SpellMoves.RIDE, "once more")
	rig.key("cast", false)
	rig.run(0.2)
	eq(rig.ab.moves.mode, SpellMoves.NONE, "letting go ends it too")
	await _done()
