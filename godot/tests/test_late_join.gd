extends TestCase
## Two clients in the same room. One saw the casts and shots. The other starts at the welcome.

func _client(sim: Sim, pid: int) -> Game:
	var net := NetClient.new()
	net.my_id = pid
	net.link = Link.new() # feed the encoded welcome without opening a socket
	var load_game := preload("res://client/game_load.gd").new()
	load_game.configure(WorldState.build(sim), pid)
	load_game.context.grid = MapGrid.compile(sim.grid.map)
	var g := Game.new()
	g.process_mode = Node.PROCESS_MODE_DISABLED
	tree.root.add_child(g)
	g.setup(net, load_game)
	g.ctx.player.auto = true
	g._add(Toys.new(), "Toys")
	g._add(SpellCasting.new(), "Abilities")
	g.ctx.emit("g", g.ctx.G)
	g.ctx.emit("phase", {"now": "play"})
	net.message.connect(g.on_message)
	return g

func _deliver(g: Game, packets: Array) -> void:
	for packet: Array in packets:
		if packet[0] in [0, g.ctx.my_id] and packet[1] != g.ctx.my_id:
			g.ctx.net._handle(Protocol.decode_server(Protocol.encode(packet[2])))
	g.get_node("EntitySync")._process(0.05)
	g.get_node("Toys").update(0.016)

func _look(g: Game) -> Dictionary:
	var toys: Toys = g.get_node("Toys")
	var ab: SpellCasting = g.get_node("Abilities")
	var fields: Array = []
	for f: Variant in toys.of("wonder")._holes + toys.of("wonder")._swarms:
		if f.on:
			fields.append(f.f)
	var domes: Array = []
	for d: SpellDomes.Dome in ab.ground.domes._d:
		if d.id != 0:
			domes.append([d.id, d.hits, d.most])
	return {
		"feet": g.ctx.ground.patches, "patches": ab.ground.patches.keys(), "domes": domes,
		"walls": ab.input.blocks.walls.keys(), "fields": fields, "rush": ab.schools.lightning._rush.keys(),
		"angels": ab.schools.holy._angels.map(func(a: Variant) -> int: return a.pid),
		"ward": ab._shows.values().filter(func(s: SpellShow) -> bool: return s.spell == "ward").size(),
		"bunnies": toys.of("bunnies")._all.keys(), "traps": toys.of("card_effects")._mats.keys(),
		"friends": toys.of("summons")._g.keys(), "clamps": toys.of("card_effects")._clamps.keys(),
		"status": g.ctx.zombies.values().map(func(z: ZView) -> int: return z.status),
	}

func test_the_room() -> void:
	await tree.process_frame
	var sim := Sim.new().setup({"map": "resort", "dev": true, "seed": 5})
	var host := sim.join({"name": "Host"})
	var early := sim.join({"name": "First"})
	sim.take_outbox()
	sim.start()
	sim.hold_rounds = true
	var at := host.pos + Vector3.FORWARD * 3.0
	var z := sim.add_zombie("walker", at, 0.0)
	var first := _client(sim, early.id)
	sim.outbox.append([0, 0, Snapshot.build(sim)])
	_deliver(first, sim.take_outbox())
	sim.now += 0.05
	sim.start_fx("double", 20.0)
	sim.module("dev_tools").dev(host, {"cmd": "doors"})
	sim.module("bar").drink(host, Data.t("drinks").keys()[0])
	for id: String in sim.module("silly").duck_ids():
		sim.module("silly").duck(host, id)
	sim.module("surges").on_use(host, sim.grid.items.wave)
	sim.module("surges").on_use(host, sim.grid.items.steam)
	for item: Dictionary in sim.grid.items_of("slots"):
		sim.module("slots").on_use(host, item)
	sim.status.add(z, "frozen", 8.0)
	sim.module("wonder").fire(host, at, Guns.fresh("hole"))
	sim.module("wonder").fire(host, at, Guns.fresh("bees"))
	sim.give_weapon(host, "cards")
	var cards := sim.module("cards")
	CardSummons.mat(cards, host, false, {"pid": host.id}, "mat")
	CardSummons.bunny(cards, host, false, {"pid": host.id})
	cards.clamp_trap(host, false, {"pid": host.id}, z.pos)
	CardSummons.summon(cards, "moth", host, false, {"pid": host.id})
	var a: Abilities = sim.module("abilities")
	for spell: String in ["guardian_angel", "rush", "bubble", "ice_wall"]:
		a.free_cast(host, spell, 1.0, at)
	for s: SurfacePatch in sim.surfaces.patches.values():
		if s.is_dome():
			SurfaceWork.blow(sim.surfaces, s, z, 10.0, z.pos)
	var c := a._make(host, "ward")
	c.o = SpellKit.eye(host)
	c.d = Vector3.FORWARD
	a.tell(c)
	SpellsWard.begin(a, c)
	sim.surfaces.add("ice", host.pos, {"by": host})
	sim.send_state()
	sim.outbox.append([0, 0, Snapshot.build(sim)])
	_deliver(first, sim.take_outbox())
	sim.now += 0.4
	sim.module("silly").sit(early)
	var late := sim.join({"name": "Last"})
	var packets := sim.take_outbox()
	var last := _client(sim, late.id)
	_deliver(first, packets)
	_deliver(last, packets)
	var before := _look(first)
	var after := _look(last)
	for key: String in before:
		ok(before[key] > 0 if key == "ward" else not before[key].is_empty(), "room has " + key)
		eq(after[key], before[key], "joined during " + key)
	eq(after.fields.size(), 2, "both guns")
	eq(after.ward, 1, "one ward")
	eq(first.ctx.G, last.ctx.G, "same room, players, machines and power-ups")
	ok(last.ctx.G.fx.double > 0.0 and last.ctx.G.surges.wave.s == "warn", "active double and wave")
	eq(last.ctx.G.chair, early.id, "occupied chair")
	eq(last.ctx.grid.open, first.ctx.grid.open, "open doors")
	ok(not last.ctx.row(host.id).drinks.is_empty(), "active drink")
	SpellLedger.of(sim, early).cool(sim, early, "blip", 6.0)
	sim.leave(early)
	sim.module("wonder").end_all()
	sim.take_outbox()
	sim.join({"name": "First", "token": early.token})
	_deliver(first, sim.take_outbox())
	eq(_look(first).fields, [], "a reconnect drops expired fields")
	eq(first.ctx.abilities.cds.get("blip"), 6.0, "a reconnect keeps cooldowns")
	for g: Game in [first, last]:
		g.ctx.dispose()
		g.free()
	sim.dispose()

func test_boss_attacks_keep_their_place() -> void:
	var sim := Sim.new().setup({"seed": 5})
	var p := sim.join({"name": "Host"})
	sim.start()
	var boss: BossModule = sim.module("boss")
	boss.start_fight()
	boss.moves._do_sweep()
	boss.moves.ring(p.pos, 0.3, 10.0, 4.0, 10.0)
	sim.now += 1.5
	var seen: Dictionary = {}
	for e: Dictionary in boss.join_events(p):
		seen[e.a] = e
	near(seen.wave.wait, -1.2, 0.001, "ring is already travelling")
	near(seen.sweep.wait + seen.sweep.dur, boss.moves.beams.end - sim.now, 0.001, "same time to dodge")
	eq(seen.sweep.id, boss.boss.id, "the live boss")
	sim.dispose()

func test_join_at_results() -> void:
	var sim := Sim.new().setup({"seed": 5})
	var p := sim.join({"name": "Host"})
	sim.start()
	p.mem["reactions"] = 9
	sim.G.quest.step = 6
	sim.module("rounds").over()
	sim.take_outbox()
	sim.join({"name": "Late"})
	var result: Dictionary = {}
	for packet: Array in sim.take_outbox():
		if packet[2].t == "g":
			result = packet[2].result
	eq(result.stats.size(), 1, "only the finisher gets an award")
	eq(result.stats[0].reactions, 9, "final counts")
	ok(result.won, "won before joining")
	sim.dispose()

func test_hold_chain_join_in_the_middle() -> void:
	await tree.process_frame
	var r := MagicRig.new()
	r.p.spells.assign(["chain_lightning", ""])
	r.sim.refresh_stats(r.p)
	var z: Zom = r.tank(r.at(6, 0))
	r.tank(r.at(6, 2))
	r.at_zom(r.p, "chain_lightning", z)
	r.hold(r.p, "chain_lightning", 0.8, z.chest())
	var late: SimPlayer = r.join("Late")
	var g: Game = _client(r.sim, late.id)
	var ab: SpellCasting = g.ctx.abilities
	_deliver(g, r.sim.take_outbox())
	ab._process(0.016)
	eq(ab.schools.lightning._arcs.visible_instance_count, 2, "joined during both arcs")
	eq(ab.schools.lightning._streams.size(), 1, "one loop")
	ok(ab.running == null, "guest hands free")
	r.let_go(r.p, "chain_lightning")
	_deliver(g, r.sim.take_outbox())
	ab._process(0.016)
	eq(ab.schools.lightning._streams.size(), 0, "gone on release")
	eq(ab.schools.lightning._arcs.visible_instance_count, 0, "no arcs left")
	r.run(6.1)
	r.at_zom(r.p, "chain_lightning", z)
	_deliver(g, r.sim.take_outbox())
	eq(ab.schools.lightning._streams.size(), 1, "new stream")
	g.ctx.net.lost.emit()
	eq(ab.schools.lightning._streams.size(), 0, "connection lost")
	g.ctx.dispose()
	g.free()
	r.done()
