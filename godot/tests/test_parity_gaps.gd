extends TestCase
## Behaviour of the browser game that was missing or different here. One test per row of docs/PARITY.md that was fixed.

const Rig := preload("res://tests/ai_rig.gd")

func _back(r: Rig, p: SimPlayer) -> void:
	r.sim.module("players").call("leave", p)
	r.sim.join({"t": "join", "name": p.name, "color": 0, "token": p.token})

func test_parity_reconnect_in_the_fight_lands_in_the_arena() -> void:
	var r := Rig.new("classic", 2)
	var p: SimPlayer = r.player(1)
	(r.sim.module("boss") as BossModule).start_fight()
	var spawn: Vector3 = r.sim.player_spawn(1)["pos"]
	p.pos = spawn # where a stale position could have left them
	r.sim.module("players").call("set_node", p)
	_back(r, p)
	ok((r.sim.module("portal") as PortalModule).below(p), "in the arena, not alone upstairs")
	r.done()

func test_parity_reconnect_below_after_the_trip_goes_to_the_start() -> void:
	var r := Rig.new("classic", 2)
	var portal := r.sim.module("portal") as PortalModule
	var p: SimPlayer = r.player(1)
	portal.go_down(p, 1, "forge")
	ok(portal.below(p), "down there")
	_back(r, p)
	ok(not portal.below(p), "no trip is running: back at the start")
	portal.trip = true
	portal.go_down(p, 1, "forge")
	_back(r, p)
	ok(portal.below(p), "the trip still runs: same place")
	r.done()

func test_parity_big_lunch_fills_up() -> void:
	var r := Rig.new()
	var p: SimPlayer = r.player()
	p.hp = 12.0
	r.sim.module("perks").call("on_use", p, {"kind": "perk", "perk": "jug"})
	near(p.max_hp, 250.0, 0.1, "bigger")
	near(p.hp, p.max_hp, 0.1, "and full, not 12 + 150")
	p.hp = 20.0
	r.sim.module("perks").call("on_use", p, {"kind": "perk", "perk": "speed"})
	near(p.hp, 20.0, 0.1, "other stalls do not heal")
	r.done()

func test_parity_toilet_tenant_joins_the_queue() -> void:
	var r := Rig.new()
	var rounds: SimModule = r.sim.module("rounds")
	r.sim.hold_rounds = false
	rounds.call("start_round", 3)
	var p: SimPlayer = r.player()
	var before: int = (rounds.get("queue") as Array).size()
	for i: int in 400:
		p.mem.get_or_add("silly", {"sit_t": 0.0, "chair_s": 0.0, "flush_t": 0.0})["flush_t"] = 0.0
		r.sim.module("silly").call("_flush", p)
		if (rounds.get("queue") as Array).size() > before:
			break
	eq((rounds.get("queue") as Array).size(), before + 1, "one more to come")
	eq(rounds.get("queue")[0], "runner", "and it is next")
	eq(int(r.sim.G["left"]), before + 1 + r.sim.zombies.size(), "the counter knows")
	r.done()

func test_parity_fight_clears_cards_and_fields() -> void:
	var r := Rig.new()
	var p: SimPlayer = r.player()
	r.sim.module("wonder").get("fields").append({"fx": "hole"})
	r.sim.module("cards").get("mats").append({"id": 5, "p": p, "pos": p.pos, "yaw": 0.0, "pap": false, "on": 0.0, "end": 9999.0})
	(r.sim.module("boss") as BossModule).start_fight()
	eq((r.sim.module("wonder").get("fields") as Array).size(), 0, "no hole left")
	eq((r.sim.module("cards").get("mats") as Array).size(), 0, "no mat left")
	r.done()

func test_parity_pickle_lands_inside_the_window() -> void:
	var r := Rig.new()
	var gum: SimModule = r.sim.module("gum")
	var win: Dictionary = r.sim.grid.windows.values()[0]
	r.sim.hold_rounds = false
	r.sim.G["round"] = 10
	r.sim.G["drops"] = []
	var z: Zom = r.sim.add_zombie("walker", win["pos"], 0.0)
	z.win = win
	z.pos = win["pos"]
	for i: int in 5000:
		gum.set("round_gums", 0)
		gum.call("on_kill", z, r.player(), null)
		if not (r.sim.G["drops"] as Array).is_empty():
			break
	ok(not (r.sim.G["drops"] as Array).is_empty(), "one fell")
	if not (r.sim.G["drops"] as Array).is_empty():
		var at: Vector3 = WorldState.vec(r.sim.G["drops"][0].get("pos", r.sim.G["drops"][0]))
		var want: Vector3 = win["into"]
		ok(Vector2(at.x - want.x, at.z - want.z).length() < 0.6, "inside, not out in the yard: %s want %s" % [at, want])
	r.done()

func test_parity_duck_says_who() -> void:
	var r := Rig.new()
	var ids: Array = r.sim.module("silly").call("duck_ids")
	r.sim.take_outbox()
	r.sim.module("silly").call("duck", r.player(), ids[0])
	var said: Array = r.sim.take_outbox().map(func(o: Array) -> Dictionary: return o[2]).filter(func(m: Dictionary) -> bool: return m.get("k") == "duck")
	eq(said.size(), 1, "told once")
	eq(said[0].get("by"), r.player().id, "the feed needs a name")
	r.done()

func test_parity_lobby_shows_chat() -> void:
	await tree.process_frame # the root is still busy with the runner
	var app: Node = tree.root.get_node("App")
	var old: Dictionary = app.get("lobby")
	app.set("lobby", {"me": 1, "host": 1, "phase": "lobby", "map": "classic", "seed": 5, "players": [{"id": 1, "name": "Ann", "color": 0}, {"id": 2, "name": "Ben", "color": 1}]})
	for s: UiScreen in [LobbyScreen.new(), OverScreen.new().put({"round": 3, "stats": []}, false)]:
		tree.root.add_child(s.open(app))
		var box: ChatBox = s.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is ChatBox)[0]
		app.call("_on_message", {"t": "e", "k": "chat", "pid": 2, "m": "hello"})
		app.call("_on_message", {"t": "e", "k": "toast", "pid": 2, "key": "host_only"})
		app.call("_on_message", {"t": "e", "k": "toast", "pid": 1, "key": "host_only"})
		eq(box._lines.size(), 2, "chat and my own toast")
		eq(box._lines[0]["who"], "Ben", "who said it")
		var enter := InputEventAction.new()
		enter.action = "chat"
		enter.pressed = true
		s._unhandled_input(enter)
		ok(box.edit.has_focus(), "the chat key goes to the chat")
		s.free()
	(app.get("_early") as Array).clear()
	app.set("lobby", old)

func test_parity_trip_timer() -> void:
	var c := Ctx.new()
	c.G = {"portal": {"inside": 38.2}, "quest": {"step": 2}}
	var h := Hud.new()
	h.ctx = c
	var part := HudPlace.new()
	part.hud = h
	part.ctx = c
	ok(part.trip_text({"apart": true}).contains("0:39"), "down there it counts: " + part.trip_text({"apart": true}))
	eq(part.trip_text({}), "", "upstairs it does not")
	c.G["quest"]["step"] = 5
	eq(part.trip_text({"apart": true}), "", "nor in the fight")
	part.free()
	h.free()

func test_parity_quest_says_where() -> void:
	var c := Ctx.new()
	c.grid = MapGrid.compile(Data.map("classic"))
	c.G = {"map": "classic", "quest": {"step": 3}}
	var line: String = HudScoreboard.quest_lines(c)[1]
	for room: String in ["Middle Management Crypt", "The Gravy Works", "The Waiting Room", "Wet Sock Docks"]:
		ok(line.contains(room), "%s in: %s" % [room, line])
	c.G["quest"]["step"] = 4
	eq(HudScoreboard.quest_lines(c)[1], "library balcony, portal", "where the way down is")

func test_parity_blade_hint_three_times() -> void:
	await tree.process_frame
	var old: Variant = Settings.values.get("blade_hint")
	Settings.values["blade_hint"] = 0
	var h := Hud.new()
	tree.root.add_child(h)
	h.setup(MockCtx.make(h))
	var said: Array = (h.part("HudPrompt") as HudPrompt)._toasts
	for i: int in 5:
		said.clear()
		(h.part("HudGun") as HudGun)._teach("blade")
		eq(said.size(), 1 if i < 3 else 0, "time %d" % (i + 1))
	(h.part("HudGun") as HudGun)._teach("pistol")
	eq(said.size(), 0, "a pistol explains itself")
	h.free()
	if old == null:
		Settings.values.erase("blade_hint")
		Settings._saved.erase("blade_hint")
	else:
		Settings.values["blade_hint"] = old
		Settings._saved["blade_hint"] = old
	Settings.save()

func test_parity_second_helpings_shoots_faster() -> void:
	var row: Dictionary = {"id": "smg", "tier": 0, "pap": false, "mods": []}
	var bare: float = WeaponSlot.make(row, []).gap
	var fast: float = WeaponSlot.make(row, ["perk:dtap"]).gap
	near(bare / fast, 1.2, 0.001, "a fifth faster")

func test_parity_every_award_can_be_won() -> void:
	var r := Rig.new("classic", 1, 3)
	var p: SimPlayer = r.sim.active()[0]
	r.sim.points(p, 5000, "x", true)
	r.sim.pay(p, 500)
	r.sim.ev("goose", {"n": 1, "by": p.id})
	r.sim.ev("door", {"id": "x", "by": p.id})
	r.sim.ev("board", {"id": "x", "n": 1, "by": 0})
	r.sim.G["phase"] = "play"
	r.sim.outbox.clear()
	r.sim.module("rounds").call("over")
	var row: Dictionary = {}
	for o: Array in r.sim.outbox:
		if str((o[2] as Dictionary).get("k", "")) == "over":
			row = o[2]["stats"][0]
	eq([row.get("goose"), row.get("spent"), row.get("doors"), row.get("boards")], [1, 500, 1, 0], "counted")
	for a: Array in Awards.LIST:
		ok(row.has(a[1]), "the sim counts " + str(a[1]))
	r.sim.dispose()
