extends Node
## Finds the thing in front of me, shows what F would do, and handles F: tap to use, hold to nail boards or revive.
## Altars, tutor and benches are several things next to each other (client/spot_aim.gd): one press buys. Only in the quiet holding F opens their page.
## What a thing costs and whether it works right now is Rules' business. Port of client/interact.js.

const EXTRA := {"portal": 1.0, "shrine": 1.0, "machine": 0.4, "pap": 0.4, "box": 0.4}
const SCAN := 0.08
const REPAIR := 0.6

var ctx: Ctx
var target: Dictionary = {}           # {type: item|door|window|revive|rune, id, prompt: {key, vars, cost, ok}, hold}
var reviving: int = -1
var cranking: String = ""             # the thing I hold F at

var _held: bool = false
var _scan_t: float = 0.0
var _repair_t: float = 0.0
var _revive_t: float = 0.0
var _resend_t: float = 0.0
var _crank_t: float = 0.0
var _last_use: float = -9.0
var _shown: String = ""
var _spots: SpotAim
var _early: float = 0.0               # F came a touch before I was there: it counts when I am
var _passed: Dictionary = {}          # the spot I just ran past
var _passed_t: float = 0.0
var _page_t: float = -1.0             # >= 0: F is down at a spot in the quiet, not yet clear whether tap or hold
var _aimed: String = ""               # the spot I look at, and since when: only then a spell key buys
var _aimed_at: float = 0.0
var _best: Dictionary = {}
var _best_s: float = INF

func setup(c: Ctx) -> void:
	ctx = c
	ctx.interact = self
	_spots = SpotAim.new(ctx)

func usable() -> bool:
	return ctx.playing() and not ctx.me.is_empty() and not ctx.player.down and not ctx.player.dead and not ctx.menu_open()

func _unhandled_input(event: InputEvent) -> void:
	if ctx == null or event.is_echo():
		return
	if event.is_action_pressed("interact") and Rules.quiet(ctx.G) and ctx.hud and ctx.hud.get("tab") and ctx.hud.tab.visible:
		return # behind the Tab screen F opens the planner
	if event.is_action_pressed("interact") and not _held and usable():
		_held = true
		target = _find()
		_press()
	elif event.is_action_released("interact"):
		_release()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and ctx and not ctx.player.auto:
		_release()

func _release() -> void:
	_held = false
	if _page_t >= 0.0:
		_page_t = -1.0
		if usable() and target.get("type") == "spot":
			_buy(target)
	_stop_revive()
	_stop_crank()

func _process(dt: float) -> void:
	if ctx == null:
		return
	if not usable():
		target = {}
		_show()
		_release()
		return
	_scan_t -= dt
	_passed_t -= dt
	if _early > 0.0:
		_early -= dt
		_scan_t = 0.0
	if _page_t >= 0.0:
		_keep_page(dt)
	if _scan_t <= 0.0:
		_scan_t = SCAN
		var old: Variant = target.get("id")
		target = _find()
		_keep_aim()
		_show()
		if _early > 0.0 and target.get("type") == "spot":
			_press()
		# walking up to a friend on the floor or a window while already holding F should just work
		if _held and not target.is_empty() and target["id"] != old and target["hold"]:
			_press()
	if reviving >= 0:
		_keep_reviving(dt)
	elif cranking != "":
		_keep_cranking(dt)
	elif _held and target.get("type") == "window":
		_repair_t -= dt
		if _repair_t <= 0.0:
			_repair_t = REPAIR
			ctx.send({"t": "use", "id": target["id"]})

func _show() -> void:
	var p: Dictionary = target.get("prompt", {})
	var key: String = "" if target.is_empty() else "%s|%s|%s|%s|%s|%s%s%s%s" % [target["id"], p.get("keys", []), p["key"], p["ok"], p["vars"], p.get("text", ""), p.get("cost", 0), p.get("warn", ""), p.get("page", false)]
	if key == _shown:
		return
	_shown = key
	if ctx.hud and ctx.hud.has_method("set_prompt"):
		ctx.hud.set_prompt({} if target.is_empty() else p.merged({"id": target["id"], "type": target["type"], "hold": target["hold"]}))

func _press() -> void:
	if target.is_empty():
		if _passed_t > 0.0:
			_buy(_passed)
		else:
			_early = float(Spots.cfg()["early"])
		return
	_early = 0.0
	if target["type"] == "spot":
		if target["prompt"]["page"] and Rules.quiet(ctx.G):
			_page_t = 0.0
		else:
			_buy(target)
		return
	if target["type"] == "revive":
		if reviving != target["id"]:
			_stop_revive()
			reviving = target["id"]
			_revive_t = 0.0
			_resend_t = 0.5
			ctx.send({"t": "revive", "id": reviving, "on": true})
		return
	if not target["prompt"]["ok"]:
		ctx.sound("deny")
		if ctx.hud and ctx.hud.has_method("deny_prompt"):
			ctx.hud.deny_prompt()
		return
	if ctx.time - _last_use < 0.12:
		return
	_last_use = ctx.time
	if float(target["prompt"].get("hold", 0.0)) > 0.0: # a valve, a pump wheel: the sim counts, sim/hold_use.gd
		cranking = str(target["id"])
		_crank_t = 0.0
		ctx.send({"t": "crank", "id": cranking, "on": true})
		return
	if target["type"] == "hole":
		ctx.send({"t": "hole", "id": target["id"]})
		return
	_repair_t = REPAIR
	ctx.emit("use", target)
	ctx.send({"t": "use", "id": target["id"]})

## The key of a spell slot while I look at a spell I could have: it goes into that slot. False = the key casts.
func take_slot(i: int) -> bool:
	if not usable():
		return false
	if (target.get("prompt", {}) as Dictionary).has("also"):
		return _say_no(i)
	if target.get("type") != "spot":
		return false
	var s: Dictionary = target["offer"]
	if s.has("swap"): # F is the first mod, the spell keys are the others
		if not s["ok"] or i + 1 >= s["swap"].size() or not _means_it():
			return false
		if ctx.time - _last_use >= 0.12:
			_last_use = ctx.time
			_spots.buy(target, i + 1)
		return true
	var mine: Array = ctx.me.get("spells", [])
	if s["what"] != "spell" or not s["ok"] or i >= mine.size() or not (s["full"] or str(mine[i]) == ""):
		return false
	if not _means_it():
		return false
	if ctx.time - _last_use >= 0.12:
		_last_use = ctx.time
		_spots.buy(target, i)
	return true

## My find in the crate: E leaves it to the others, Z gives it back for points.
func _say_no(i: int) -> bool:
	var also: Array = target["prompt"]["also"]
	var what: String = ["share", "no"][i] if i < 2 else ""
	if not also.has(what) or not _means_it():
		return false
	if ctx.time - _last_use >= 0.12:
		_last_use = ctx.time
		ctx.sound("click")
		ctx.send({"t": "case", "id": target["id"], "do": what})
	return true

## Alone there is nobody to share with.
func _with_keys(p: Dictionary) -> Dictionary:
	if not p.has("also"):
		return p
	if not (ctx.G.get("players", []) as Array).any(func(o: Dictionary) -> bool: return int(o["id"]) != ctx.my_id):
		p["also"].erase("share")
	p["keys"] = []
	for what: String in p["also"]:
		p["keys"].append([KeyCap.label_for("cast" if what == "share" else "cast2"), Data.text("case_" + what, {"n": p["refund"]})])
	return p

func _keep_aim() -> void:
	var now: String = str(target["id"]) if target.get("type") == "spot" or (target.get("prompt", {}) as Dictionary).has("also") else ""
	if now != _aimed:
		_aimed = now
		_aimed_at = ctx.time

## A spell key buys only when I have looked at the spell for a moment and no zombie stands in between. In a fight beside an altar it casts.
func _means_it() -> bool:
	if str(target["id"]) != _aimed or ctx.time - _aimed_at < float(Spots.cfg()["key_after"]):
		return false
	var close: float = float(Spots.cfg()["key_room"])
	var ahead := Vector3(-sin(ctx.player.yaw), 0.0, -cos(ctx.player.yaw))
	for z: ZView in ctx.zombies.values():
		var d: Vector3 = z.pos - ctx.player.pos
		if z.state != E.ZS.DEAD and d.length_squared() < close * close and ahead.dot(d.normalized()) > 0.75:
			return false
	return true

func _buy(t: Dictionary) -> void:
	_passed_t = 0.0
	if ctx.time - _last_use < 0.12:
		return
	_last_use = ctx.time
	if t["prompt"]["ok"] and (not t["prompt"].has("keys") or t["prompt"].has("mods")):
		_spots.buy(t)
		return
	ctx.sound("deny")
	if ctx.hud and ctx.hud.has_method("deny_prompt"):
		ctx.hud.deny_prompt()

## The quiet: held long enough opens the page. When a round starts under the finger it is a purchase after all.
func _keep_page(dt: float) -> void:
	_page_t += dt
	if target.get("type") != "spot":
		_page_t = -1.0
	elif not Rules.quiet(ctx.G):
		_page_t = -1.0
		_buy(target)
	elif _page_t >= float(Spots.cfg()["hold"]):
		_page_t = -1.0
		_progress(-1.0)
		if ctx.hud and ctx.hud.has_method("open_shop"):
			ctx.hud.open_shop(str(target["item"]["kind"]), target["item"])

func _stop_crank() -> void:
	if cranking != "":
		cranking = ""
		ctx.send({"t": "crank", "on": false})
		_progress(-1.0)

func _keep_cranking(dt: float) -> void:
	var p: Dictionary = target.get("prompt", {})
	if not _held or str(target.get("id", "")) != cranking or not p.get("ok", false) or float(p.get("hold", 0.0)) <= 0.0:
		_stop_crank()
		return
	_crank_t += dt
	if ctx.hud and ctx.hud.has_method("set_progress"):
		ctx.hud.set_progress(minf(1.0, _crank_t / float(p["hold"])), Data.text(str(p["work"])))

func _stop_revive() -> void:
	if reviving < 0:
		return
	ctx.send({"t": "revive", "id": reviving, "on": false})
	reviving = -1
	_progress(-1.0)

func _keep_reviving(dt: float) -> void:
	var r: Dictionary = ctx.row(reviving)
	if not _held or target.get("id") != reviving or not r.get("down", false) or r.get("dead", false):
		_stop_revive()
		return
	_revive_t += dt
	_resend_t -= dt
	if _resend_t <= 0.0: # a late position may have cancelled it on the server
		_resend_t = 0.5
		ctx.send({"t": "revive", "id": reviving, "on": true})
	var need: float = float(Data.t("player").get("revive_time", 3.0)) / ctx.stats.value("revive_speed", 1.0)
	_progress(minf(1.0, _revive_t / need), str(r.get("name", "")))

func _progress(share: float, who: String = "") -> void:
	if ctx.hud and ctx.hud.has_method("set_progress"):
		ctx.hud.set_progress(share, Data.text("prompt_reviving", {"name": who}) if share >= 0.0 else "")

# ---- looking for it ----
## Lower is better, INF = out of reach or behind me.
func _score(at: Vector3, reach: float, min_dot: float = 0.3) -> float:
	var p: Vector3 = ctx.player.pos
	var d := Vector2(at.x - p.x, at.z - p.z)
	var l: float = d.length()
	if l > reach or absf(at.y - p.y) > 2.2:
		return INF
	var dot: float = 1.0 if l < 0.5 else d.dot(Vector2(-sin(ctx.player.yaw), -cos(ctx.player.yaw))) / l
	return INF if dot < min_dot else l + (1.0 - dot) * 4.0 # what I look at beats what is closer

func _offer(s: float, type: String, id: Variant, prompt: Dictionary, hold: bool = false) -> void:
	if s < _best_s and not prompt.is_empty():
		_best_s = s
		_best = {"type": type, "id": id, "prompt": prompt, "hold": hold}

static func _say(key: String, vars: Dictionary = {}) -> Dictionary:
	return {"key": key, "vars": vars, "cost": 0, "ok": true}

func _find() -> Dictionary:
	_best = {}
	_best_s = INF
	var G: Dictionary = ctx.G
	var me: Dictionary = ctx.me
	var reach: float = float(Data.t("player").get("use_range", 2.6))
	if ctx.player.seated:
		for it: Dictionary in ctx.grid.items.values():
			if it.get("kind") == "chair":
				_offer(0.0, "item", it["id"], Rules.prompt(it, G, me, Data.tables))
		return _best
	for o: Dictionary in G.get("players", []):
		var id: int = int(o["id"])
		if id != ctx.my_id and o.get("down", false) and not o.get("dead", false) and ctx.players.has(id):
			_offer(_score(ctx.players[id].pos, reach, -1.0 if id == reviving else -0.1), "revive", id, _say("prompt_revive", {"name": o.get("name", "")}), true)
	if not _best.is_empty(): # a friend on the floor beats any shopping
		return _best
	for r: Dictionary in G.get("runes", []):
		_offer(_score(WorldState.vec(r.get("pos", r)), reach, 0.1) - 1.0, "rune", r["id"], _say("prompt_rune"))
	for it: Dictionary in ctx.grid.items.values():
		if Spots.sells(it):
			var t: Dictionary = _spots.target(it)
			if not t.is_empty() and t["score"] < _best_s:
				_best_s = t["score"]
				_best = t
			continue
		var s: float = _score(it["pos"], reach + float(EXTRA.get(it["kind"], 0.0)))
		if s < _best_s + 1.5:
			var p: Dictionary = Rules.prompt(it, G, me, Data.tables)
			if p.get("key") in ["prompt_box_busy", "prompt_take", "prompt_take_drop"]:
				s -= 1.5 # my own prize first
			_offer(s, "item", it["id"], _with_keys(_not_when_full(it, p)), float(p.get("hold", 0.0)) > 0.0)
	if ctx.get("abilities") and _best.is_empty():
		var hole: int = ctx.abilities.ground.hole_near(ctx.player.pos)
		if hole != 0:
			_offer(3.0, "hole", hole, _say("spells.jump_in"))
	for d: Dictionary in ctx.grid.doors.values():
		if not ctx.grid.open.has(d["id"]):
			var near: Vector3 = _door_point(d, ctx.player.pos)
			var gap: float = Vector2(near.x - ctx.player.pos.x, near.z - ctx.player.pos.z).length()
			var seen: Vector3 = _door_point(d, ctx.player.pos + Vector3(-sin(ctx.player.yaw), 0.0, -cos(ctx.player.yaw)) * (gap + 0.3)) # the part I look at
			_offer(minf(_score(near, reach), _score(seen, reach)), "door", d["id"], Rules.door_prompt(d, G, me, ctx.grid.door_destination(d, ctx.player.pos)))
	for w: Dictionary in ctx.grid.windows.values():
		var s: float = _score(w["pos"], reach, 0.2) + 0.4
		if s < _best_s:
			_offer(s, "window", w["id"], Rules.prompt(w.merged({"kind": "window"}, true), G, me, Data.tables), true)
	_floor_guns(G, me, reach)
	if _best.get("type") == "spot":
		_spots.last = _best["id"]
		_passed = _best
		_passed_t = float(Spots.cfg()["late"])
	elif not _best.is_empty():
		_passed_t = 0.0
	return _best

## Guns on the floor cost me the one in my hand. So with anything else to use here, only the one under my crosshair counts.
func _floor_guns(G: Dictionary, me: Dictionary, reach: float) -> void:
	var other: bool = not _best.is_empty() and _best["prompt"]["ok"]
	var eye: Vector3 = ctx.player.eye_pos()
	var look: Vector3 = ctx.player.look_dir()
	var nearest: float = INF
	for d: Dictionary in G.get("drops", []):
		if str(d["kind"]) != "gun" or float(d.get("air", 0.0)) > 0.0:
			continue
		var aim: float = look.dot((d["pos"] + Vector3.UP * 0.7 - eye).normalized())
		var s: float = _score(d["pos"], reach) + (1.0 - aim) * 4.0
		if s < nearest and (aim > 0.95 or not other):
			var p: Dictionary = Rules.floor_gun(d, me, Data.tables)
			if not p.is_empty() and d.w == "cards":
				if Rules.slot_of(me.get("weapons", []), "cards") >= 0:
					p = {"key": "prompt_deck_owned", "ok": false, "cost": 0, "vars": {}}
				elif d.get("pap", false):
					p["vars"]["name"] = Guns.def("cards").pap_name
			if not p.is_empty(): # not laid there for somebody else
				nearest = s
				_best = {"type": "gun", "id": "gun:%d" % int(d["id"]), "prompt": p, "hold": false}

## Only this machine knows how many bullets I have: do not sell me ammo that does not fit.
func _not_when_full(it: Dictionary, p: Dictionary) -> Dictionary:
	if p.get("key") != "prompt_refill" or ctx.get("weapons") == null:
		return p
	for s: WeaponSlot in ctx.weapons.slots.list:
		if s.id == it["weapon"] and s.full() and s.reserve >= s.reserve_max:
			return {"key": "prompt_ammo_full", "vars": p["vars"], "cost": 0, "ok": false}
	return p

## The point of a door closest to p: wide gates can be opened from their edge.
func _door_point(d: Dictionary, p: Vector3) -> Vector3:
	if d.has("x0"):
		return Vector3(clampf(p.x, d["x0"] * MapGrid.CELL, (d["x1"] + 1) * MapGrid.CELL), d["pos"].y, clampf(p.z, d["z0"] * MapGrid.CELL, (d["z1"] + 1) * MapGrid.CELL))
	var half: Vector3 = d["size"] * 0.5 if d.get("size") is Vector3 else Vector3.ONE
	return Vector3(clampf(p.x, d["pos"].x - half.x, d["pos"].x + half.x), d["pos"].y, clampf(p.z, d["pos"].z - half.z, d["pos"].z + half.z))
