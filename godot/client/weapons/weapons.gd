class_name Weapons
extends Node3D
## My weapons: trigger, reload, knife, grenades, and which gun is in the hands. What a trigger pull does lives in kinds/<kind>.gd,
## what it looks like in viewmodel.gd and knife_view.gd. Port of client/weapons.js; the messages are the same.
## Other modules read: current, ammo, ads, zoom, scoped, reloading, blocking, knife_out, move_gear, grenades, bloom.

signal fired(slot: WeaponSlot)
signal switched(id: String)

const ACTIONS: Array[String] = ["fire", "ads", "reload", "melee", "grenade", "slot1", "slot2", "slot3", "slot4", "next_weapon", "prev_weapon", "inspect"]
const CLICK := 0.19                # a click counts this long, so one a touch too early still fires
const THROW_TIME := 0.42

var ctx
var slots := WeaponSlots.new()
var hits: HitTest
var shots: Projectiles
var scraps: GunScraps
var view: Viewmodel
var knife: KnifeHand
var overlay: WeaponOverlay
var kinds: Dictionary = {}         # kind -> WeaponKind

# input
var clicked: float = 0.0
var held: bool = false
var right: bool = false

# state
var cd: float = 0.0                # until the next shot
var bloom: float = 0.0
var ads: float = 0.0               # 1 while aiming
var scoped: bool = false
var zoom: float = 0.0              # part of the normal field of view, 0 = no scope up
var reload_left: float = 0.0
var reload_total: float = 1.0
var throw_t: float = 0.0
var blip_t: float = 0.0            # a Blip just now: the blade still counts as airborne
var _scope_t: float = 0.0
var _cook: float = -1.0            # fuse of the grenade in my hand, below 0 = none
var _phase: String = ""
var _was_down: bool = false
var _adopt: bool = true
var _hands_full: Callable          # func() -> bool: something else uses both hands (rubber fists)

var current: String:
	get: return slots.active().id if slots.active() else ""
var ammo: Dictionary:
	get:
		var s: WeaponSlot = slots.active()
		return {"mag": s.mag, "reserve": s.reserve, "capacity": s.capacity, "endless": s.kind == "melee" or s.kind == "shield"} if s else {"mag": 0, "reserve": 0, "capacity": 0, "endless": false}
var reloading: bool:
	get: return reload_left > 0.0
var blocking: bool:
	get: return kind() != null and kind().blocking()
var knife_out: bool:
	get: return knife.out
var grenades: int:
	get: return slots.grenades
var move_gear: float:              # walking speed with what I carry
	get:
		if knife.out:
			return float(Data.row("combat", "melee").get("speed_with_knife", 1.08))
		return slots.active().walk if slots.active() else 1.0

func setup(ctx_) -> void:
	ctx = ctx_
	ctx.weapons = self
	hits = HitTest.new(ctx)
	scraps = _add(GunScraps.new()) as GunScraps
	scraps.setup(ctx)
	shots = _add(Projectiles.new()) as Projectiles
	shots.setup(ctx, hits, scraps)
	overlay = WeaponOverlay.new()
	add_child(overlay)
	overlay.setup(ctx)
	view = Viewmodel.new()
	ctx.camera.add_child(view)
	view.setup(self)
	knife = KnifeHand.new()
	knife.setup(self)
	_load_kinds()
	slots.reset()
	slots.switched.connect(_on_switched)
	ctx.on("g", func(_e: Dictionary) -> void: sync())
	ctx.on("ammo", _on_ammo)
	ctx.on("boon", _on_boon)
	ctx.on("landed", _on_landed)
	ctx.on("respawn", _on_respawn)
	ctx.on("zhit", _on_zhit)
	ctx.on("zspawn", _watch_boss)
	ctx.on("zgone", _forget_boss)
	ctx.on("zkilled", _forget_boss)
	ctx.on("fire", render_remote_fire)
	ctx.on("nade", _on_nade)
	ctx.on("blip", _on_blip)
	ctx.on("cast", func(e: Dictionary) -> void: if str(e.get("school", "")) == "blip": _on_blip(e))
	sync()

func _add(n: Node3D) -> Node3D:
	n.top_level = true
	add_child(n)
	return n

func _exit_tree() -> void:
	if is_instance_valid(view):
		view.queue_free()
	if knife and is_instance_valid(knife.view):
		knife.view.queue_free()

func _load_kinds() -> void:
	for row: Dictionary in Data.t("weapons").values():
		var k: String = str(row.get("kind", "hitscan"))
		if kinds.has(k):
			continue
		var path: String = "res://client/weapons/kinds/%s.gd" % k
		var one: WeaponKind = (load(path) as GDScript).new() if ResourceLoader.exists(path) else WeaponKind.new()
		one.setup(self)
		kinds[k] = one

func kind() -> WeaponKind:
	var s: WeaponSlot = slots.active()
	return kinds.get(s.kind) if s else null

## Rubber fists and the like: while the callable says true, guns stay down.
func set_hands_full(fn: Callable) -> void:
	_hands_full = fn

func other_hands_busy() -> bool:
	return _hands_full.is_valid() and bool(_hands_full.call())

func can_channel() -> bool:
	return not other_hands_busy() and not reloading and _cook < 0.0 and throw_t <= 0.0 and knife.slash <= 0.0

func hands_full() -> bool:
	return other_hands_busy() or (ctx.abilities != null and ctx.abilities.input.arms_full())

# ---- shared helpers for kinds ----
func eye() -> Vector3:
	return ctx.camera.global_position

func aim() -> Vector3:
	return -ctx.camera.global_basis.z.normalized()

func sound(name: String, opts: Dictionary = {}) -> void:
	ctx.sound(name, opts)

## Small mechanical noises of an animation, only the ones the sound table knows.
func gun_sound(cue: String) -> void:
	if Data.t("sounds").has("gun_" + cue):
		ctx.sound("gun_" + cue, {"vol": 0.6, "rate": randf_range(0.94, 1.06)})

## Calls an effect when the effects module knows it.
func fx(name: String, args: Array) -> void:
	if ctx.fx and ctx.fx.has_method(name):
		ctx.fx.callv(name, args)

func hitmarker(head: bool, kill: bool = false) -> void:
	if ctx.hud and ctx.hud.has_method("hitmarker"):
		ctx.hud.hitmarker(head, kill)

func kick(amount: float, sideways: float = INF) -> void:
	ctx.player.kick(amount, sideways)

func shake(amount: float) -> void:
	ctx.player.shake(amount)

func move_player(to: Vector3, vel: Vector3) -> void:
	ctx.player.pos = to
	if ctx.player.get("mover"):
		ctx.player.mover.launch(vel)
	else:
		ctx.player.vel = vel

func wall_normal(o: Vector3, d: Vector3, reach: float) -> Vector3:
	var h: Dictionary = ctx.grid.ray_hit(o, d, reach) if ctx.grid else {}
	return h.get("normal", -d)

## A point near the hand that is not inside a wall. offset in camera space.
func hand_point(offset: Vector3) -> Vector3:
	var o: Vector3 = eye()
	var way: Vector3 = ctx.camera.global_basis.orthonormalized() * offset
	var length: float = way.length()
	way /= length
	return o + way * maxf(0.0, hits.wall(o, way, length) - 0.05)

func ducks_on(o: Vector3, d: Vector3, dist: float, out: Dictionary) -> void:
	if ctx.grid == null:
		return
	var quest: Variant = ctx.grid.get("quest")
	for duck: Dictionary in ((quest as Dictionary).get("ducks", []) if quest is Dictionary else []):
		if duck.get("pos") is Vector3 and not (ctx.G.get("ducks", []) as Array).has(duck["id"]) and HitTest.sphere(duck["pos"] - o, d, 0.35) < dist:
			out[duck["id"]] = true

## How far a shot may stray right now (tangent). The crosshair shows this.
func spread_now() -> float:
	var s: WeaponSlot = slots.active()
	if s == null or knife.out:
		return 0.01
	var hurry: float = 1.0
	if ctx.player.sprint and s.sprint_fire:
		hurry = float(Data.t("gun_feel")["sprint_spread"])
	return (s.hip if s.hip > 0.0 and not scoped else s.spread * (0.5 if ads > 0.5 else 1.0)) * (1.0 + bloom) * hurry

func wants_shot(s: WeaponSlot) -> bool:
	return cd <= 0.0 and (clicked > 0.0 or (held and s.auto))

func dry_click() -> void:
	sound("empty")
	view.dry()
	clicked = 0.0
	cd = 0.28

## Everything that follows a shot: cost, spread, recoil, flash, shell.
func after_shot(s: WeaponSlot) -> void:
	s.shots += 1
	clicked = 0.0
	cd += s.gap
	bloom = minf(0.9, bloom + 0.19)
	var strength: float = s.recoil * (0.75 if ads > 0.5 else 1.0)
	var feel: Dictionary = view.feel
	kick(strength * float(feel.get("cam", 1.0)))
	shake(0.115 * strength * float(feel.get("shake", 1.0)))
	if ctx.player.get("rig"):
		ctx.player.rig.fov += float(feel.get("fov", 0.0)) * (0.5 if ads > 0.5 else 1.0) * clampf(float(Settings.value("shake")), 0.0, 1.0)
	view.shoot(s, strength)
	sound(str(s.def.get("sfx", s.id)), {"rate": (1.13 if s.pap else 1.0) * randf_range(0.97, 1.03)})
	Controls.buzz(0.46, 0.05)
	fired.emit(s)

# ---- state from the server ----
func _down() -> bool:
	return bool(ctx.me.get("down", false)) or ctx.player.down

func sync() -> void:
	var now: String = str(ctx.G.get("phase", ""))
	if _phase != now:
		_phase = now
		_start_over()
	if ctx.me.is_empty():
		return
	if slots.sync(ctx.me, _down()):
		_stop_reload()
	if _adopt:
		_adopt = false
		if ctx.me.get("kout", false) and not _down():
			knife.adopt() # reconnected with the knife out
	knife.set_model(str(ctx.me.get("knife", "bowie")))

func _start_over() -> void:
	_release()
	slots.reset()
	_stop_reload()
	throw_t = 0.0
	cd = 0.0
	_cook = -1.0
	_adopt = true
	knife.reset()
	shots.clear()
	for k: String in kinds:
		(kinds[k] as WeaponKind).reset()

func _on_switched() -> void:
	_stop_reload()
	clicked = 0.0
	bloom = 0.0
	cd = 0.17
	knife.put_away()
	switched.emit(current)

func select(i: int, send: bool = false) -> void:
	if _down() and i != slots.hand_index():
		return
	if slots.select(i) and send:
		ctx.send({"t": "cur", "i": i})

func _on_ammo(e: Dictionary) -> void:
	if int(e.get("pid", -1)) != ctx.my_id:
		return
	slots.on_ammo(e.get("slot", "all"))
	if slots.active() and slots.active().full():
		_stop_reload()

## A mod or glow-up hands me bullets. pay = out of my own pouch.
func _on_boon(e: Dictionary) -> void:
	if str(e.get("what", "")) != "ammo" or int(e.get("pid", -1)) != ctx.my_id:
		return
	for s: WeaponSlot in slots.list:
		if s.id == str(e.get("w", s.id)) and not s.kind in ["melee", "shield", "cards"]:
			s.gain(int(e.get("n", 0)) + roundi(float(e.get("frac", 0.0)) * s.capacity), bool(e.get("pay", false)))
			if s == slots.active() and s.full() and reloading:
				_stop_reload()
			return

func _on_landed(e: Dictionary) -> void:
	if float(e.get("height", 0.0)) >= 1.0:
		ctx.send({"t": "did", "k": "land", "n": float(e["height"])})

## Falling onto somebody small is told to the sim once per fall. Zombies are not solid, so this is the whole test.
var _stomped: bool = false
func _stomp_watch() -> void:
	var p: Node = ctx.player
	if p == null or not ctx.stats.hooks.has("stomp"):
		return
	var v: float = p.vel.y
	if v > -2.0:
		_stomped = false
		return
	if _stomped:
		return
	var id: int = under_feet(ctx.zombies, p.pos)
	if id >= 0:
		_stomped = true
		ctx.send({"t": "did", "k": "stomp", "id": id})

## The small zombie whose upper part these feet are in, or -1.
static func under_feet(zombies: Dictionary, feet: Vector3) -> int:
	for z: ZView in zombies.values():
		var up: float = feet.y - z.pos.y
		if up < z.height * 0.4 or up > z.height + 0.3 or Vector2(z.pos.x - feet.x, z.pos.z - feet.z).length() > z.radius + 0.55:
			continue
		if not bool(Data.row("zombies", z.type).get("heavy", false)):
			return z.id
	return -1

func _on_respawn(e: Dictionary) -> void:
	if int(e.get("pid", -1)) == ctx.my_id:
		knife.put_away()
		slots.reset()
		sync()

func _on_zhit(e: Dictionary) -> void: # rockets and flames learn from the server that they hit
	if int(e.get("by", -1)) == ctx.my_id and slots.active() and slots.active().kind in ["projectile", "flame"]:
		hitmarker(false)

func _on_blip(e: Dictionary) -> void:
	if int(e.get("pid", -1)) == ctx.my_id:
		blip_t = 0.52

# ---- others shoot ----
func render_remote_fire(e: Dictionary) -> void:
	var id: String = str(e.get("w", ""))
	var def: Dictionary = Guns.def(id)
	if int(e.get("pid", -1)) == ctx.my_id or def.is_empty() or not e.get("o") is Vector3:
		return
	var o: Vector3 = e["o"]
	fx("muzzle", [o])
	for d: Vector3 in e.get("d", []):
		if str(def.get("kind", "")) == "projectile":
			var z: ZView = hits.pick(o, d, float(def["range"]), 0.93) if def.get("seek", false) else null
			shots.launch(id, o, d, false, z.id if z else -1)
		else:
			fx("tracer", [o, o + d * hits.wall(o, d, float(def["range"])), WeaponShooter.tracer_color(id, bool(e.get("pap", false)), str(e.get("el", "")))])

func _on_nade(e: Dictionary) -> void:
	if int(e.get("pid", -1)) == ctx.my_id or not e.get("o") is Vector3:
		return
	var id: String = str(e.get("w", "grenade"))
	var s: Projectiles.Shot = shots.launch(id if Guns.def(id).has("toss") else "grenade", e["o"], (e["d"] as Vector3).normalized(), false)
	if e.has("fuse"):
		s.life = float(e["fuse"])

# ---- reload ----
func start_reload() -> void:
	var s: WeaponSlot = slots.active()
	if s == null or knife.out or hands_full() or reload_left > 0.0 or knife.slash > 0.0 or throw_t > 0.0:
		return
	if s.kind == "shield":
		kind().reload(s)
		return
	if not kind().reloads() or s.reserve <= 0 or s.full():
		return
	if kind().reload(s):
		return
	var secs: float = s.reload_time * (ctx.ground.reload_at(ctx.player.pos) if ctx.ground else 1.0) # some holy ground makes hands quick
	begin_reload(secs)
	var haste: float = float(s.def.get("reload", 1.0)) / secs
	sound("cardShuffle" if s.kind == "cards" else "reload", {"rate": clampf(haste, 0.7, 1.6)})

func begin_reload(secs: float) -> void:
	reload_total = secs
	reload_left = secs
	view.start_reload()

func _stop_reload() -> void:
	reload_left = 0.0

## 0..1 while reloading, 0 when not.
func reload_k() -> float:
	return clampf(1.0 - reload_left / reload_total, 0.0001, 1.0) if reload_left > 0.0 else 0.0

# ---- grenades: tap to throw, hold to let the fuse burn ----
func _pull_pin() -> void:
	if _cook >= 0.0:
		return
	_cook = float(Data.row("combat", "grenade")["fuse"])
	_stop_reload()
	view.hold_grenade()
	sound("pin")

func _throw_grenade() -> void:
	var fuse: float = _cook
	_cook = -1.0
	if not ctx.me.get("unlimited", false):
		slots.grenades -= 1
	throw_t = THROW_TIME
	var o: Vector3 = hand_point(Vector3(0.18, -0.17, -0.28))
	var d: Vector3 = (aim() + Vector3(0.0, 0.19, 0.0)).normalized()
	ctx.send({"t": "nade", "o": o, "d": d, "fuse": fuse})
	shots.launch("grenade", o, d, true).life = fuse
	view.throw_grenade()
	sound("throw")

func _cook_on(dt: float) -> void:
	if _cook < 0.0:
		return
	_cook -= dt
	if _cook <= 0.0: # held too long
		_cook = 0.0
		_throw_grenade()

# ---- input ----
func enabled() -> bool:
	var p = ctx.player
	return not ctx.me.is_empty() and ctx.playing() and not ctx.me.get("dead", false) and not p.dead and not p.seated and not p.dancing and p.locked() and not ctx.menu_open()

func _release() -> void:
	held = false
	right = false
	ads = 0.0
	clicked = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release()

func _unhandled_input(event: InputEvent) -> void:
	if ctx == null or event.is_echo() or event is InputEventMouseMotion:
		return
	for a: String in ACTIONS:
		if event.is_action_pressed(a):
			press(a)
		elif event.is_action_released(a):
			release(a)

func release(action: String) -> void:
	match action:
		"fire": held = false
		"ads": right = false
		"grenade":
			if _cook >= 0.0:
				_throw_grenade()

## The one entrance for keys, scenarios and bots.
func press(action: String) -> void:
	if action == "grenade" and slots.grenades <= 0 and not ctx.me.get("unlimited", false):
		return
	if action in ["slot1", "slot2", "slot3", "slot4", "next_weapon", "prev_weapon", "melee", "grenade", "reload"] and ctx.abilities is SpellCasting:
		ctx.abilities.input.interrupt_channel()
	if not enabled() or (action in ["fire", "ads"] and ctx.abilities != null and ctx.abilities.input.arms_full()): # rubber fists do punch with these two
		return
	match action:
		"fire":
			knife.stop_inspect()
			view.stop_inspect()
			held = true
			clicked = CLICK
		"ads":
			knife.stop_inspect()
			view.stop_inspect()
			right = true
			knife.heavy_click = CLICK
		"reload":
			knife.stop_inspect()
			view.stop_inspect()
			start_reload()
	if hands_full() and action in ["next_weapon", "prev_weapon"]:
		ctx.emit("stow_hands")
		return
	if action == "next_weapon" or action == "prev_weapon":
		if knife.out:
			knife.put_away()
		elif not _down() and slots.list.size() > 1:
			select(posmod(slots.index + (1 if action == "next_weapon" else -1), slots.list.size()), true)
		return
	if _down() or knife.slash > 0.0 or throw_t > 0.0 or _cook >= 0.0 or hands_full():
		return
	match action:
		"slot1", "slot2", "slot3":
			var i: int = int(action.right(1)) - 1
			if i < slots.list.size():
				knife.put_away()
				select(i, true)
		"slot4": knife.take_out()
		"inspect":
			if knife.out:
				knife.show_off()
			elif reload_left <= 0.0:
				view.inspect()
		"melee":
			view.stop_inspect()
			knife.quick_slash()
		"grenade":
			_pull_pin()

# ---- every frame ----
func _process(dt: float) -> void:
	if ctx != null:
		update(minf(dt, 0.05))

func update(dt: float) -> void:
	if _phase != str(ctx.G.get("phase", "")):
		sync()
	if ctx.me.get("unlimited", false) and slots.active() != null:
		slots.active().fill()
		_stop_reload()
	_stomp_watch()
	var is_down: bool = _down()
	if is_down:
		select(slots.hand_index())
	elif _was_down:
		select(int(ctx.me.get("cur", 0)))
	_was_down = is_down
	if is_down:
		knife.put_away()
		_cook = -1.0
	var s: WeaponSlot = slots.active()
	var ok: bool = enabled() and s != null
	if not ok:
		_release()
		knife.stop_inspect()
	_timers(dt, s)
	var p = ctx.player
	var visible_now: bool = s != null and ctx.playing() and not p.seated and not p.dancing and not p.dead and not ctx.me.get("dead", false)
	var busy: bool = reload_left > 0.0 or knife.slash > 0.0 or throw_t > 0.0 or _cook >= 0.0
	var full: bool = hands_full()
	ads = 1.0 if ok and not knife.out and not full and not busy and right and kind().uses_ads() else 0.0
	_scope_t = _scope_t + dt if ads > 0.0 and visible_now and s.def.has("zoom") else 0.0
	scoped = _scope_t > 0.13
	zoom = float(s.def.get("zoom", 0.0)) if scoped else 0.0
	view.update(dt, s, visible_now and not scoped and not knife.out and not knife.covers_gun() and not full)
	knife.update(dt, visible_now, ok)
	for k: String in kinds:
		var one: WeaponKind = kinds[k]
		if ok and not knife.out and not full and not busy and one == kind():
			one.frame(dt, s)
		else:
			one.idle()
		one.tick(dt)
	_cook_on(dt)
	clicked = maxf(0.0, clicked - dt)
	shots.update(dt)
	scraps.update(dt)
	_weak_spots()
	overlay.update(dt, scoped, ads > 0.5 and not scoped and float(view.feel.get("aim_drop", 0.0)) > 0.0)

func _timers(dt: float, s: WeaponSlot) -> void:
	throw_t = maxf(0.0, throw_t - dt)
	blip_t = maxf(0.0, blip_t - dt)
	cd = cd - dt if cd > 0.0 else 0.0
	bloom = maxf(0.0, bloom - dt * 1.3)
	if reload_left > 0.0 and s:
		reload_left = maxf(0.0, reload_left - dt)
		if reload_left == 0.0:
			ctx.send({"t": "did", "k": "reload", "w": s.id, "n": s.capacity - s.mag, "empty": s.mag <= 0})
			s.load_mag()
			view.end_reload()

# ---- the glowing ring on a boss's head ----
var _spots: Array[Node3D] = []

var _bosses: Array[ZView] = []

func _watch_boss(e: Dictionary) -> void:
	var z: ZView = e.z
	if z.type == "boss" or z.type == "llama":
		_bosses.append(z)

func _forget_boss(e: Dictionary) -> void:
	_bosses.erase(e.z)

func _weak_spots() -> void:
	var n: int = 0
	var boss: Variant = ctx.G.get("boss")
	for z: ZView in _bosses:
		if z.type == "boss" and boss is Dictionary and (boss.get("inv", false) or int(boss.get("stage", 1)) == 2):
			continue # rising, shielded or on all fours: it would float above him
		if n >= _spots.size():
			_spots.append(ProjectileModels.weak_spot())
			_add(_spots[-1])
		var spot: Node3D = _spots[n]
		spot.visible = true
		spot.global_transform = Transform3D(Basis(Vector3.UP, z.yaw).scaled(Vector3.ONE * z.radius / 2.2 * (1.0 + 0.08 * sin(float(ctx.time) * 9.0))), z.pos + Vector3(sin(z.yaw) * z.radius * 0.44, z.height * 0.9, cos(z.yaw) * z.radius * 0.44))
		n += 1
	for i: int in range(n, _spots.size()):
		_spots[i].visible = false
