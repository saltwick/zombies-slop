extends TestCase
## The dev commands the panel sends, on a real sim.

func _dev(rig: SimRig, cmd: String, opts: Dictionary = {}) -> void:
	rig.sim.message(rig.p, opts.merged({"t": "dev", "cmd": cmd}, true))

func test_give_with_tier_and_mods() -> void:
	var rig := SimRig.new()
	_dev(rig, "give", {"w": "ak", "tier": 4, "pap": true, "mods": ["slow_fat", "nonsense"]})
	var w: Dictionary = rig.p.weapons[rig.p.cur]
	eq([w["id"], w["tier"], w["pap"], w["mods"]], ["ak", 4, true, ["slow_fat"]], "the gun")
	rig.done()

func test_schools_perks_and_forget() -> void:
	var rig := SimRig.new()
	_dev(rig, "learn", {"school": "fire"})
	eq(rig.p.spells, ["fireball", "firewall"], "both fire spells")
	_dev(rig, "spell", {"id": "ward", "slot": 1, "with": ["wide"]})
	ok(rig.p.spells == ["fireball", "ward"] and AbilityRules.trick(rig.p.stats, "ward", "wide"), "any spell on any key, with what a glow-up does")
	_dev(rig, "spell", {"luck": "fizzle"})
	eq([rig.p.mem["luck_next"], rig.p.spells], ["fizzle", ["fireball", "ward"]], "the next roll")
	var tree_: Dictionary = Data.t("blip")["tree"]
	var up: String = tree_.keys()[0]
	_dev(rig, "learn", {"school": "blip", "up": up})
	ok(rig.p.stats.sources.has("up:blip." + up), "a blip upgrade is a source")
	ok(not rig.p.schools.has("blip"), "no half school")
	_dev(rig, "perk", {"id": "jug"})
	ok(rig.p.perks.has("jug"), "perk")
	_dev(rig, "unperk", {"id": "jug"})
	ok(not rig.p.perks.has("jug"), "and taken away")
	_dev(rig, "perk", {"id": "jug"})
	_dev(rig, "forget")
	ok(rig.p.perks.is_empty() and rig.p.schools.is_empty() and rig.p.spells == ["", ""] and not rig.p.stats.sources.has("up:blip." + up), "all forgotten")
	rig.done()

func test_freeze_and_slow_give_the_tickers_back() -> void:
	var rig := SimRig.new()
	var before: Array = rig.sim.tickers.duplicate()
	var z: Zom = rig.sim.add_zombie("walker", rig.at(0, -8), 0.0)
	z.state = E.ZS.CHASE
	_dev(rig, "freeze", {"on": true})
	var at: Vector3 = z.pos
	rig.run(1.0)
	ok(z.pos.distance_to(at) < 0.01, "a frozen zombie stands")
	_dev(rig, "freeze", {"on": false})
	rig.run(1.0)
	ok(z.pos.distance_to(at) > 0.1, "and walks again")
	_dev(rig, "slow", {"v": 0.25})
	var now: float = rig.sim.now
	rig.run(2.0)
	near(rig.sim.now - now, 0.5, 0.06, "quarter speed")
	_dev(rig, "slow", {"v": 1.0})
	eq(rig.sim.tickers, before, "the tickers are back")
	rig.done()

func test_inspect_and_killall() -> void:
	var rig := SimRig.new()
	var z: Zom = rig.dummy(rig.at(0, -5))
	_dev(rig, "inspect", {"kind": "zombie", "id": z.id})
	var got: Array = SimRig.events(rig.read(), "devinfo")
	ok(not got.is_empty() and got[0]["fields"].get("ty") == "walker" and got[0]["fields"].has("hp"), "every field of the zombie")
	_dev(rig, "inspect", {"kind": "player", "id": rig.p.id})
	got = SimRig.events(rig.read(), "devinfo")
	ok(not got.is_empty() and got[0]["fields"].has("points"), "and of me")
	_dev(rig, "killall")
	rig.run(0.2)
	ok(not rig.sim.zombies.has(z.id), "killed")
	rig.done()

func test_difficulty_knob_changes_this_game() -> void:
	var rig := SimRig.new()
	var knob: Dictionary = rig.sim.diff.describe()[0]
	var want: float = float(knob["max"])
	_dev(rig, "diff", {"set": {knob["path"]: want}})
	near(float(rig.sim.diff.describe()[0]["value"]), want, 0.001, knob["path"])
	rig.done()

func test_dev_needs_dev_mode() -> void:
	var rig := SimRig.new()
	rig.sim.dev_mode = false
	_dev(rig, "perk", {"id": "jug"})
	ok(not rig.p.perks.has("jug"), "refused")
	rig.done()

func test_story_reaches_the_quest_past_the_glowup_quests() -> void:
	var rig := SimRig.new()
	_dev(rig, "story", {"n": 3})
	eq(int(rig.sim.G["quest"]["step"]), 3, "quest step")
	rig.done()

func test_bench_and_glowup_commands_arrive() -> void:
	var rig := SimRig.new()
	_dev(rig, "give", {"w": "ak", "tier": 2})
	_dev(rig, "tier", {"n": 1})
	eq(int(rig.p.weapons[rig.p.cur]["tier"]), 3, "tier up")
	_dev(rig, "glow", {"id": "thick_skin"})
	ok(rig.p.glow.has("thick_skin"), "glow-up taken")
	rig.done()

## A layout change replaces a running scene. The first play state has to reach
## every seat before its teleport or that teleport goes to the discarded scene.
func test_layout_restart_spawns() -> void:
	for map: String in ["classic", "big", "resort"]:
		var room := Room.new()
		room.setup({"map": map, "seed": 5, "dev": true})
		room.handle(1, {"t": "join", "name": "Host"})
		room.handle(2, {"t": "join", "name": "Guest"})
		if map == "resort":
			room.sim.layout_picks = {"pool": "drained", "bridge": "whole"} # frozen and fallen clash
		room.handle(1, {"t": "start"})
		room.packets.clear()
		for group: Dictionary in room.sim.layout.map.variants:
			# Exercise every option, restoring the original one last.
			var options: Array = group.options.duplicate()
			var original := Layout.option(room.sim.layout.map, group.id, room.sim.layout.picks[group.id])
			options.erase(original)
			options.append(original)
			for option: Dictionary in options:
				room.handle(1, {"t": "dev", "cmd": "layout", "panel": true, "group": group.id, "option": option.id})
				_check_spawns(room, map + " " + group.id + "." + option.id)
				eq(room.sim.layout.picks[group.id], option.id, "selected option")
		room.handle(1, {"t": "dev", "cmd": "over"})
		room.packets.clear()
		room.handle(1, {"t": "restart"})
		_check_spawns(room, map + " play again")
		room.dispose()

func _check_spawns(room: Room, what: String) -> void:
	var loaded: Array = []
	var spawned: Array = []
	for packet: Array in room.packets:
		var m: Dictionary = Protocol.decode_server(packet[1])
		if m.t == "g" and m.phase == "play" and m.layout.picks == room.sim.layout.picks:
			loaded.assign(packet[0])
		if m.get("k") == "tp":
			var peer: int = room.peer_of[m.pid]
			ok(peer in loaded and peer in packet[0], "%s seat %d got the map before the teleport" % [what, peer])
			eq(m.pos, room.sim.player_spawn(peer - 1).pos, what)
			ok(not room.sim.grid.blocked(m.pos, 0.4), "%s free spawn %s" % [what, m.pos])
			spawned.append(peer)
	eq(spawned, [1, 2], what)
	room.packets.clear()
