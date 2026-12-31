extends RefCounted
## One pretend person at the sim's front door: has eyes, a hand, legs and a wallet, and sends exactly the messages a client sends.
## Guns, ammo and reloading here; legs in bal_legs.gd, spells in bal_magic.gd, shopping in bal_purse.gd.
## Keeps its own ammo and mana, as the client does. Skill numbers: SKILLS. Same seed, same game.

## err: how far off the crosshair is (radians), head: share of hits on the head at close range, react: seconds until it shoots at somebody new,
## click: shots a second with guns that are not automatic, busy: share of the time it really shoots when it could,
## plan: seconds between two looks round while running, see: seconds of running it thinks ahead, flee / rest: seconds to contact when it runs / stops running,
## ears: chance per 0.15 s to notice somebody behind me, slip: share of the plans on the run that go wrong (runs into a corner, looks the wrong way)
## panic: share of the times it does the right emergency thing, save: does it think about what to buy, wait: seconds it lets the last zombie live to go shopping
const SKILLS := {
	"new": {"err": 0.055, "head": 0.10, "react": 0.50, "click": 4.0, "busy": 0.62, "plan": 0.60, "see": 1.8, "flee": 0.55, "rest": 1.2, "panic": 0.35, "wait": 0.0, "cast": 0.45, "smart": 0.3, "ears": 0.05, "slip": 0.09},
	"average": {"err": 0.040, "head": 0.18, "react": 0.35, "click": 5.0, "busy": 0.75, "plan": 0.40, "see": 2.8, "flee": 0.75, "rest": 1.6, "panic": 0.6, "wait": 15.0, "cast": 0.7, "smart": 0.6, "ears": 0.10, "slip": 0.05},
	"good": {"err": 0.026, "head": 0.34, "react": 0.22, "click": 6.5, "busy": 0.88, "plan": 0.25, "see": 4.0, "flee": 0.95, "rest": 2.0, "panic": 0.9, "wait": 35.0, "cast": 0.9, "smart": 0.9, "ears": 0.22, "slip": 0.02},
}
const RANGE := {"shotgun": 14.0, "inlaws": 11.0, "violet": 11.0, "gust": 13.0}   # closer than the table, where the gun is any good

const Legs := preload("res://tests/balance/bal_legs.gd")
const Magic := preload("res://tests/balance/bal_magic.gd")
const Purse := preload("res://tests/balance/bal_purse.gd")

class Threat:
	var z: Zom
	var pos: Vector3
	var v: float             # m/s it comes at
	var d: float             # metres from me
	var seen: bool           # I could shoot it

var sim: Sim
var p: SimPlayer
var rng := RandomNumberGenerator.new()
var skill: Dictionary
var skill_id: String
var team: Dictionary         # shared by all bots of the game: {bots, ways, meter}
var legs: Legs
var magic: Magic
var purse: Purse

var threats: Array[Threat] = []     # nearest first, within 30 m
var look_t: float = 0.0
var ttc: float = 99.0        # seconds until the first of them can hit me
var fast: float = 99.0       # the same for those I cannot outrun: no use running from a dog
var near5: int = 0
var known: Dictionary = {}   # zombie id -> until when I remember where it is
var foe: Zom
var foe_t: float = 0.0       # shoots at it from this time on
var ammo: Dictionary = {}    # gun id -> {mag, reserve}
var shot_t: float = 0.0
var reload_t: float = 0.0    # hands are busy until
var reloading: String = ""
var knife_t: float = 0.0
var idle_t: float = 0.0      # does not feel like shooting until
var air: Array = []          # what is flying: [time, message, zombie or null, spread]
var lid_n: int = 0
var held_fire: bool = false  # leaves the last one alive to go shopping
var hold_from: float = -1.0
var stats: Dictionary = {"shots": 0, "reloads": 0, "dry": 0.0, "low": 0}
var plain: bool = false      # shooting range: does not walk, does not shop

func _init(s: Sim, player: SimPlayer, level: String, seed_: int, team_: Dictionary) -> void:
	sim = s
	p = player
	skill_id = level
	skill = SKILLS[level]
	rng.seed = seed_ * 7919 + player.id * 104729
	team = team_
	legs = Legs.new(self)
	magic = Magic.new(self)
	purse = Purse.new(self)

func eye() -> Vector3:
	return p.pos + Vector3.UP * 1.6

func chance(share: float) -> bool:
	return rng.randf() < share

func say(m: Dictionary) -> void:
	sim.message(p, m)

# ---- what the server tells me ----
func heard(k: String, m: Dictionary) -> void:
	match k:
		"ammo":
			for i: int in p.weapons.size():
				if not m.get("slot") is int or int(m["slot"]) == i:
					_fill(p.weapons[i])
		"boon":
			_boon(m)
		"tp":
			legs.stop()
		"nocast":
			magic.refused(m)
		"cd":
			magic.ready[m["spell"]] = sim.now + float(m["secs"])
		"glow":
			purse.cards(m)
		"llama":
			_dodge(m)
		"dmg":
			if m["pid"] == p.id: # now I know
				for z: Zom in sim.near(p.pos, 4.0):
					known[z.id] = sim.now + 3.0
		"bench":
			purse.bench(m)

## Its attacks are announced: step aside, get out of the ring, keep moving.
func _dodge(m: Dictionary) -> void:
	var z: Zom = sim.zombies.get(m["id"])
	if z == null or not p.alive() or not chance(float(skill["panic"]) * 1.05):
		return
	var from: Vector3 = p.pos - z.pos
	from.y = 0.0
	var wait: float = float(skill["react"]) * rng.randf_range(0.7, 1.3)
	match str(m["a"]):
		"charge":
			var way: Vector3 = (m["pos"] as Vector3) - z.pos
			way.y = 0.0
			way = way.normalized()
			var side := Vector3(way.z, 0.0, -way.x)
			var off: float = from.dot(side)
			if from.dot(way) > 0.0 and absf(off) < 3.5:
				legs.dodge(side * (1.0 if off >= 0.0 else -1.0), wait, 0.7)
		"stomp":
			if from.length() < 7.5:
				legs.dodge(from.normalized(), wait, 0.75)
		"spit":
			if from.length() < 28.0:
				legs.dodge(Vector3(from.z, 0.0, -from.x).normalized() * (1.0 if chance(0.5) else -1.0), wait, 1.0)

func mag_of(w: Dictionary) -> int:
	return maxi(1, roundi(Guns.mag(w) * _own(w, "mag_size", 1.0)))

func reserve_of(w: Dictionary) -> int:
	return roundi(Guns.reserve(w) * _own(w, "reserve", 1.0))

func _own(w: Dictionary, stat: String, base: float) -> float:
	return sim.module("combat").stat(p, w, stat, base, Guns.tags(w))

func _fill(w: Dictionary) -> void:
	ammo[w["id"]] = {"mag": mag_of(w), "reserve": reserve_of(w)}
	if reloading == w["id"]:
		reloading = ""

func bag(w: Dictionary) -> Dictionary:
	if not ammo.has(w["id"]):
		_fill(w)
	return ammo[w["id"]]

func _boon(m: Dictionary) -> void:
	var what: String = m["what"]
	if what == "mana":
		magic.mana = clampf(magic.mana + float(m["n"]), 0.0, AbilityRules.mana_max(p.stats))
	elif what == "cooldown:blip" or what == "cooldown:spells":
		magic.sooner(what.get_slice(":", 1), m)
	elif what == "ammo":
		for w: Dictionary in p.weapons:
			if w["id"] != m["w"] or Guns.def(w["id"])["kind"] in ["melee", "shield", "cards"]:
				continue
			var b: Dictionary = bag(w)
			var most: int = mag_of(w)
			var n: int = int(m.get("n", 0)) + roundi(float(m.get("frac", 0.0)) * most)
			if m["to"] == "reserve":
				b["reserve"] = mini(reserve_of(w), int(b["reserve"]) + n)
				continue
			n = mini(n, maxi(0, most - int(b["mag"])))
			if m.get("pay", false):
				n = mini(n, int(b["reserve"]))
				b["reserve"] = int(b["reserve"]) - n
			if Guns.def(reloading).has("ray"):
				say({"t": "did", "k": "reload", "w": reloading, "n": n, "empty": int(b.mag) == 0})
			b["mag"] = int(b["mag"]) + n
			if reloading == w["id"] and int(b["mag"]) >= most:
				reloading = ""
				reload_t = sim.now

func _hold_main() -> void:
	purse._hold(purse.main)

# ---- every tick ----
func tick(dt: float) -> void:
	if p.dead:
		return
	magic.tick(dt)
	_fly()
	_look()
	_finish_reload()
	if p.down:
		_fight()
		return
	purse.tick()
	if not plain:
		legs.tick(dt)
	if magic.busy_t <= sim.now:
		_fight()
		magic.think()
	_send()

func _send() -> void:
	say({"t": "i", "pos": p.pos, "yaw": p.yaw, "pitch": p.pitch, "f": legs.flags, "mana": magic.mana})

func round_start() -> void:
	known.clear()
	hold_from = -1.0
	held_fire = false

## Who is around. Everybody within 30 m every 0.15 s, in between only the distances.
func _look() -> void:
	if sim.now >= look_t:
		look_t = sim.now + 0.15
		threats.clear()
		var me: Vector3 = p.pos
		var first: Array[Threat] = []
		var view := Vector2(-sin(p.yaw), -cos(p.yaw))
		if legs.sprinting:
			view = Vector2(legs.heading.x, legs.heading.z)
		var ears: float = float(skill["ears"])
		for z: Zom in sim.zombies.values():
			var dy: float = absf(z.pos.y - me.y)
			var d: float = Vector2(z.pos.x - me.x, z.pos.z - me.z).length()
			if d > 34.0 or not sim.module("portal").can_target(p, z):
				continue
			if d > 1.8: # nobody has eyes in the back of the head
				var ahead: bool = view.x * (z.pos.x - me.x) + view.y * (z.pos.z - me.z) > d * 0.45
				if ahead or z.big or rng.randf() < ears * (1.6 if d < 6.0 else 0.7):
					known[z.id] = sim.now + 3.0
				elif float(known.get(z.id, 0.0)) < sim.now:
					continue
			var t := Threat.new()
			t.z = z
			t.pos = z.pos
			t.d = d + dy
			t.v = 0.0 if z.outside() or z.held else z.speed * z.slow if z.stun_t < sim.now else 0.3
			if z.state == E.ZS.SPAWN:
				t.v = 0.5
			first.append(t)
		first.sort_custom(func(a: Threat, b: Threat) -> bool: return a.d < b.d)
		var from: Vector3 = eye()
		var n: int = 0
		for t: Threat in first:
			if n < 14 and t.z.state != E.ZS.SPAWN and t.d < 34.0: # nobody looks at a hundred at once
				n += 1
				t.seen = sim.sees(from, t.z)
			threats.append(t)
	ttc = 99.0
	fast = 99.0
	near5 = 0
	var mine: float = p.stats.value("move_speed", 8.0) * 0.75
	for t: Threat in threats:
		if t.z.gone or t.z.outside():
			continue
		t.pos = t.z.pos
		t.d = Vector2(t.pos.x - p.pos.x, t.pos.z - p.pos.z).length() + absf(t.pos.y - p.pos.y) * 1.3
		near5 += int(t.d < 5.0)
		if t.v > 0.4 and not t.z.tiny:
			var secs: float = maxf(0.0, t.d - 1.6 - t.z.radius) / t.v
			if t.v > mine:
				fast = minf(fast, secs)
			else:
				ttc = minf(ttc, secs)

# ---- guns ----
func gun_kind(w: Dictionary) -> String:
	return str(Guns.def(w["id"]).get("kind", ""))

func has_ammo(w: Dictionary) -> bool:
	if gun_kind(w) in ["melee", "shield"]:
		return true
	if gun_kind(w) == "cards":
		return int(w.get("n", 1)) > 0
	var b: Dictionary = bag(w)
	return int(b["mag"]) + int(b["reserve"]) > 0

## The gun I like best among those with bullets. purse.main = the one I invest in.
func _choose_gun() -> void:
	if p.down:
		var h: int = Rules.hand_slot(p.weapons)
		if h != p.cur:
			say({"t": "cur", "i": h})
		return
	var best: int = -1
	var score: float = -1.0
	for i: int in p.weapons.size():
		var w: Dictionary = p.weapons[i]
		if not has_ammo(w):
			continue
		var s: float = purse.worth(w)
		if w["id"] == purse.main:
			s += 1000.0
		if s > score:
			score = s
			best = i
	if best >= 0 and best != p.cur and purse.keep_t < sim.now:
		say({"t": "cur", "i": best})
		reloading = ""
		shot_t = maxf(shot_t, sim.now + 0.35)
		reload_t = sim.now

func _fight() -> void:
	_choose_gun()
	var w: Dictionary = p.weapon()
	if w.is_empty():
		return
	_pick_foe(w)
	_last_one()
	if p.stats.ask("melee_rate", 1.0) > 0.0:
		_stab()
	if held_fire:
		return
	if legs.sprinting: # you cannot sprint backwards: only what is in front of me gets shot
		if foe == null or legs.heading.dot((foe.pos - p.pos).normalized()) < 0.5:
			return
	_grenade()
	if foe == null:
		_top_up(w)
		return
	if sim.now < foe_t or sim.now < shot_t or sim.now < reload_t or sim.now < idle_t:
		return
	_aim_at(foe.chest())
	_shoot(w)

func _aim_at(at: Vector3) -> void:
	var to: Vector3 = at - eye()
	p.yaw = atan2(-to.x, -to.z)
	p.pitch = atan2(to.y, Vector2(to.x, to.z).length())

func _reach(w: Dictionary) -> float:
	return float(RANGE.get(w["id"], minf(32.0, float(Guns.def(w["id"]).get("range", 30.0)))))

func _pick_foe(w: Dictionary) -> void:
	var reach: float = _reach(w)
	if foe != null and (foe.gone or foe.pos.distance_to(p.pos) > reach + 2.0):
		foe = null
	if foe != null and sim.ticks % 6 != p.id % 6:
		return
	var best: Threat = null
	var score: float = INF
	for t: Threat in threats:
		if not t.seen or t.z.gone or t.d > reach or t.z.state == E.ZS.SPAWN:
			continue
		var s: float = t.d + (4.0 if t.z.outside() else 0.0) + (6.0 if t.z.tiny else 0.0) - (3.0 if t.z == foe else 0.0)
		if t.z.heavy and t.d > 6.0 and threats.size() > 3:
			s += 5.0 # small ones first, they are what gets you
		if s < score:
			score = s
			best = t
	var now_foe: Zom = best.z if best != null else null
	if now_foe != foe:
		foe = now_foe
		foe_t = sim.now + float(skill["react"]) * rng.randf_range(0.5, 1.3) * (0.5 if sim.now - shot_t < 0.5 else 1.0)

## Good players let the last zombie live while there is something to buy.
func _last_one() -> void:
	held_fire = false
	if plain or float(skill["wait"]) <= 0.0 or sim.zombies.size() != 1 or int(sim.G.get("left", 0)) > 1 or int(sim.G["round"]) < 3:
		return
	if (sim.zombies.values()[0] as Zom).big:
		return
	var some: bool = false
	for b: RefCounted in team["bots"]:
		some = some or (b.purse.going() and not b.p.dead)
	if some:
		if hold_from < 0.0:
			hold_from = sim.now
		held_fire = sim.now - hold_from < float(skill["wait"])
		if held_fire:
			team["meter"].held += sim.dt

func _stab() -> void:
	if sim.now < knife_t or threats.is_empty() or p.down:
		return
	var k: Dictionary = Data.row("knives", p.knife)
	var reach: float = p.stats.ask("melee_range", float(k["range"]))
	var ids: Array = []
	for t: Threat in threats:
		if t.d < reach + t.z.radius and not t.z.gone and not t.z.outside() and t.z.state != E.ZS.SPAWN and ids.size() < int(k.get("most", 3)):
			ids.append(t.z.id)
	if ids.is_empty():
		return
	var rh: float = Hooks.rh(sim)
	var hurts: float = maxf(p.stats.value("damage", maxf(float(k["dmg"]), float(k.get("k", 0.0)) * rh), PackedStringArray(["melee", "knife"])), p.stats.ask("knife_floor", 0.0) * rh)
	if not purse.stabs and hurts < rh * 0.45 and sim.now > reload_t and has_ammo(p.weapon()):
		return # not worth it any more
	knife_t = sim.now + float(k["cooldown"]) / p.stats.ask("melee_rate", 1.0) * rng.randf_range(1.05, 1.3)
	shot_t = maxf(shot_t, sim.now + 0.25)
	say({"t": "melee", "ids": ids})

func _grenade() -> void:
	if int(p.mem.get("grenades", 0)) <= 0 or threats.size() < 5 or foe == null or not chance(0.02 * float(skill["busy"])) or p.down:
		return
	var at: Vector3 = magic.crowd(4.5, 7.0, 22.0)
	if not at.is_finite() or magic.crowd_n < 4:
		return
	shot_t = sim.now + 0.5
	say({"t": "nade", "o": eye(), "d": Vector3.FORWARD})
	air.append([sim.now + 1.2, {"t": "boom", "w": "grenade"}, null, at + Vector3(rng.randfn(0, 1.2), 0.2, rng.randfn(0, 1.2))])
	stats["nades"] = int(stats.get("nades", 0)) + 1

## Rockets, bolts and grenades arrive later.
func _fly() -> void:
	var i: int = air.size() - 1
	while i >= 0:
		var a: Array = air[i]
		if sim.now >= a[0]:
			air.remove_at(i)
			var m: Dictionary = a[1]
			var at: Vector3 = a[3]
			if a[2] is Zom and not (a[2] as Zom).gone:
				at = (a[2] as Zom).chest() + at
			elif a[2] is Zom:
				at = a[4]
			m["pos"] = at
			say(m)
		i -= 1

func _top_up(w: Dictionary) -> void:
	if gun_kind(w) in ["melee", "shield", "cards"] or sim.now < reload_t:
		return
	var b: Dictionary = bag(w)
	if int(b["mag"]) < mag_of(w) * 0.6 and int(b["reserve"]) > 0:
		_reload(w)

func _reload(w: Dictionary) -> void:
	var b: Dictionary = bag(w)
	if reloading != "" or int(b["reserve"]) <= 0:
		return
	var d: Dictionary = Guns.def(w["id"])
	var secs: float = _own(w, "reload_time", float(d["reload"])) * magic.on_patch("reload")
	stats["reloads"] = int(stats["reloads"]) + 1
	if not d.has("ray"):
		say({"t": "did", "k": "reload", "w": w["id"], "n": mag_of(w) - int(b["mag"]), "empty": int(b["mag"]) <= 0})
	if d.has("toss"): # throws it, bullets and all
		var at: Vector3 = magic.crowd(4.0, 5.0, 16.0)
		if at.is_finite():
			air.append([sim.now + 0.6, {"t": "boom", "w": w["id"], "n": int(b["mag"])}, null, at])
		b["mag"] = 0
	reloading = w["id"]
	reload_t = sim.now + secs + (0.15 if skill_id != "good" else 0.05)

func _finish_reload() -> void:
	if reloading == "" or sim.now < reload_t:
		return
	for w: Dictionary in p.weapons:
		if w["id"] == reloading:
			var b: Dictionary = bag(w)
			var n: int = mini(mag_of(w) - int(b["mag"]), int(b["reserve"]))
			if Guns.def(reloading).has("ray"):
				say({"t": "did", "k": "reload", "w": reloading, "n": n, "empty": int(b.mag) == 0})
			b["mag"] = int(b["mag"]) + n
			b["reserve"] = int(b["reserve"]) - n
	reloading = ""

## One pull of the trigger, or several when the gun is faster than the clock.
func _shoot(w: Dictionary) -> void:
	var d: Dictionary = Guns.def(w["id"])
	match str(d["kind"]):
		"melee":
			_slash(w, d)
			return
		"shield":
			_throw_lid()
			return
		"cards":
			sim.module("cards").call("bot_play", p)
			shot_t = sim.now + 60.0 / float(d["rpm"])
			stats["shots"] = int(stats["shots"]) + 1
			return
	var b: Dictionary = bag(w)
	if int(b["mag"]) <= 0:
		if int(b["reserve"]) <= 0:
			stats["dry"] = float(stats["dry"]) + sim.dt
		_reload(w)
		return
	var gap: float = 60.0 / (float(d["rpm"]) * _own(w, "fire_rate", 1.0))
	if d.has("ray"):
		gap = 60.0 / float(d.rpm)
		# Pause at the snap, then give it the second hit.
		if foe.status.has("frozen") and sim.now - float(p.mem.get(w.id, {}).get("last", -INF)) < float(d.ray.grace):
			return
	if not d.get("auto", false):
		gap = maxf(gap, 1.0 / float(skill["click"]))
	if chance(gap / maxf(gap, 0.9) * (1.0 - float(skill["busy"]))): # looks elsewhere, loses the target, scratches
		idle_t = sim.now + rng.randf_range(0.5, 1.3)
	shot_t = maxf(shot_t, sim.now - sim.dt)
	while shot_t <= sim.now and int(b["mag"]) > 0:
		shot_t += gap
		if foe == null or foe.gone:
			break
		match str(d["kind"]):
			"flame":
				b["mag"] = int(b["mag"]) - 1
				var o: Vector3 = p.pos + Vector3.UP * 1.45
				if d.has("ray"):
					o = SpellKit.eye(p)
				say({"t": "flame", "w": w.id, "d": (foe.chest() - o).normalized()})
			"projectile":
				_launch(w, d, b)
			_:
				_bullet(w, d, b)
		stats["shots"] = int(stats["shots"]) + 1
	if int(b["mag"]) <= 0:
		_reload(w)

func _bullet(w: Dictionary, d: Dictionary, b: Dictionary) -> void:
	var tags: PackedStringArray = Guns.tags(w)
	var last: bool = int(b["mag"]) == 1
	b["mag"] = int(b["mag"]) - 1
	var from: Vector3 = eye()
	var to: Vector3 = foe.chest() - from
	var dist: float = to.length()
	var dir: Vector3 = to / maxf(dist, 0.1)
	say({"t": "fire", "w": w["id"], "o": from, "d": [dir]})
	var spread: float = sim.module("combat").stat(p, w, "spread", float(d["spread"]), tags) * (0.5 if legs.sprinting and _own(w, "sprint_fire", 0.0) > 0.0 else 1.0)
	var help: float = deg_to_rad(sim.module("combat").stat(p, w, "homing", 0.0, tags))
	var err: float = maxf(0.004, float(skill["err"]) * (0.45 if d.has("zoom") else 1.0) - help * 0.5)
	var pellets: int = int(sim.module("combat").stat(p, w, "pellets", float(d["pellets"]), tags))
	var pierce: int = int(sim.module("combat").stat(p, w, "pierce", float(d.get("pierce", 1)), tags))
	var fat: float = 0.45 + float(sim.module("combat").stat(p, w, "bullet_size", 0.0, tags))
	var off := Vector2(rng.randfn(0.0, err), rng.randfn(0.0, err * 0.7)) # where the hand really points
	var line: Array = _in_line(from, dir, float(d["range"]))
	var hits: Array = []
	for i: int in pellets:
		var a: Vector2 = off + Vector2(rng.randfn(0.0, spread * 0.5), rng.randfn(0.0, spread * 0.5))
		var n: int = 0
		for q: Array in line: # [along, side angle, up angle, zombie], nearest first
			var body: float = (fat + q[3].radius - 0.45) / q[0]
			if absf(a.x - q[1]) < body and absf(a.y - q[2]) < 1.0 / q[0] * (q[3].height / 1.8):
				var head: bool = chance(float(skill["head"]) * clampf(1.25 - q[0] / 40.0, 0.4, 1.1)) if n == 0 and pellets == 1 else chance(0.08)
				hits.append([q[3].id, head])
				n += 1
				if n >= pierce:
					break
	if not hits.is_empty():
		var m: Dictionary = {"t": "hit", "w": w["id"], "h": hits}
		if last:
			m["last"] = true
		say(m)

## Zombies in front, nearest first: how far along and how far beside my aim.
func _in_line(from: Vector3, dir: Vector3, reach: float) -> Array:
	var flat: float = Vector2(dir.x, dir.z).length()
	var f := Vector2(dir.x, dir.z) / maxf(flat, 0.01)
	var out: Array = []
	for t: Threat in threats:
		if t.z.gone or t.z.state == E.ZS.SPAWN or (not t.seen and t.z != foe):
			continue
		var v := Vector2(t.z.pos.x - from.x, t.z.pos.z - from.z)
		var along: float = v.dot(f)
		if along < 0.3 or along > reach:
			continue
		var side: float = v.x * f.y - v.y * f.x
		if absf(side) > 0.6 + along * 0.2:
			continue
		out.append([maxf(along, 0.6), side / maxf(along, 0.6), (t.z.chest().y - from.y) / maxf(along, 0.6) - dir.y / maxf(flat, 0.01), t.z])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out

func _launch(w: Dictionary, d: Dictionary, b: Dictionary) -> void:
	var dist: float = foe.chest().distance_to(eye())
	if dist < float(d["radius"]) * 0.75 and not d.has("fx") and p.stats.ask("damage_taken", 1.0, PackedStringArray(["self"])) > 0.0:
		return # not at my own feet
	var n: int = mini(int(d.get("charge", 1)), int(b["mag"]))
	b["mag"] = int(b["mag"]) - n
	var dir: Vector3 = (foe.chest() - eye()).normalized()
	say({"t": "fire", "w": w["id"], "o": eye(), "d": [dir]})
	var fly: float = dist / (float(d["speed"]) * _own(w, "projectile_speed", 1.0))
	for i: int in n:
		var e: float = float(skill["err"]) * dist * (0.15 if d.get("seek", false) else 0.5)
		var miss := Vector3(rng.randfn(0.0, e), 0.0, rng.randfn(0.0, e))
		var to: Zom = foe
		if i > 0 and threats.size() > i:
			var other: Threat = threats[rng.randi() % mini(threats.size(), 6)]
			to = other.z if other.seen and not other.z.gone else foe
		air.append([sim.now + fly + i * 0.1, {"t": "boom", "w": w["id"]}, to, miss, to.chest()])
	if n > 1:
		shot_t += 0.3

func _slash(w: Dictionary, d: Dictionary) -> void:
	var jump: bool = legs.jumping()
	var reach: float = float(d["range"]) + (float(d["lunge"]) if jump else 0.0)
	var ids: Array = []
	for t: Threat in threats:
		if t.d < reach + t.z.radius - 0.2 and t.seen and not t.z.gone and ids.size() < 1:
			ids.append(t.z.id)
	if ids.is_empty():
		return
	say({"t": "blade", "ids": ids, "air": jump})
	shot_t = sim.now + maxf(60.0 / (float(d["rpm"]) * _own(w, "fire_rate", 1.0)), 1.0 / float(skill["click"]))
	stats["shots"] = int(stats["shots"]) + 1

func _throw_lid() -> void:
	if sim.module("lid").is_out(p):
		return
	lid_n += 1
	say({"t": "shield", "a": "throw", "n": lid_n, "o": p.pos + Vector3.UP * 1.4, "d": (foe.chest() - eye()).normalized()})
	shot_t = sim.now + 0.5
	stats["shots"] = int(stats["shots"]) + 1
