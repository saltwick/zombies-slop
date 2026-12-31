class_name SpellBlip
extends RefCounted
## Blip: hold for the preview, let go and you are there. The move is mine at once, by the same search the sim makes (AbilityRules.blip_target);
## if the sim disagrees its `tp` puts me back and refused() says why. What stays behind is a paper cut-out, a POP and confetti.

const PINK := Color("d765e0")
const TONE := SpellVfx.Pal8.BLIP
const TAP := 0.18                # with the way back open, a tap goes back and a longer press aims

var ab: SpellCasting
var ctx
var target: Dictionary = {"ok": false, "pos": Vector3.ZERO, "climb": false, "hit": Vector3.ZERO}
var _mark: MeshInstance3D = null
var _back: MeshInstance3D = null
var _from: Vector3 = Vector3.INF   # where my last Blip started, for the way back
var _return_until: float = 0.0
var _denied: bool = false
var _seen := Transform3D()         # what the preview was worked out for
var _reach: float = 14.0
var _kept: Array[Dictionary] = []  # my Blips the sim has not answered yet: {to, t}

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	ctx.on("blip", _on_blip)
	ctx.on("summon", _on_summon)
	ctx.on("tp", func(e: Dictionary) -> void: if ab.mine(e): _from = Vector3.INF)

func reset() -> void:
	_kept.clear()
	_from = Vector3.INF
	_drop()
	if _back:
		ab.marks.give(_back)
		_back = null

func _drop() -> void:
	ab.marks.hush()
	ab.marks.give(_mark)
	_mark = null

func _feel() -> Dictionary:
	return Data.row("spell_feel", "blip")

func find() -> Dictionary:
	var now := Transform3D(Basis(), ctx.player.pos)
	now.basis.x = Vector3(ctx.player.yaw, ctx.player.pitch, ctx.player.rig.eye)
	if now == _seen and target["ok"]:
		return target
	_seen = now
	_reach = float(AbilityRules.numbers(ctx.stats, "blip")["range"])
	target = AbilityRules.blip_target(ctx.grid, AbilityRules.blip_eye(ctx.player.pos, ab.eye().y), ab.look(), _reach)
	if target["ok"] and (target["pos"] as Vector3).distance_to(ctx.player.pos) < float(Data.row("blip", "base").get("min", 0.5)):
		target["ok"] = false
	return target

# ---- the preview ----
func start_aim() -> void:
	_denied = not can_return() and ab.refuses("blip") == "cooldown"
	if _denied:
		ab.deny("spells.no_cooldown", "blip")

func show_aim(held: float) -> void:
	if held < float(_feel().get("show_after", 0.07)): # a tap shows nothing: it is gone before you could read it
		return
	find()
	var m: SpellMarks = ab.marks
	if _mark == null:
		_mark = m.take()
	var why: String = ab.refuses("blip")
	var at: Vector3 = target["pos"]
	if not target["ok"]:
		m.ghost.visible = false
		var hit: Vector3 = target["hit"]
		var eye: Vector3 = ab.eye()
		var far: bool = eye.distance_to(hit) >= _reach - 0.05
		m.put(_mark, Vector3(hit.x, ctx.grid.floor_at(hit), hit.z), 0.45, SpellMarks.NO, SpellMarks.GREY, 1.0, ctx.player.yaw)
		m.path(ab.hand.tip(), hit, SpellMarks.GREY, 0.03)
		m.say(hit - ab.look() * 0.4 + Vector3.UP * 0.25, Data.text("spells.short_" + why if why != "" else ("spells.blip_far" if far else "spells.blip_blocked")), SpellMarks.GREY)
		return
	var c: Color = PINK if why == "" else SpellMarks.GREY
	m.put(_mark, at, 0.55, SpellMarks.LAND if why == "" else SpellMarks.NO, c, 1.0, ctx.player.yaw)
	m.ghost.visible = true
	m.ghost.position = at
	m.ghost.rotation.y = ctx.player.yaw + PI
	m.ghost.set_instance_shader_parameter("tint", Color(c, clampf(ctx.player.pos.distance_to(at) * 0.4 - 0.3, 0.0, 0.95)))
	m.path(ab.hand.tip(), at + Vector3.UP * 0.1, c, 0.05)
	var note: String = ""
	if why != "":
		note = Data.text("spells.short_" + why)
	elif target["climb"]:
		note = Data.text("spells.blip_up")
	m.say(at + Vector3.UP * 2.15, note, c)

func can_return() -> bool:
	return _from.is_finite() and ab.clock < _return_until

func let_go(held: float) -> void:
	_drop()
	if not ab.ready_to_cast():
		return
	if held < TAP and can_return():
		_from = Vector3.INF
		ctx.send({"t": "blip", "back": true})
		return
	if not _denied or ab.refuses("blip") != "cooldown":
		go()

# ---- the move ----
func go() -> bool:
	var why: String = ab.refuses("blip")
	if why != "":
		ab.deny("spells.no_" + why, "blip")
		return false
	find()
	if not target["ok"]:
		ab.deny("spells.no_aim", "blip")
		return false
	var p = ctx.player
	var from: Vector3 = p.pos
	var o: Vector3 = ab.eye()
	var d: Vector3 = ab.look()
	var st: Stats = ctx.stats
	p.mana = maxf(0.0, p.mana - ab.book.pay(st, "blip", p.mana, AbilityRules.mana_cost(st, "blip", ab.airborne(), ab.gratis())))
	ctx.send({"t": "blip", "from": from, "to": target["pos"], "o": o, "d": d})
	ab.moves.blipped()
	p.teleport(target["pos"], INF, float(Data.row("blip", "base").get("keep_speed", 0.25)))
	p.stop_dance()
	_kept.append({"to": p.pos, "t": ab.clock})
	if _kept.size() > 6:
		_kept.pop_front()
	_seen = Transform3D()
	_from = from
	_return_until = ab.clock + st.ask("blip_return", 0.0)
	var f: Dictionary = _feel()
	var way: Vector3 = o - Vector3(p.pos.x, p.pos.y + p.rig.eye, p.pos.z)
	p.rig.slip = way.limit_length(float(f.get("slip", 9.0))) # the picture follows in a few hundredths of a second
	p.rig.fov += float(f.get("fov", 12.0)) * float(ctx.setting("shake"))
	p.rig.roll += float(f.get("roll", 0.02)) * (1.0 if randf() < 0.5 else -1.0)
	ab.hand.cast("blip")
	ab.sound("blip")
	ab.sound("blip_land", Vector3.INF, 0.8)
	show(ctx.my_id, from, p.pos, true)
	return true

## Everybody sees this, me from the inside.
func show(pid: int, from: Vector3, to: Vector3, own: bool) -> void:
	var fx = ctx.fx
	var way: Vector3 = to - from
	ab.paper.leave(from, ab.yaw_of(pid), ab.color_of(pid), float(Data.row("blip", "base").get("cutout", 0.5)))
	ab.words.say(from + Vector3.UP * 2.0, Data.text("spells.pop"), Color("fff6dc"), 0.9, 0.55, "", ab.color_of(pid))
	if fx:
		fx.confetti(from + Vector3.UP * 1.1, 14)
	var v: SpellVfx = ab.vfx
	v.whose(own)
	var mid: Vector3 = from + Vector3.UP * 1.0
	for i: int in v.count(12.0): # the air falls in where I stood ...
		var d: Vector3 = SpellVfx._ball()
		v.bit(SpellVfx.WISP, TONE, mid + d * 1.3, d * -6.5, 0.10, 0.03, 0.2, 0.0, 0.4, 3.0, Color.WHITE, 0.4)
	v.glow(mid, 1.3, TONE, 0.16, 0.7)
	v.lamp(mid, TONE, 2.0, 6.0, 0.3, 1.0)
	v.stars(mid, 0.8, TONE, 7.0, 0.1)
	v.mark(SpellVfx.Mark.FRONT, TONE, from, 1.2, 0.3)
	var l: float = way.length()
	var dir: Vector3 = way / maxf(0.01, l)
	for i: int in v.count(minf(26.0, 6.0 + l * 1.8)): # ... and a streak shows everybody where I went
		var k: float = randf()
		v.bit(SpellVfx.WISP if i % 3 else SpellVfx.STAR, TONE, from + way * k + Vector3.UP * randf_range(0.5, 1.5) + SpellVfx._ball() * 0.25, dir * randf_range(4.0, 9.0), 0.09, 0.02 if i % 3 else 0.09, randf_range(0.22, 0.42), 0.0, 2.6, 3.4 if i % 3 else 1.0, Color.WHITE, 0.4, k * 0.07)
	var foot: Vector3 = to + Vector3.UP * (0.15 if own else 0.9)
	v.mark(SpellVfx.Mark.FRONT, TONE, to, 1.5, 0.32)
	v.dust(to + Vector3.UP * 0.1, 0.8, Color("a9a2d8"), 7.0)
	v.stars(foot, 0.8, TONE, 8.0 if own else 12.0, 0.1)
	if not own:
		v.glow(foot, 1.2, TONE, 0.2, 0.7)
		v.lamp(foot, TONE, 2.0, 6.0, 0.35, 1.0)
	_ups(pid, to)

## Upgrades of that player that do something where they land.
func _ups(pid: int, to: Vector3) -> void:
	var v: SpellVfx = ab.vfx
	var ups: Array = ((ctx.row(pid).get("schools", {}) as Dictionary).get("blip", {}) as Dictionary).get("ups", [])
	if ups.has("elbows"):
		v.mark(SpellVfx.Mark.FRONT, SpellVfx.Pal8.TOON, to, 3.5, 0.35)
		v.dust(to + Vector3.UP * 0.2, 2.4, Color("d9cbb4"), 12.0)
		v.stars(to + Vector3.UP * 0.8, 1.6, SpellVfx.Pal8.TOON, 8.0)
		if ups.has("splat"):
			ab.words.say(to + Vector3.UP * 0.7, Data.text("spells.splat"), Color("ff8be0"), 0.7, 0.45)
	if ups.has("house_call"):
		for q: Dictionary in ctx.G.get("players", []):
			if q.get("down", false) and ab.feet(int(q["id"])).distance_to(to) < 3.5:
				ab.words.say(to + Vector3.UP * 2.3, Data.text("spells.house_call"), Color("9df7b0"), 0.8, 1.0)
				ab.schools["holy"].call("_blessing", ab.feet(int(q["id"])), pid == ctx.my_id, false)

func refused(why: String) -> void:
	_from = Vector3.INF
	_kept.clear()
	ab.deny("spells.no_" + why, "blip")

func _on_blip(e: Dictionary) -> void:
	var to: Vector3 = e.get("to", Vector3.ZERO)
	if not ab.mine(e):
		show(int(e.get("pid", 0)), e.get("from", to), to, false)
	elif e.get("back", false):
		_from = Vector3.INF
		show(ctx.my_id, e.get("from", to), to, true)
		ab.sound("blip")
	elif not _kept.is_empty(): # already seen, already heard
		_kept.pop_front()

func tick(_dt: float) -> void:
	if ctx.player.down or ctx.player.dead:
		_from = Vector3.INF
	if can_return():
		if _back == null:
			_back = ab.marks.take()
		ab.marks.put(_back, _from, 0.5, SpellMarks.EXIT, PINK, 1.0, ab.clock * 1.5)
	elif _back:
		ab.marks.give(_back)
		_back = null

## Decoys: the cut-out that stays, and the cow of the toon school.
func _on_summon(e: Dictionary) -> void:
	if str(e.get("a", "")) == "end":
		ab.paper.end(int(e.get("id", 0)))
		ab.schools["toon"].call("cow_end", int(e.get("id", 0)))
	elif str(e.get("what", "")) == "cutout" and not ab.schools["toon"].call("cow_stays", int(e.get("id", 0)), e["pos"], float(e.get("secs", 5.0))):
		var pid: int = int(e.get("pid", 0))
		ab.paper.leave(e["pos"], ab.yaw_of(pid), ab.color_of(pid), float(e.get("secs", 3.0)), int(e.get("id", 0)))
