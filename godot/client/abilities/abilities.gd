class_name SpellCasting
extends Node3D
## Blip and spells on this machine: the keys, aiming, what they cost me, and who draws what. One file per school next to this one.
## Everything I do shows at once and is matched with the sim's `cast` event later; when the sim says no it is taken back.
## The HUD reads `selected`, `cds`, `wheel_open` and calls `select(school, spell)`.

const SCHOOLS := {
	"fire": preload("res://client/abilities/fire.gd"), "ice": preload("res://client/abilities/ice.gd"),
	"lightning": preload("res://client/abilities/lightning.gd"), "holy": preload("res://client/abilities/holy.gd"),
	"toon": preload("res://client/abilities/toon.gd"), "shield": preload("res://client/abilities/shield.gd"),
}
const FORGET := 12.0             # seconds until a cast nobody ended is dropped

var ctx
var selected: String = ""
var wheel_open: bool = false
var hand_up: bool = false        # my left hand is busy: the gun leaves it out
var book := SpellBook.new()
var cds: Dictionary:
	get: return book.cds

var schools: Dictionary[String, SpellSchool] = {}
var props := SpellProps.new()
var paper := SpellPaper.new()
var marks := SpellMarks.new()
var words := SpellWords.new()
var looks := SpellLooks.new()
var vfx := SpellVfx.new()
var fires := FireLines.new()
var afflict := SpellAfflict.new()
var blip := SpellBlip.new()
var hand := SpellHand.new()
var moves := SpellMoves.new()
var input := SpellInput.new()     # the three spell keys
var ground := GroundView.new()
var reacts := SpellReactions.new()

var aim: String = ""             # what the held button is aiming: "blip" or a spell
var running: SpellShow = null    # my spell that keeps my hands busy
var link: float = 0.0            # seconds I may still move the way out of my hole
var clock: float = 0.0
var cost: float = 0.0            # ms per frame, smoothed, for the dev panel and the tests
var last: float = 0.0            # ms of the last frame

var _shows: Dictionary[int, SpellShow] = {}
var _pending: Array[SpellShow] = []
var _blip_t: float = 0.0          # how long the Blip key is down
var _told: String = ""
var _deny_t: float = 0.0
var _phase: String = ""

func setup(c) -> void:
	ctx = c
	ctx.abilities = self
	name = "Abilities"
	paper.ctx = ctx
	for n: Node in [paper, marks, words, props, vfx, fires, afflict, looks, ground, hand]:
		add_child(n)
	paper.setup(ctx)
	marks.setup(ctx, paper)
	words.setup(ctx)
	props.setup(ctx)
	vfx.setup(self)
	props.toon = vfx.material("toon_prop")
	props.toon.next_pass = vfx.material("toon_ink")
	fires.setup(self)
	afflict.setup(self)
	looks.setup(self)
	ground.setup(self)
	hand.setup(self)
	moves.setup(self)
	blip.setup(self)
	input.setup(self)
	reacts.setup(self)
	for id: String in SCHOOLS:
		var s: SpellSchool = SCHOOLS[id].new()
		s.name = id.capitalize()
		add_child(s)
		s.setup(self)
		schools[id] = s
	if ctx.net:
		ctx.net.lost.connect(_lost)
	ctx.on("cast", _on_cast)
	ctx.on("spell", _on_spell)
	ctx.on("nocast", _on_no)
	ctx.on("cd", func(e: Dictionary) -> void:
		if mine(e):
			if e.get("reset", false):
				book.reset()
				ctx.player.mana = ctx.player.max_mana
				return
			book.cool(str(e.get("spell", "")), float(e.get("secs", 0.0)))
			if e.has("spare"):
				book.spare[e["spell"]] = e["spare"])
	ctx.on("boon", _on_boon)
	ctx.on("phase", func(e: Dictionary) -> void: if str(e.get("now", "")) != "play": reset())
	ctx.on("welcome", func(_e: Dictionary) -> void: reset())

func _lost() -> void:
	input.interrupt_channel()
	for s: SpellShow in _shows.values():
		if not s.over and s.row.get("channel", false):
			schools[s.school].heard(s, {"a": "stream_end"})

func _exit_tree() -> void:
	if is_instance_valid(hand) and hand.get_parent() != self:
		hand.queue_free()
	moves.let_go()

func reset() -> void:
	aim = ""
	running = null
	link = 0.0
	_shows.clear()
	_pending.clear()
	book.reset()
	input.reset()
	moves.stop()
	for n: Object in [paper, marks, words, looks, vfx, ground, fires, afflict, hand, blip, reacts]:
		n.call("reset")
	for s: SpellSchool in schools.values():
		s.reset()
	props.reset() # last: the schools have given back what they held

# ---- who and where ----
func mine(e: Dictionary) -> bool:
	return int(e.get("pid", 0)) == ctx.my_id

func color_of(pid: int) -> Color:
	return E.COLORS[clampi(int(ctx.row(pid).get("color", 0)), 0, E.COLORS.size() - 1)]

func feet(pid: int) -> Vector3:
	if pid == ctx.my_id:
		return ctx.player.pos
	var q: PView = ctx.players.get(pid)
	return q.pos if q else Vector3.INF

func yaw_of(pid: int) -> float:
	if pid == ctx.my_id:
		return ctx.player.yaw
	var q: PView = ctx.players.get(pid)
	return q.yaw if q else 0.0

## Where the casting hand is in the world, as it looks on this screen.
func hand_at(pid: int) -> Vector3:
	if pid == ctx.my_id and not ctx.player.free_cam:
		return hand.tip()
	var q: PView = ctx.players.get(pid)
	if q and q.body is RemotePlayer:
		return (q.body as RemotePlayer).arm_point(-1.0, true) if (q.body as RemotePlayer).has_method("arm_point") else q.pos + Vector3.UP * 1.3
	var p: Vector3 = feet(pid)
	return p + Vector3.UP * 1.3 if p.is_finite() else Vector3.INF

func eye() -> Vector3:
	var p: Vector3 = ctx.player.pos
	return Vector3(p.x, p.y + clampf(ctx.player.rig.eye, 0.6, 1.75), p.z)

func look() -> Vector3:
	return ctx.player.look_dir()

func gratis() -> bool:
	return float((ctx.G.get("fx", {}) as Dictionary).get("zoomies", 0.0)) > 0.0

func airborne() -> bool:
	return not ctx.player.on_ground

## Is it in one of my slots?
func carries(id: String) -> bool:
	return AbilityRules.knows(ctx.me.get("spells", []), id)

## Shakes my view when something big happens near me.
func shake(at: Vector3, amount: float, reach: float = 18.0) -> void:
	var d: float = at.distance_to(ctx.player.pos)
	if d < reach:
		ctx.player.shake(amount * (1.0 - d / reach))

func sound(key: String, at: Vector3 = Vector3.INF, vol: float = 1.0, rate: float = 1.0) -> void:
	ctx.sound(key, {"pos": at, "vol": vol, "rate": rate} if at.is_finite() else {"vol": vol, "rate": rate})

func loop(key: String, at: Vector3 = Vector3.INF, vol: float = 1.0) -> int:
	if ctx.audio and ctx.audio.has_method("loop"):
		return ctx.audio.loop(key, {"pos": at, "vol": vol} if at.is_finite() else {"vol": vol})
	return 0

func loop_end(h: int) -> int:
	if h and ctx.audio and ctx.audio.has_method("stop"):
		ctx.audio.stop(h, true)
	return 0

func loop_at(h: int, at: Vector3) -> void:
	if h and ctx.audio and ctx.audio.has_method("move"):
		ctx.audio.move(h, at)

# ---- choosing ----
func select(_school: String, spell: String) -> void:
	if spell != selected and carries(spell):
		input.drop()
		selected = spell
		hand.show_off(spell)
	_tell()

func _tell() -> void:
	if _told != selected and selected != "":
		_told = selected
		ctx.send({"t": "spell", "spell": selected})

## What the last key held is still mine? Else the first one I have.
func _pick_first() -> void:
	if selected != "" and carries(selected):
		return
	selected = ""
	for id: Variant in ctx.me.get("spells", []):
		if str(id) != "":
			selected = str(id)
			return

# ---- keys ----
func ready_to_cast() -> bool:
	var p = ctx.player
	return ctx.playing() and not p.down and not p.dead and not p.seated and not ctx.me.is_empty() and p.locked() and not wheel_open and not ctx.menu_open()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and ctx != null:
		input.interrupt_channel()

func _unhandled_input(event: InputEvent) -> void:
	if ctx == null or event.is_echo() or event is InputEventMouseMotion:
		return
	if event.is_action_pressed("blip"):
		if ready_to_cast():
			input.interrupt_channel()
			input.drop()
			aim = "blip"
			_blip_t = 0.0
			blip.start_aim()
	elif event.is_action_released("blip"):
		if aim == "blip":
			aim = ""
			blip.let_go(_blip_t)
	elif input.event(event):
		if is_inside_tree():
			get_viewport().set_input_as_handled()

func refuses(id: String) -> String:
	return book.refuses(ctx.stats, id, ctx.player.mana, AbilityRules.mana_cost(ctx.stats, id, airborne(), gratis()))

func deny(key: String, id: String = "") -> void:
	sound("deny", Vector3.INF, 0.7)
	hand.shrug()
	if clock - _deny_t > 0.7:
		_deny_t = clock
		var name_: String = str((Data.row("blip", "base") if id == "blip" else Data.row("spells", id)).get("name", "Blip"))
		ctx.toast(Data.text(key, {"name": name_, "n": ceili(float(book.cds.get(id, 0.0)))}), Pal.SCHOOL.get(str(Data.row("spells", id).get("school", "blip")), Pal.MAGIC))

# ---- casting ----
## more goes along with the message. null = nothing to aim at.
func _go(id: String, at: Vector3 = Vector3.INF, who: int = 0, more: Dictionary = {}) -> SpellShow:
	var s := SpellShow.new()
	s.pid = ctx.my_id
	s.mine = true
	s.spell = id
	s.row = AbilityRules.numbers(ctx.stats, id)
	s.school = str(s.row["school"])
	s.o = eye()
	s.d = look()
	s.at = at
	s.target = who
	match str(s.row["target"]):
		"lock":
			var z: ZView = pick_zombie(s.n("cone"), s.n("range"))
			if z != null:
				s.target = z.id
			if s.row.get("channel", false):
				more["seek"] = true # the named target may die before the press arrives
			elif z == null:
				deny("spells.no_aim", id)
				return null
		"paint":
			var q: Dictionary = FireRules.land(ctx.grid, s.o, s.d, s.n("range"))
			if not q["ok"]:
				deny("spells.no_aim", id)
				return null
			s.at = q["pos"]
	var price: float = AbilityRules.mana_cost(ctx.stats, id, airborne(), gratis())
	var paid: float = book.pay(ctx.stats, id, ctx.player.mana, price, not s.row.get("cd_from_end", false))
	ctx.player.mana = maxf(0.0, ctx.player.mana - paid)
	if s.row.get("channel", false):
		s.bag["spent"] = paid
		busy(s, true)
	_told = id
	_pending.append(s)
	_send(s, "press", more)
	Controls.buzz(0.55, 0.08)
	hand.cast(id)
	ctx.player.stop_dance()
	schools[s.school].begin(s)
	return s

func _send(s: SpellShow, a: String, more: Dictionary = {}) -> void:
	var m: Dictionary = {"t": "cast", "spell": s.spell, "a": a, "o": eye(), "d": look()}
	if a == "press":
		m["o"] = s.o
		m["d"] = s.d
		if s.at.is_finite():
			m["at"] = s.at
		if s.target != 0:
			m["id"] = s.target
	elif s.at.is_finite():
		m["at"] = s.at
	m.merge(more)
	ctx.send(m)

## My last cast of this spell that still does something.
func _alive(id: String) -> SpellShow:
	for s: SpellShow in _pending:
		if s.spell == id and not s.over:
			return s
	for s: SpellShow in _shows.values():
		if s.mine and s.spell == id and not s.over and not s.free:
			return s
	return null

func busy(s: SpellShow, held: bool) -> void:
	running = s
	s.bag["held"] = held

func done(s: SpellShow) -> void:
	s.over = true
	if running == s:
		running = null

# ---- finding somebody ----
func pick_zombie(cone: float, reach: float) -> ZView:
	var o: Vector3 = eye()
	var d: Vector3 = look()
	var best: ZView = null
	var least: float = cos(deg_to_rad(cone))
	for id: int in ctx.zombies:
		var z: ZView = ctx.zombies[id]
		var to: Vector3 = z.pos + Vector3.UP * z.height * 0.6 - o
		var l: float = to.length()
		if l > reach or l < 0.01 or z.state == E.ZS.SPAWN:
			continue
		var c: float = to.dot(d) / l
		if c > least and ctx.grid.ray(o, to / l, l) >= l - 0.3:
			least = c
			best = z
	return best

func pick_friend(cone: float, reach: float) -> int:
	var o: Vector3 = eye()
	var d: Vector3 = look()
	var best: int = 0
	var least: float = cos(deg_to_rad(cone))
	for id: int in ctx.players:
		var q: PView = ctx.players[id]
		if id == ctx.my_id or q.has("DEAD"):
			continue
		var to: Vector3 = q.pos + Vector3.UP * (0.4 if q.has("DOWN") else 1.0) - o
		var l: float = to.length()
		if l > reach or l < 0.01:
			continue
		var c: float = to.dot(d) / l
		if c > least and ctx.grid.ray(o, to / l, l) >= l - 0.3:
			least = c
			best = id
	return best

# ---- the sim ----
func _on_cast(e: Dictionary) -> void:
	var id: String = str(e.get("spell", ""))
	var school: String = str(e.get("school", ""))
	if not schools.has(school):
		return
	var s: SpellShow = null
	if mine(e) and not e.get("free", false):
		for q: SpellShow in _pending:
			if q.spell == id and q.id < 0:
				s = q
				break
	if s:
		_pending.erase(s)
		s.id = int(e.get("id", 0))
		_shows[s.id] = s
		schools[school].confirmed(s, e)
		return
	s = SpellShow.new()
	s.id = int(e.get("id", 0))
	s.t = float(e.get("age", 0.0))
	s.pid = int(e.get("pid", 0))
	s.mine = mine(e)
	s.free = e.get("free", false) or s.mine # an extra shot of mine: no hands either
	s.spell = id
	s.school = school
	s.row = Data.row("spells", id).duplicate()
	s.row.merge(e, true)
	s.o = e.get("o", feet(s.pid) + Vector3.UP * 1.6)
	s.d = e.get("d", Vector3.FORWARD)
	s.at = e.get("at", Vector3.INF)
	s.target = int(e.get("target", 0))
	_shows[s.id] = s
	if not s.free and not e.has("age"):
		_wave(s)
	schools[school].begin(s)

## Others move their arm too.
func _wave(s: SpellShow) -> void:
	var q: PView = ctx.players.get(s.pid)
	if q:
		q.cast = str((Data.row("spell_feel", "hands").get(s.spell, {}) as Dictionary).get("arm", "throw"))
		q.cast_t = 0.45

func _on_spell(e: Dictionary) -> void:
	var s: SpellShow = _shows.get(int(e.get("id", 0)))
	var school: String = s.school if s else str(Data.row("spells", str(e.get("spell", ""))).get("school", ""))
	if schools.has(school):
		schools[school].heard(s, e)
	if s and s.mine:
		input.heard(s, e)
	if s and str(e.get("a", "")) in ["land", "end"]: # done: nobody looks for it any more
		s.over = true

func _on_no(e: Dictionary) -> void:
	if not mine(e):
		return
	var id: String = str(e.get("spell", ""))
	var why: String = str(e.get("why", "aim"))
	ctx.player.mana = minf(ctx.player.max_mana, ctx.player.mana + book.undo(id, why))
	if why == "mana" and e.has("mana"): # it knows better
		ctx.player.mana = minf(ctx.player.mana, maxf(0.0, float(e["mana"])))
	if id == "blip":
		blip.refused(why)
		return
	for s: SpellShow in _pending:
		if s.spell == id:
			_pending.erase(s)
			schools[s.school].refused(s, why)
			input.refused(s)
			done(s)
			break
	deny("spells.no_" + why, id)

func _on_boon(e: Dictionary) -> void:
	var what: String = str(e.get("what", ""))
	if what.begins_with("cooldown:"):
		book.hurry(what.trim_prefix("cooldown:"), float(e.get("n", 0.0)) + float(e.get("secs", 0.0)), float(e.get("frac", 0.0)), ctx.stats)

# ---- every frame ----
func _process(dt: float) -> void:
	if ctx == null:
		return
	var t0: int = Time.get_ticks_usec()
	dt = minf(dt, 0.05)
	clock += dt
	_mine(dt)
	for id: int in _shows:
		var s: SpellShow = _shows[id]
		s.t += dt
		if s.t > FORGET and not s.row.get("channel", false):
			s.over = true
	_sweep()
	for s: SpellShow in _pending:
		s.t += dt
	if not _pending.is_empty() and _pending[0].t > 2.5: # never answered
		done(_pending.pop_front())
	for id: String in schools:
		schools[id].tick(dt)
	blip.tick(dt)
	vfx.tick(dt)
	looks.tick(dt)
	moves.tick(dt)
	hand.tick(dt)
	props.tick(dt)
	paper.tick(dt)
	marks.tick(dt, clock)
	words.tick(dt)
	ground.tick(dt)
	fires.tick(dt)
	afflict.tick(dt)
	last = (Time.get_ticks_usec() - t0) * 0.001
	cost = lerpf(cost, last, 0.05)

## Forgets one finished cast per frame: no list has to be copied for it.
func _sweep() -> void:
	for id: int in _shows:
		if _shows[id].over and _shows[id].t > 3.0:
			_shows.erase(id)
			return

func _mine(dt: float) -> void:
	if ctx.me.is_empty():
		return
	if ctx.me.get("unlimited", false):
		book.reset()
		ctx.player.mana = ctx.player.max_mana
	book.tick(dt, ctx.stats)
	ctx.player.max_mana = AbilityRules.mana_max(ctx.stats)
	link = maxf(0.0, link - dt)
	_pick_first()
	input.tick(dt)
	if aim == "blip":
		_blip_t += dt
		if ready_to_cast():
			blip.show_aim(_blip_t)
		else:
			input.drop()
