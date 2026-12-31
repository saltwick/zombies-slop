class_name SpellInput
extends RefCounted
## The spell keys: one per slot (cast, cast2, cast3). Decides what a press, a hold and a release mean for each spell, aims, and keeps my mana in step with
## what the host takes while a key is down (charging, riding, the ward). What it looks like is up to the schools, what is sent goes through abilities.gd.

const KEYS: Array[String] = ["cast", "cast2", "cast3"]
const AIMED: Array[String] = ["spot", "ally", "near", "wall"]
const SAY := 0.2                 # seconds between two "still holding"
const HERE := 0.2                # a tap this short puts a Bubble where I stand

var ab: SpellCasting
var ctx
var key: String = ""             # the key that is down for what I do right now
var spot: Dictionary = {"ok": false, "pos": Vector3.ZERO}
var in_hand: String = ""         # taken from the wheel: the left mouse casts it
var blocks := IceBlocks.new()
var guest := GuestRide.new()
var _hold_t: float = 0.0
var _say_t: float = 0.0
var _turned: bool = false        # the wall stands across: right mouse
var _turn_was: bool = false
var _slide: SpellShow = null     # an Ice Patch whose key is still down
var _mark: MeshInstance3D = null
var _row: Dictionary = {}        # numbers of what I aim, once per press
var _load: float = 0.0           # what presses against my ward, as the host says

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	blocks.setup(ctx)
	guest.setup(ab)
	ctx.on("ward", _on_ward)

func reset() -> void:
	drop()
	key = ""
	in_hand = ""
	_slide = null
	_load = 0.0
	blocks.reset()
	guest.reset()

# ---- what I carry ----
func slot(i: int) -> String:
	var list: Array = ctx.me.get("spells", [])
	return str(list[i]) if i < list.size() else ""

func key_of(id: String) -> String:
	var i: int = (ctx.me.get("spells", []) as Array).find(id)
	return KEYS[i] if i >= 0 and i < KEYS.size() else ""

func channeling() -> bool:
	return ab.running != null and ab.running.row.get("channel", false)

func interrupt_channel() -> void:
	if channeling():
		let_go()

## Ward, a channel or a spell waiting for the mouse keeps the gun and knife down.
func arms_full() -> bool:
	return channeling() or in_hand != "" or ab.aim == "ice_wall" or (ab.running != null and ab.running.spell == "ward")

# ---- keys ----
func event(e: InputEvent) -> bool:
	for i: int in KEYS.size():
		if e.is_action_pressed(KEYS[i]):
			if ctx.get("interact") and ctx.interact.has_method("take_slot") and ctx.interact.take_slot(i): # an altar wants to know which one goes
				return true
			if ab.ready_to_cast():
				in_hand = ""
				_down(KEYS[i], slot(i))
			return true
		if e.is_action_released(KEYS[i]):
			_up(KEYS[i])
			return true
	if in_hand != "" or key == "fire":
		if e.is_action_pressed("fire"):
			if ab.ready_to_cast():
				_down("fire", in_hand)
			return true
		if e.is_action_released("fire"):
			_up("fire")
			return true
	if ab.aim == "ice_wall" and e.is_action_pressed("ads"):
		_turned = not _turned
		ab.sound("ui_hover", Vector3.INF, 0.6)
		return true
	return false

func take_in_hand(id: String) -> void:
	interrupt_channel()
	in_hand = id if ab.carries(id) else ""
	if in_hand != "":
		ab.select("", id)
		ab.hand.show_off(id)

func _down(action: String, id: String) -> void:
	if ab.aim == "blip":
		drop()
	if id == "":
		ab.deny("spells.no_slot" if not (ctx.me.get("spells", []) as Array).all(func(s: Variant) -> bool: return str(s) == "") else "spells.none")
		return
	if _slide != null and _slide.spell == id:
		return
	if channeling() and ab.running.spell != id:
		interrupt_channel()
	if ab.running:
		if ab.running.spell == id:
			ab.schools[ab.running.school].again(ab.running)
		return
	if ab.aim != "": # one wall at a time: the second key puts the first one away
		drop()
	ab.selected = id
	if id == "pocket_hole" and ab.link > 0.0:
		_aim(action, id)
		return
	if id == "ice_wall" and blocks.mine(ctx.my_id) != 0 and AbilityRules.trick(ctx.stats, id, "topple"):
		ctx.send({"t": "cast", "spell": id, "a": "press", "o": ab.eye(), "d": ab.look()})
		ab.hand.cast(id)
		return
	var live: SpellShow = ab._alive(id)
	if live and ab.schools[live.school].again(live):
		return
	var why: String = ab.refuses(id)
	if why != "":
		ab.deny("spells.no_" + why, id)
		in_hand = ""
		return
	var spell: Dictionary = Data.row("spells", id)
	if spell.get("channel", false) and ctx.weapons is Weapons:
		if not ctx.weapons.can_channel():
			ab.deny("spells.no_hands", id)
			return
		ctx.weapons.knife.put_away()
	var target: String = str(spell.get("target", ""))
	if AIMED.has(target):
		_aim(action, id)
		return
	key = action
	_say_t = 0.0
	var at: Vector3 = Vector3.INF
	if target == "luck": # only the anvil cares, and nobody knows yet whether it is one
		_row = AbilityRules.numbers(ctx.stats, id)
		_look_for(id)
		at = spot["pos"] if spot["ok"] else Vector3.INF
	var s: SpellShow = ab._go(id, at)
	if s == null:
		key = ""
		return
	if target == "ward":
		ab.busy(s, true)
		_load = 0.0
		ab.moves.start(SpellMoves.WARD, s)
	elif s.row.has("slide_after"):
		_slide = s
	if ab.running == null and _slide == null:
		_done_with()

func _aim(action: String, id: String) -> void:
	key = action
	ab.aim = id
	_hold_t = 0.0
	_turned = false
	_row = AbilityRules.numbers(ctx.stats, id)

## in_hand goes back to the gun once the spell is out.
func _done_with() -> void:
	if key == "fire":
		in_hand = ""
	key = ""

func _up(action: String) -> void:
	if action != key:
		return
	var r: SpellShow = ab.running
	if r and r.bag.get("held", false):
		r.bag["held"] = false
		ab._send(r, "release")
		ab.schools[r.school].heard(r, {"a": "let_go"})
		if r.row.get("channel", false):
			_finish_channel(r)
		elif r.spell == "ward":
			_ward_over(r)
		_done_with()
	elif _slide:
		_stop_slide()
		_done_with()
	elif ab.aim != "" and ab.aim != "blip":
		_place()
		_done_with()
	else:
		_done_with()

func _place() -> void:
	var id: String = ab.aim
	_look_for(id)
	var linking: bool = id == "pocket_hole" and ab.link > 0.0
	var here: bool = str(_row["target"]) == "near" and (_hold_t < HERE or not spot["ok"])
	drop()
	if here:
		ab._go(id)
	elif not spot["ok"]:
		ab.deny("spells.no_aim", id)
	elif linking:
		ab.link = 0.0
		ctx.send({"t": "cast", "spell": id, "a": "press", "o": ab.eye(), "d": ab.look(), "at": spot["pos"]})
		ab.hand.cast(id)
	else:
		ab._go(id, spot["pos"] if spot["pos"] is Vector3 else Vector3.INF, int(spot.get("id", 0)), {"turn": _turned} if id == "ice_wall" else {})

func drop() -> void:
	ab.aim = ""
	ab.marks.hush()
	ab.marks.give(_mark)
	_mark = null

## Everything goes back: a menu opened, I went down.
func let_go() -> void:
	drop()
	in_hand = ""
	if key != "":
		_up(key)

# ---- what goes on while a key is down ----
## Is this the Ice Patch whose key I still hold, so that it may turn into the slide?
func holds(s: SpellShow) -> bool:
	return _slide != null and _slide == s

func _stop_slide() -> void:
	var s: SpellShow = _slide
	_slide = null
	ab._send(s, "release")
	if ab.moves.mode == SpellMoves.RIDE:
		ab.schools["ice"].get("ride").call("_get_off", 0.0, true)

func _ward_over(s: SpellShow) -> void:
	if ab.moves.mode == SpellMoves.WARD:
		ab.moves.mode = SpellMoves.NONE
	ab.done(s)
	_load = 0.0

func _finish_channel(s: SpellShow) -> void:
	s.t = 0.0 # keep it for the host’s final bill even after a long hold
	var field: String = "cd_empty" if ctx.player.mana <= 0.0 else "cd"
	ab.book.cool(s.spell, AbilityRules.cooldown(ctx.stats, s.spell, field))
	ab.done(s)
	_done_with()

## A `spell` event about something of mine: the ones that end what my hands do.
func heard(s: SpellShow, e: Dictionary) -> void:
	if e.get("a") == "stream_end" and s.bag.has("spent"):
		if ab.running == s:
			_finish_channel(s)
		var spent: float = float(e["spent"]) if e["hit"] else 0.0
		ctx.player.mana = clampf(ctx.player.mana + float(s.bag["spent"]) - spent, 0.0, ctx.player.max_mana)
		if not e["hit"]:
			ab.book.cool(s.spell, 0.0)
			ab.deny("spells.no_aim", s.spell)
		elif not ctx.me.get("unlimited", false):
			ab.book.cool(s.spell, maxf(0.0, float(e.cd) - s.t))
	elif s.spell == "ward" and str(e.get("a", "")) in ["end", "burst", "throw"] and ab.running == s:
		if e["a"] == "burst":
			ctx.player.mana = 0.0
		s.bag["held"] = false
		_ward_over(s)
		_done_with()
	elif s.spell == "fireball" and str(e.get("a", "")) in ["throw", "end"] and key != "" and ab.running == null:
		_done_with() # held too long: it flew by itself

func refused(s: SpellShow) -> void:
	if _slide == s:
		_slide = null
	if s.spell == "ward":
		_ward_over(s)
	if ab.running == s or ab.running == null:
		_done_with()

func _on_ward(e: Dictionary) -> void:
	if not ab.mine(e):
		return
	_load = float(e.get("load", 0.0))
	ab.moves.ward_v = float(e.get("v", 0.0))

func tick(dt: float) -> void:
	blocks.tick(dt)
	guest.tick(dt)
	var p = ctx.player
	_pay(dt)
	if key == "" and ab.aim == "":
		if in_hand != "" and (not ab.ready_to_cast() or not ab.carries(in_hand)):
			in_hand = ""
		return
	if not ab.ready_to_cast() or (channeling() and (not ab.carries(ab.running.spell) or (ctx.weapons is Weapons and not ctx.weapons.can_channel()))):
		let_go()
		return
	_hold_t += dt
	var r: SpellShow = ab.running
	var tell: SpellShow = _slide if _slide else (r if r and (channeling() or r.spell in ["ward", "fireball"]) else null)
	if tell:
		_say_t += dt
		var interval: float = tell.n("pulse") if channeling() else SAY
		if _say_t + 0.0001 >= interval:
			_say_t = _say_t - interval if channeling() else 0.0
			ab._send(tell, "hold")
	if _slide and (_slide.over and _slide.t > 1.5 and ab.moves.mode != SpellMoves.RIDE or p.mana <= 0.0):
		_slide = null # jumped off, or it never came
		_done_with()
	if ab.aim == "blip":
		return
	if ab.aim != "":
		_show()

## The host takes this too, tick by tick.
func _pay(dt: float) -> void:
	var p = ctx.player
	var free: bool = ab.gratis()
	var r: SpellShow = ab.running
	var regen: float = AbilityRules.mana_regen(ctx.stats)
	if channeling():
		regen = 0.0
		if not free and not ctx.me.get("unlimited", false) and r.t >= r.n("pulse") and r.target != 0:
			var cost: float = minf(p.mana, r.n("mana_s") * dt)
			p.mana -= cost
			r.bag["spent"] += cost
			if p.mana <= 0.0:
				let_go()
	elif r and not free:
		if r.spell == "ward":
			regen = 0.0
			p.mana -= (r.n("mana_s") + r.n("mana_w") * minf(_load, float(WardRules.cfg()["most"]))) * dt
		elif r.spell == "fireball" and r.t < r.n("charge"):
			p.mana -= r.n("mana_more") * dt / r.n("charge")
	if _slide and not free and ab.moves.mode == SpellMoves.RIDE:
		p.mana -= _slide.n("slide_mana") * dt
	p.mana = clampf(p.mana + regen * dt, 0.0, p.max_mana) if ctx.playing() else p.max_mana

# ---- aiming ----
func _look_for(id: String) -> void:
	var o: Vector3 = ab.eye()
	var d: Vector3 = ab.look()
	if str(_row["target"]) == "ally":
		var who: int = ab.pick_friend(float(_row["cone"]), float(_row["range"]))
		spot = {"ok": true, "pos": Vector3.INF, "id": who if who else ctx.my_id}
		return
	var linking: bool = id == "pocket_hole" and ab.link > 0.0
	spot = AbilityRules.aim_spot(ctx.grid, o, d, float(_row["exit_range"] if linking else _row["range"]))
	if not linking and id != "ice_wall":
		_under_feet(float(_row["range"]))
	if linking and spot["ok"]:
		var hole: Vector3 = (ab.schools["toon"] as Object).get("my_hole")
		if hole.is_finite() and Vector2(hole.x - spot["pos"].x, hole.z - spot["pos"].z).length() > float(_row["exit_range"]):
			spot["ok"] = false

## A zombie under the crosshair: the spell lands at its feet, not on the floor far behind it.
func _under_feet(reach: float) -> void:
	if ctx.weapons == null:
		return
	var o: Vector3 = ab.eye()
	var hits: HitTest = ctx.weapons.hits
	var hit: Dictionary = hits.first(o, ab.look(), hits.wall(o, ab.look(), reach + 4.0), 0.1)
	if hit.is_empty():
		return
	var feet: Vector3 = AbilityRules.floor_under(ctx.grid, hit["z"].pos + Vector3.UP * 0.2, 3.0)
	if feet.is_finite() and Vector2(feet.x - o.x, feet.z - o.z).length() <= reach:
		spot = {"ok": true, "pos": feet}

func _show() -> void:
	var id: String = ab.aim
	_look_for(id)
	if id == "ice_wall":
		_show_wall()
		return
	var marks: SpellMarks = ab.marks
	var tone: Color = Color(str(Data.row("schools", str(_row["school"])).get("color", "#ffffff")))
	var beat: float = 0.5 + 0.5 * sin(ab.clock * 5.0)
	if _mark == null:
		_mark = marks.take()
	if str(_row["target"]) == "ally":
		var who: int = int(spot["id"])
		var p: Vector3 = ab.feet(who)
		marks.put(_mark, p, 0.75, SpellMarks.LIGHT, tone, beat, ab.clock)
		marks.dots.visible = false
		if who == ctx.my_id:
			marks.say(ctx.player.pos + ctx.camera.global_basis.z * -2.2 + Vector3.UP * 0.9, Data.text("spells.aim_self"), tone)
		else:
			marks.path(ab.hand.tip(), p + Vector3.UP * 1.1, tone)
			marks.say(p + Vector3.UP * 2.7, str(ctx.row(who).get("name", "")), tone)
		return
	var linking: bool = id == "pocket_hole" and ab.link > 0.0
	var style: int = {"smite": SpellMarks.LIGHT, "pocket_hole": SpellMarks.EXIT if linking else SpellMarks.HOLE}.get(id, SpellMarks.RING)
	var at: Vector3 = spot["pos"]
	if str(_row["target"]) == "near" and (_hold_t < HERE or not spot["ok"]):
		at = ctx.player.pos
	elif not spot["ok"]:
		marks.put(_mark, at, 0.5, SpellMarks.NO, SpellMarks.GREY)
		marks.dots.visible = false
		return
	marks.put(_mark, at, 0.8 if linking else float(_row["r"]), style, tone, beat, ctx.player.yaw)
	marks.path(ab.hand.tip(), at + Vector3.UP * 0.05, tone, 0.14)

## The outline of the wall as the host would build it from here.
func _show_wall() -> void:
	var f: Vector3 = AbilityRules.look(ctx.player.yaw, 0.0)
	var yaw: float = wrapf(atan2(-f.x, -f.z) + (PI * 0.5 if _turned else 0.0), -PI, PI)
	var heads: Array = [ctx.player.pos]
	for id: int in ctx.players:
		if id != ctx.my_id:
			heads.append(ctx.players[id].pos)
	var at: Vector3 = spot["pos"]
	var rows: Array = IceWallRules.fit(ctx.grid, at, yaw, float(_row["len"]), float(_row["height"]), float(_row["width"]), int(_row["blocks"]), heads) if spot["ok"] else []
	if rows.is_empty():
		spot["ok"] = false
		if at.is_finite():
			rows = [{"i": 0, "pos": at, "w": 1.4, "h": float(_row["height"]) * 0.5, "y": 0.0}]
	var view: IceWallView = ab.schools["ice"].get("wall")
	if view:
		view.preview(rows, yaw, float(_row["width"]), spot["ok"])
