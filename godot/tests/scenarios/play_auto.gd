extends "res://tests/play_shows.gd"
## The autopilot: plays the real client with real key and mouse events and writes down what is wrong. Log and pictures: .shots/<out>/.
##   tools/run.sh --scenario=play_auto --map=classic --seed=5 --difficulty=normal --round=1 --secs=60
## --out=NAME folder of the pictures · --every=4 seconds between pictures · --money=N · --kit packed gun and perks (dev) · --god · --bots=N (args.gd)
## --rounds=N stop after that many rounds · --tour=power,door,.. what to buy, in this order ("" = only fight) · --guns=ak,cards or all · --spells=fire,ice or all
## --end=over lose on purpose, end screen, lobby · --faint go down once and wait for a bot · --to=localhost:8451 join as a guest · --hold do not kite
## No time scale: the sim runs on the wall clock in its own thread, a faster scene tree would only desync from it.

const TOUR := "wallbuy,door,power,perk,altar,box,bench,machine,case,tutor,window,chair,toilet,goose,portal"

var _fails: Dictionary[String, int] = {}
var _done: Dictionary[String, bool] = {}
var _tab_t: float = 12.0
var _until: float = 0.0
var _first_round: int = 0
var _picks: int = 0

func needs_game() -> bool:
	return not Args.has("to")

func options() -> Dictionary:
	return {"map": "classic", "seed": 5}

func run(_c: Ctx) -> void:
	watch.every = float(Args.text("every", "4"))
	watch.begin(Args.text("out", "play_auto"))
	add_child(watch)
	add_child(keys)
	if Args.has("to"):
		App.join(Args.text("to"), {"name": "Guest", "color": 2})
		if not await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 40.0):
			check(false, "joined (state %s, %s)" % [App.state, App.last_why])
			watch.finish()
			return
		ctx = App.ctx
		ctx.player.auto = true
	_sit_down()
	await wait(0.6)
	watch.log_line("map %s, seed %s, layout %s" % [ctx.G.get("map"), ctx.G.get("seed"), ctx.G.get("layout", {}).get("picks", {})])
	if Args.has("god"):
		dev("god")
	if Args.has("money"):
		dev("points", {"n": Args.num("money")})
	if Args.has("kit"):
		dev("give", {"w": Args.text("gun", "ak"), "tier": 4, "pap": true})
		for id: String in ["jug", "speed", "stam", "dtap"]:
			dev("perk", {"id": id})
	watch.picture("spawn")
	_until = ctx.time + float(Args.text("secs", "60"))
	_first_round = int(ctx.G.get("round", 1))
	if Args.has("guns"):
		await _guns()
	if Args.has("spells"):
		await _spells()
	if Args.has("faint"):
		await _faint()
	await _play_on()
	if Args.text("end") == "over":
		await _lose()
	keys.let_go()
	if pilot:
		pilot.free() # before the game under it goes
		pilot = null
	watch.finish()
	watch.ctx = null
	var broken: int = 0
	for k: String in watch.ear.heard:
		broken += int(not k.begins_with("WARNING"))
	check(broken == 0, "%d kinds of script errors" % broken)
	check(watch.notes.is_empty(), "nothing odd: %s" % [watch.notes])

func _sit_down() -> void:
	if pilot:
		pilot.queue_free()
	pilot = PlayPilot.new()
	pilot.start(ctx, keys, watch)
	pilot.hold_ground = Args.has("hold")
	add_child(pilot)
	watch.watch(ctx)

func _time() -> bool:
	return _alive() and ctx.time < _until and (not Args.has("rounds") or int(ctx.G.get("round", 0)) < _first_round + Args.num("rounds"))

# ---- the evening ----
func _play_on() -> void:
	while _time():
		await _cards()
		if ctx.player.down:
			watch.doing = "on the floor"
			await _floor()
			continue
		if ctx.time > _tab_t:
			_tab_t = ctx.time + 25.0
			await _look_tab()
		var want: Dictionary = _next_want()
		if not want.is_empty():
			await _buy(want)
		else:
			await _roam(2.0)

func _floor() -> void:
	if randf() < 0.3:
		keys.tap("help")
	watch.picture("floor", 4.0)
	await wait(0.5)

func _look_tab() -> void:
	keys.put("score", true)
	await wait(0.45)
	check(ctx.hud.tab.visible, "Tab opens")
	watch.picture("tab")
	await wait(0.3)
	keys.put("score", false)
	await wait(0.15)
	if ctx.hud.tab.visible:
		watch.bad("tab_stays", "Tab is still open after letting go")
	var f: Control = get_viewport().gui_get_focus_owner()
	if f:
		watch.bad("focus_left", "%s has the keyboard after Tab" % f)

func _cards() -> void:
	var g: GlowPicker = ctx.hud.glow
	if not g.wants_cursor():
		return
	await until(func() -> bool: return g.dealt() or not g.visible, 4.0)
	await wait(0.3)
	if not g.wants_cursor():
		return
	watch.picture("cards")
	_picks += 1
	var had: int = (ctx.me.get("glow", []) as Array).size()
	var i: int = randi() % g.offer.size()
	var what: String = "%s of %s (%s)" % [g.offer[i], g.offer, g.rarity]
	if _picks % 2 == 1:
		await keys.click(g._cards[i])
	else:
		await keys.tap("card%d" % (i + 1))
	var ok: bool = await until(func() -> bool: return (ctx.me.get("glow", []) as Array).size() > had, 2.0)
	watch.log_line("glow-up %s by %s: %s" % [what, "click" if _picks % 2 == 1 else "key", "taken" if ok else "NOTHING"])
	if not ok:
		watch.bad("dead_button", "card " + what)
	watch.picture("card_taken")

func _roam(secs: float) -> void:
	watch.doing = "roaming"
	if pilot.goal < 0 or pilot.at_goal() or randf() < 0.15:
		for i: int in 12:
			var n: int = randi() % ctx.grid.node_count()
			var p: Vector3 = ctx.grid.node_center(n)
			if not ctx.grid.in_arena(p) and p.distance_to(ctx.player.pos) < 24.0 and pilot.way.path(ctx.player.pos, n).size() > 3:
				pilot.goal = n
				break
	var end: float = ctx.time + secs
	while _time() and ctx.time < end and not ctx.player.down and not ctx.hud.glow.wants_cursor():
		await get_tree().process_frame

# ---- shopping ----
func _things(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kind == "door":
		for d: Dictionary in ctx.grid.doors.values():
			if not ctx.grid.open.has(d["id"]):
				out.append(d.merged({"kind": "door"}))
	elif kind == "window":
		for w: Dictionary in ctx.grid.windows.values():
			if int((ctx.G.get("boards", {}) as Dictionary).get(w["id"], 6)) < 5:
				out.append(w.merged({"kind": "window"}, true))
	else:
		out.assign(ctx.grid.items_of(kind))
	return out

func _prompt(it: Dictionary) -> Dictionary:
	return Rules.door_prompt(it, ctx.G, ctx.me) if it["kind"] == "door" else Rules.prompt(it, ctx.G, ctx.me, Data.tables)

func _next_want() -> Dictionary:
	var once: Dictionary = {}
	for kind: String in Args.text("tour", TOUR).split(",", false):
		for it: Dictionary in _things(kind):
			var id: String = str(it["id"])
			if _done.has(id) or _fails.get(id, 0) >= 2 or (kind == "wallbuy" and _done.size() > 0 and _done.has("wallbuys")):
				continue
			var p: Dictionary = _prompt(it)
			if p.is_empty() or not p["ok"]:
				continue
			var n: int = pilot.way.stand_door(it, 1.9, ctx.player.pos) if kind == "door" else pilot.way.stand(it["pos"], 2.1, ctx.player.pos)
			if n < 0:
				continue
			var far: int = pilot.way.path(ctx.player.pos, n).size()
			if once.is_empty() or far < int(once["far"]):
				once = {"it": it, "node": n, "far": far}
		if not once.is_empty():
			break
	return once

func _buy(want: Dictionary) -> void:
	var it: Dictionary = want["it"]
	var kind: String = it["kind"]
	var id: String = str(it["id"])
	watch.doing = "to %s %s" % [kind, id]
	pilot.goal = want["node"]
	var end: float = ctx.time + 12.0 + int(want["far"]) * 0.7
	while _alive() and not pilot.at_goal() and ctx.time < end and not ctx.player.down and not ctx.hud.glow.wants_cursor():
		await get_tree().process_frame
	if not _alive() or ctx.player.down or ctx.hud.glow.wants_cursor():
		return
	if not pilot.at_goal():
		_fails[id] = _fails.get(id, 0) + 1
		watch.log_line("did not get to %s %s in time, %d zombies around" % [kind, id, pilot.crowd])
		return
	if kind == "door":
		it["pos"] = ctx.interact._door_point(it, ctx.player.pos)
	pilot.face = it["pos"] + Vector3.UP * (0.2 if kind in ["door", "window"] else 1.0)
	await wait(0.4)
	if kind == "door":
		pilot.face = it["pos"] + Vector3.UP * 1.2
	var t: Dictionary = ctx.interact.target
	if str(t.get("id", "")).get_slice("#", 0) != id:
		_fails[id] = _fails.get(id, 0) + 1
		watch.bad("no_prompt", "%s %s at %s from %s, prompt is %s" % [kind, id, it["pos"], ctx.player.pos, t])
		pilot.face = Vector3.INF
		return
	var before: Dictionary = _memo(it)
	watch.picture("at_" + kind)
	await get_tree().process_frame
	if kind == "window":
		keys.put("interact", true)
		await wait(2.2)
		keys.put("interact", false)
	else:
		await keys.tap("interact")
	var ok: bool = await until(func() -> bool: return not _alive() or _memo(it) != before, 1.5)
	watch.log_line("%s %s: %s -> %s, %d points left" % [kind, id, t["prompt"]["key"], "ok" if ok else "NOTHING", int(ctx.me.get("points", 0))])
	if not ok:
		_fails[id] = _fails.get(id, 0) + 1
		watch.bad("dead_button", "%s %s, prompt %s" % [kind, id, t["prompt"]])
	else:
		_done[id] = true
		if kind == "wallbuy":
			_done["wallbuys"] = true
		await _after(kind, it)
	pilot.face = Vector3.INF
	pilot.goal = -1

## What must change when the thing works.
func _memo(it: Dictionary) -> Dictionary:
	var me: Dictionary = ctx.me
	var G: Dictionary = ctx.G
	match str(it["kind"]):
		"door": return {"v": ctx.grid.open.has(it["id"])}
		"wallbuy": return {"v": str([me.get("weapons"), watch.counts.get("ammo", 0)])}
		"machine": return {"v": str(me.get("weapons"))}
		"perk": return {"v": str(me.get("perks"))}
		"altar", "tutor": return {"v": str([me.get("schools"), me.get("spells")])}
		"bench": return {"v": str([me.get("weapons"), me.get("points")])}
		"power": return {"v": G.get("power")}
		"box": return {"v": str(Rules.box_at(G, it["id"]).get("state"))}
		"case": return {"v": str(((G.get("cases", {}) as Dictionary).get(it["id"], {}) as Dictionary).get("s"))}
		"chair": return {"v": ctx.player.seated}
		"window": return {"v": (G.get("boards", {}) as Dictionary).get(it["id"], 6)}
		"goose": return {"v": G.get("goose")}
		"portal": return {"v": ctx.grid.room_at(ctx.player.pos)}
		"toilet": return {"v": watch.counts.get("toilet", 0) + watch.counts.get("flush", 0) + watch.counts.get("toast", 0)}
	return {}

func _after(kind: String, it: Dictionary) -> void:
	match kind:
		"bench", "altar", "tutor": # one press, one thing. Another one while I am here
			watch.picture("bought_" + kind)
			await keys.tap("interact")
			await wait(0.3)
			if ctx.menu_open():
				watch.bad("menu", "a menu opened at a %s in the middle of a round" % kind)
		"box":
			await _box(it)
		"chair":
			await wait(1.2)
			watch.picture("seated")
			await keys.tap("jump", 0.3)
			await wait(0.4)
			if ctx.player.seated:
				watch.bad("chair", "does not let me stand up")
		"machine":
			for i: int in 4:
				await wait(0.5)
				watch.picture("wash_%d" % i)
		"case":
			for i: int in 4:
				await wait(1.5)
				watch.picture("case_%d" % i)
			await keys.tap("use", 0.1) # what was in it
			await wait(0.4)
			if (ctx.G["cases"] as Dictionary)[it["id"]]["s"] != "idle":
				watch.bad("case", "the item stays in the case")
		"door", "power", "perk", "goose", "toilet", "wallbuy":
			await wait(0.35)
			watch.picture("after_" + kind)
			await wait(0.5)
		"portal":
			await wait(1.0)
			watch.picture("portal_there")
			await _roam(4.0)

func _box(it: Dictionary) -> void:
	for i: int in 3:
		await wait(1.0)
		watch.picture("box_%d" % i)
	var ready_: bool = await until(func() -> bool: return not _alive() or str(Rules.box_at(ctx.G, it["id"]).get("state")) == "ready", 4.0)
	watch.log_line("box: %s" % [Rules.box_at(ctx.G, it["id"])])
	if not ready_ or not _alive():
		return
	await wait(0.4)
	watch.picture("box_ready")
	var had: String = str(ctx.me.get("weapons"))
	await keys.tap("interact")
	if not await until(func() -> bool: return str(ctx.me.get("weapons")) != had, 1.5):
		watch.bad("dead_button", "taking the gun out of the box, prompt %s" % [ctx.interact.target])
	await wait(0.8)
	watch.picture("box_taken")
