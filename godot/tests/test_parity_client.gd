extends TestCase
## What the player's own machine does, against the browser game: keys, feed, lobby buttons, reconnect. Rows of docs/PARITY.md that were only read before.

class Wire extends Link:
	var out: Array[Dictionary] = []
	func send(m: Dictionary) -> void: out.append(m)

class FakeApp extends Node:
	signal lobby_event(e: Dictionary)
	signal lobby_changed
	var lobby: Dictionary = {}
	var calls: Array = []
	func start() -> void: calls.append(["start"])
	func ready(on: bool) -> void: calls.append(["ready", on])
	func send(m: Dictionary) -> void: calls.append(["send", m])
	func set_lobby(k: Variant, v: Variant = null) -> void: calls.append(["set", k, v])

func _net() -> NetClient: # connected to nothing, remembers what it was told to send
	var n := NetClient.new()
	n.link = Wire.new()
	n.link.state = Link.OPEN
	n.in_game = true
	return n

func _hud() -> Hud:
	await tree.process_frame
	var h := Hud.new()
	tree.root.add_child(h)
	h.setup(MockCtx.make(h))
	h.ctx.net = _net()
	return h

func _sent(c: Ctx) -> Array[Dictionary]:
	return (c.net.link as Wire).out

func _key(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e

func test_parity_chat_waits_for_the_line() -> void:
	var n: NetClient = _net()
	n.in_game = false
	n.send({"t": "chat", "m": "hello?"})
	n.send({"t": "fire"})
	eq((n.link as Wire).out.size(), 0, "nothing goes out")
	n._handle({"t": "welcome", "id": 1, "token": "x"})
	eq((n.link as Wire).out, [{"t": "chat", "m": "hello?"}] as Array[Dictionary], "the chat line follows, shots do not")

func test_parity_reconnect_waits_longer_each_time() -> void:
	var n: NetClient = _net()
	n._url = "ws://127.0.0.1:1"
	var waits: Array[float] = []
	for i: int in 6:
		n._run_closed(4.0 if i > 0 else 0.35)
		waits.append(n._wait)
	eq(waits, [0.8, 1.6, 3.2, 4.0, 4.0, 4.0] as Array[float], "doubles, four seconds at most")
	n.link.close()

func test_parity_help_every_four_seconds() -> void:
	var h: Hud = await _hud()
	h.ctx.me["down"] = false
	h._unhandled_input(_key("help"))
	eq(_sent(h.ctx).size(), 0, "only from the floor")
	h.ctx.me["down"] = true
	for t: float in [0.0, 1.0, 3.9, 4.2]:
		h.ctx.time = 200.0 + t
		h._unhandled_input(_key("help"))
	eq(_sent(h.ctx).map(func(m: Dictionary) -> String: return m["t"]), ["chat", "emote", "chat", "emote"], "a line and a honk, twice")
	h.free()

func test_parity_feed_and_streaks() -> void:
	var h: Hud = await _hud()
	var feed := h.part("HudFeed") as HudFeed
	for i: int in 9:
		h.feed(["line %d" % i])
	eq(feed._rows.size(), 6, "six lines")
	feed.tick(6.9)
	eq(feed._rows.size(), 6, "for seven seconds")
	feed.tick(0.2)
	eq(feed._rows.size(), 0, "then they go")
	var tiers: Array = []
	for i: int in 5:
		h.ctx.time += 0.5
		h.events._zdie({"by": 1, "ty": "walker"})
		tiers.append(h.events._tier)
	eq(tiers, [-1, -1, 0, 1, 2], "a caption at three, four and five")
	eq(feed._rows.size(), 1, "five in a row is worth a line")
	h.ctx.time += 5.0
	h.events._zdie({"by": 1, "ty": "walker"})
	eq([h.events._tier, h.events._chain], [-1, 1], "a pause starts over")
	h.free()

func test_parity_feed_says_who_learned_what() -> void:
	var h: Hud = await _hud()
	var feed := h.part("HudFeed") as HudFeed
	var up: String = Data.row("schools", "fire")["ups"].keys()[0]
	for row: Array in [[{"kind": "spell", "school": "fire", "up": "fireball"}, Data.row("spells", "fireball")["name"]],
			[{"kind": "upgrade", "school": "fire", "up": up}, Data.row("schools", "fire")["ups"][up]["name"]], [{"kind": "upgrade", "school": "blip", "up": "far"}, Data.row("blip", "tree")["far"]["name"]]]:
		feed._rows.clear()
		h.ctx.emit("learn", {"pid": 2, "cost": 0, "swap": ""}.merged(row[0]))
		h.ctx.emit("buy", {"pid": 2, "what": row[0]["up"], "kind": "altar"})
		eq(feed._rows.size(), 1, "one line")
		var said: String = " ".join((feed._rows[0]["b"] as Array).map(func(b: Array) -> String: return b[1]))
		ok(said.contains("Plank Enjoyer") and said.contains(str(row[1])), "%s in: %s" % [row[1], said])
	h.free()

func test_parity_learning_is_heard() -> void:
	ok((load("res://client/audio.gd") as GDScript).get_script_constant_map()["ACTIONS"].has("learn"), "the altar sound plays where it happens, for everybody")

func test_parity_quest_line_in_the_fight() -> void:
	var c := Ctx.new()
	c.G = {"map": "classic", "quest": {"step": 5}, "boss": {"hearts": 2}}
	eq(HudScoreboard.quest_lines(c)[1], Data.text("quest_n_hearts"), "hearts first")
	c.G["boss"]["hearts"] = 0
	eq(HudScoreboard.quest_lines(c)[1], Data.text("quest_n_dodge"), "then what the colours mean")

func test_parity_room_name() -> void:
	var h: Hud = await _hud()
	h.ctx.grid = MapGrid.compile(Data.map("classic"))
	h.ctx.player.mover.pos = WorldState.vec(h.ctx.grid.spawns["players"][0])
	var part := h.part("HudPlace") as HudPlace
	part.slow()
	eq([part._name, part._t], [str(h.ctx.grid.rooms[h.ctx.grid.room_at(h.ctx.player.pos)]["name"]), 0.0], "the name comes up")
	part.tick(3.0)
	part.slow()
	ok(part._t >= HudPlace.SECS, "once, not all the time")
	h.free()

func test_parity_hit_marks_and_arrows() -> void:
	var h: Hud = await _hud()
	var aim := h.part("HudAim") as HudAim
	aim.hit(false, true)
	near(aim._hit, 0.38, 0.001, "a kill stays longer")
	aim.hit(true, false)
	eq(aim._hit_kind, 2, "a hit does not wipe the kill mark at once")
	aim.tick(0.13)
	aim.hit(true, false)
	eq(aim._hit_kind, 1, "a moment later it does")
	near(aim._hit, 0.22, 0.001, "and is shorter")
	h.ctx.emit("dmg", {"pid": 2, "from": Vector3.ZERO, "amt": 10})
	eq(aim._hurt.size(), 0, "not my pain")
	h.ctx.emit("dmg", {"pid": 1, "from": Vector3.ZERO, "amt": 10})
	eq(aim._hurt.size(), 1, "my pain has a direction")
	h.free()

func test_parity_wheel() -> void: # not as in the browser: everything I can hold is on it, a tap draws the last gun
	var h: Hud = await _hud()
	var w := h.part("HudWheel") as HudWheel
	var hands: Object = h.ctx.weapons
	var keys := SpellKeys.new()
	keys.ctx = h.ctx
	h.ctx.spell_keys = keys
	var push: Callable = func(v: Vector2) -> void:
		var e := InputEventMouseMotion.new()
		e.screen_relative = v
		w._input(e)
	w.show_wheel()
	eq(w.items.map(func(it: Dictionary) -> String: return it["kind"]), ["gun", "gun", "gun", "nade", "spell", "spell", "knife"], "all of it, each at its place")
	push.call(Vector2(0, -20))
	eq(w._hot, -1, "a small push is nothing")
	push.call(Vector2(0, -900))
	eq([w._hot, roundi(w._v.length())], [0, 110], "up is the first one, on a short leash")
	w._t = 1.0
	w._commit()
	eq(hands.get("pressed"), ["slot1"], "drawn")
	w.show_wheel()
	w._hot = 5
	w._commit()
	eq(h.ctx.abilities.input.in_hand, "ward", "the spell waits in my hand")
	w.show_wheel()
	w._t = 1.0
	w._commit()
	eq([hands.get("pressed"), h.ctx.abilities.input.in_hand], [["slot1"], "ward"], "pointing at nothing keeps it")
	keys._gun = 1
	keys._before = 2
	(hands.get("slots") as WeaponSlots).index = 1
	w.show_wheel()
	w._t = 0.1
	w._commit()
	eq([hands.get("pressed")[-1], h.ctx.abilities.input.in_hand], ["slot3", ""], "a tap: the gun before, and the hand is free")
	h.ctx.me["spells"] = ["", "ward"]
	w.show_wheel()
	eq([w.items[4]["ok"], w.items[5]["id"]], [false, "ward"], "an empty slot keeps its place")
	keys.free()
	h.free()

## In a round nothing may take the keyboard or the mouse: no page opens, an open one goes, glow-up cards leave the pointer alone.
func test_no_menu_in_a_round() -> void:
	var h: Hud = await _hud()
	h.ctx.G["quiet"] = false
	for kind: String in ["bench", "altar", "tutor", "plan"]:
		h.open_shop(kind, {"id": "x", "kind": kind, "school": "fire"})
		ok(not h.shop.visible and not h.is_menu_open(), kind + " stays shut")
	h.ctx.emit("glow", {"offer": ["thick_skin", "double_jump", "light_feet"], "rarity": "mild", "secs": 20.0})
	ok(h.glow.visible and not h.glow.open and not h.wants_cursor(), "cards for somebody who joins now: only the reminder")
	h.glow.open = true
	ok(not h.wants_cursor(), "opened, they still leave me the mouse")
	h.ctx.G["quiet"] = true
	ok(h.wants_cursor(), "between rounds they can be clicked")
	h.glow.visible = false
	h.open_shop("bench", {"id": "x", "kind": "bench"})
	ok(h.is_menu_open(), "in the quiet the page opens")
	h.ctx.G["quiet"] = false
	h.shop.tick(0.016)
	ok(not h.is_menu_open(), "and closes when the round starts")
	h.free()

func test_parity_game_over_by_kills_and_awards() -> void:
	var rows: Array = [{"id": 1, "points": 9000, "kills": 5, "ping": 20}, {"id": 2, "points": 10, "kills": 80, "ping": 30}, {"id": 3, "points": 500, "kills": 40, "ping": 180}]
	var s: OverScreen = OverScreen.new().put({"round": 9, "stats": rows}, false)
	eq(s.rows.map(func(r: Dictionary) -> int: return r["id"]), [2, 3, 1], "most kills first")
	s.free()
	var got: Dictionary = Awards.give(rows)
	eq([got[2][0], got[3][0], got[1][0]], ["most_kills", "most_ping", "least_kills"], "both are back")
	for id: String in ["most_ping", "least_kills"]:
		ok(Awards.row(id)["name"] != Data.text("award_rest"), id + " has words")
	rows[2]["ping"] = 119
	eq(Awards.give(rows)[3][0], "rest", "119 ms is no feat")
	eq(Awards.give([rows[0]])[1][0], "most_unspent", "alone nobody is the most peaceful")

func test_parity_hip_spread_does_not_care_about_running() -> void:
	await tree.process_frame
	var r := GunsRig.new()
	tree.root.add_child(r)
	r.setup()
	r.give("smg")
	r.step(1.0)
	var still: float = r.w.spread_now()
	r.ctx.player.sprint = true
	near(r.w.spread_now(), still, 1e-6, "same while sprinting")
	r.w.slots.active().sprint_fire = true
	near(r.w.spread_now(), still * 0.5, 1e-6, "steadier with the permit")
	r.free()

func _player() -> Player:
	await tree.process_frame
	var c := Ctx.new()
	c.my_id = 1
	c.me = {"id": 1}
	c.G = {"phase": "play", "players": []}
	c.time = 100.0
	c.grid = MapGrid.compile(Data.map("classic"))
	c.stats = Stats.new()
	c.net = _net()
	c.camera = Camera3D.new()
	var p := Player.new()
	p.auto = true
	tree.root.add_child(c.camera)
	tree.root.add_child(p)
	p.set_process(false)
	p.setup(c)
	p.teleport(WorldState.vec(c.grid.spawns["players"][0]))
	return p

func _drop(p: Player) -> void:
	p.ctx.camera.free()
	p.ctx.dispose()
	p.free()

func test_parity_arrow_keys_turn() -> void:
	var p: Player = await _player()
	Input.action_press("look_left")
	Input.action_press("look_up")
	p._keys_look(0.1)
	Input.action_release("look_left")
	Input.action_release("look_up")
	near(p.yaw, 0.23, 1e-4, "2.3 a second to the side")
	near(p.pitch, 0.161, 2e-3, "a bit slower up")
	_drop(p)

func test_parity_emote_rules() -> void:
	var p: Player = await _player()
	for t: float in [0.0, 0.1, 0.3]:
		p.ctx.time = 100.0 + t
		p._unhandled_input(_key("honk"))
	eq(_sent(p.ctx).size(), 2, "a quarter second apart")
	for row: Array in [["down", "honk", 1], ["down", "dance", 0], ["seated", "dance", 0], ["dead", "honk", 0]]:
		_sent(p.ctx).clear()
		p.ctx.time += 1.0
		p.set(row[0], true)
		p._unhandled_input(_key(row[1]))
		p.set(row[0], false)
		eq(_sent(p.ctx).size(), row[2], "%s while %s" % [row[1], row[0]])
	p.ctx.emit("emote", {"pid": 1, "e": "dance"})
	eq([p.emote_t, p._dance_t], [4.0, 4.0], "four seconds of dancing")
	p._unhandled_input(_key("jump"))
	eq(p._dance_t, 0.0, "anything useful ends it")
	_drop(p)

func test_parity_watching_the_others() -> void:
	var p: Player = await _player()
	for id: int in [2, 3, 4]:
		var q := PView.new()
		q.id = id
		q.pos = p.pos
		p.ctx.players[id] = q
	p.dead = true
	p._died_at = 0.0
	var seen: Array = []
	for button: int in [0, MOUSE_BUTTON_LEFT, MOUSE_BUTTON_LEFT, MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if button:
			var e := InputEventMouseButton.new()
			e.button_index = button as MouseButton
			e.pressed = true
			p._unhandled_input(e)
		p._spectate()
		seen.append(p.spectating)
	eq(seen, [2, 3, 4, 2, 4], "left is the next, right the one before")
	_drop(p)

func test_parity_rocket_jump() -> void:
	var p: Player = await _player()
	for row: Array in [[Vector3(0.5, 0.2, 0.0), 3.0], [Vector3(-1.0, 0.1, 1.0), 5.0], [Vector3(0.0, 0.0, 2.6), 4.0]]:
		p.mover.vel = Vector3(2.0, 0.0, -1.0)
		p.ctx.emit("push", {"pos": p.pos + row[0], "r": row[1]})
		# the lines after `ctx.on('push'` in ../client/player.js
		var d: Vector3 = Vector3(0.0, 0.95, 0.0) - (row[0] as Vector3)
		var l: float = d.length()
		var v: float = clampf(4.5 + float(row[1]) * 1.75, 6.5, 13.0) * minf(1.0, 1.25 * (1.0 - 0.75 * l / maxf(3.0, row[1])) + 0.1)
		var want := Vector3(2.0 + d.x / l * v * 0.9, v * maxf(0.35, d.y / l), -1.0 + d.z / l * v * 0.9)
		near(p.vel.distance_to(want), 0.0, 0.01, "thrown by %s: %s want %s" % [row, p.vel, want])
	_drop(p)

func test_parity_keys() -> void:
	var want: Dictionary = {"move_forward": "W", "move_back": "S", "move_left": "A", "move_right": "D", "sprint": "Shift", "jump": "Space", "slide": "C", "reload": "R", "interact": "F", "melee": "V", "slot4": "4", "inspect": "T", "blip": "Q",
		"grenade": "G", "cast": "E", "wheel": "X", "slot1": "1", "slot2": "2", "slot3": "3", "honk": "H", "score": "Tab", "dance": "B", "chat": "Enter", "menu": "Escape", "help": "Y"}
	for a: String in want:
		eq(Controls.DEFAULTS[a][0], "key:" + want[a], a)
	eq([Controls.DEFAULTS["fire"], Controls.DEFAULTS["ads"], Controls.DEFAULTS["wheel"][1]], [["mouse:1"], ["mouse:2"], "mouse:3"], "mouse")

func test_parity_lobby_buttons() -> void:
	await tree.process_frame
	var app := FakeApp.new()
	tree.root.add_child(app)
	var ann: Dictionary = {"id": 1, "name": "Ann", "color": 0}
	var ben: Dictionary = {"id": 2, "name": "Ben", "color": 1}
	for row: Array in [["leader alone starts at once", 1, [ann], [["start"]], true], ["a guest says ready", 2, [ann, ben], [["ready", true]], false], ["a leader with guests counts down", 1, [ann, ben], [], true]]:
		app.lobby = {"me": row[1], "host": 1, "phase": "lobby", "map": "classic", "seed": 5, "players": row[2]}
		var s: UiScreen = LobbyScreen.new().open(app)
		tree.root.add_child(s)
		s.call("refresh")
		app.calls.clear()
		s.call("_press_go")
		eq(app.calls, row[3], row[0])
		eq((s.get("_map_nav") as Array)[0].visible, row[4], "%s: who picks the map" % row[0])
		if (row[3] as Array).is_empty():
			s._process(1.0)
			eq(app.calls, [], "not yet")
			s._process(10.0)
			eq(app.calls, [["start"]], "then it starts")
		s.free()
	app.free()
