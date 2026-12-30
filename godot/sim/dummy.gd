class_name DummyModule
extends SimModule
## The really dumb zombie: walks the wrong way, trips, thinks, waves, punches its colleagues. Port of dummyBrain in ../server/quest.js.
## What it says lives in data/strings/events.json, list "dummy_say"; the first line is the one it keeps coming back to.

const SPEECH := 3.0

enum Act { NONE, THINK, TRIP, WAVE, SAY, PUNCH }

class Mind:
	extends RefCounted
	var a: String = ""
	var end: float = 0.0
	var dir: float = 0.0
	var before: Vector3
	var bump: float = 0.0
	var bonk: float = INF      # direction of the last wall it met
	var say_t: float = 0.0
	var asked: bool = false

var _c: Dictionary

func setup() -> void:
	_c = Data.t("ai")["dummy"]
	(sim.module("zombies") as ZombiesModule).register("dummy", self)

func _say(z: Zom, a: String, line: int = -1) -> void:
	var e: Dictionary = {"id": z.id, "a": a}
	if line >= 0:
		e["key"] = "dummy_say"
		e["i"] = line
		e["dur"] = SPEECH
		z.data["speech"] = {"i": line, "end": sim.now + SPEECH}
	sim.ev("dummy", e)

func join_events(_p: SimPlayer) -> Array:
	var out: Array = []
	for z: Zom in sim.bodies():
		if z.ty == "dummy" and z.data.has("speech"):
			var speech: Dictionary = z.data["speech"]
			if speech.end > sim.now:
				out.append({"k": "dummy", "a": "say", "id": z.id, "i": speech.i, "dur": speech.end - sim.now})
	return out

## True = busy being an idiot, false = act like a normal zombie.
func brain(z: Zom, b: AiBrain, t: SimPlayer, d: float, dt: float) -> bool:
	if not z.atk.is_empty():
		return false
	var now: float = sim.now
	if now - z.born > float(_c["smart_after"]): # it finally found out where the player is
		z.speed = float(_c["smart_speed"])
		z.act = Act.NONE
		return false
	if d < b.reach and now >= z.atk_t:
		z.act = Act.NONE
		return false
	var m: Mind = z.data.get("mind")
	if m == null:
		m = Mind.new()
		z.data["mind"] = m
	if now > m.say_t:
		if m.say_t > 0.0:
			var lines: int = maxi(1, (Data.strings.get("dummy_say", [""]) as Array).size())
			_say(z, "say", 0 if not m.asked or sim.chance(0.5) else sim.rng.randi() % lines)
			m.asked = true
			m.say_t = now + 8.0 + sim.rng.randf() * 7.0
		else:
			m.say_t = now + 1.5
	if m.a == "" or now >= m.end:
		_decide(z, m, t, d, now)
	z.state = E.ZS.ATTACK if m.a == "punch" else E.ZS.STUN if m.a == "trip" else E.ZS.CHASE
	z.act = {"think": Act.THINK, "trip": Act.TRIP, "wave": Act.WAVE, "punch": Act.PUNCH}.get(m.a, Act.NONE)
	if m.a == "wave":
		z.yaw = atan2(t.pos.x - z.pos.x, t.pos.z - z.pos.z)
	elif m.a == "walk":
		if m.before != Vector3.ZERO and Vector2(z.pos.x - m.before.x, z.pos.z - m.before.z).length() < z.speed * dt * 0.3:
			m.bump += dt
			if m.bump > 0.7: # walls are hard
				m.bonk = m.dir
				_start(m, "think" if sim.chance(0.5) else "trip", now + 2.0)
				_say(z, m.a)
				return true
		m.before = z.pos
		z.yaw = m.dir
		z.pos.x += sin(m.dir) * z.speed * dt
		z.pos.z += cos(m.dir) * z.speed * dt
	return true

func _start(m: Mind, a: String, end: float) -> void:
	m.a = a
	m.end = end
	m.before = Vector3.ZERO
	m.bump = 0.0

func _decide(z: Zom, m: Mind, t: SimPlayer, d: float, now: float) -> void:
	var was: String = m.a
	var q: float = sim.rng.randf()
	if q < 0.3:
		var pal: Zom = _pal(z)
		if pal != null:
			_start(m, "punch", now + 0.9)
			var way := Vector3(pal.pos.x - z.pos.x, 0.0, pal.pos.z - z.pos.z).normalized()
			z.yaw = atan2(way.x, way.z)
			if pal.hp > float(_c["punch"]) + 5.0:
				var h: Hit = Hit.make(pal, null, float(_c["punch"]), ["zombie"], "melee")
				h.quiet = true
				sim.hit(h)
			sim.shove(pal, way, 3.0, 0.25, 0.5)
			return
	if was != "walk" or q < 0.3: # confidently the wrong way
		if m.bonk != INF:
			m.dir = m.bonk + PI + (sim.rng.randf() - 0.5) * 1.6
		else:
			m.dir = atan2(z.pos.x - t.pos.x, z.pos.z - t.pos.z) + (sim.rng.randf() - 0.5) * 2.6
		m.bonk = INF
		_start(m, "walk", now + 2.5 + sim.rng.randf() * 3.0)
	elif q < 0.52:
		_start(m, "think", now + 2.6)
		_say(z, "think")
	elif q < 0.72:
		_start(m, "trip", now + 1.7)
		_say(z, "trip")
	elif q < 0.88 and d < 18.0:
		_start(m, "wave", now + 2.0)
		_say(z, "wave")
	else:
		_start(m, "punch", now + 0.9)

func _pal(z: Zom) -> Zom:
	for o: Zom in sim.near(z.pos, 2.0):
		if o != z and not o.outside() and o.climb.is_empty() and o.state != E.ZS.SPAWN and not o.big and absf(o.pos.y - z.pos.y) < 1.5:
			return o
	return null

func dev(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "dummy":
		return false
	var at: Vector3 = p.pos + Vector3(-sin(p.yaw), 0.0, -cos(p.yaw)) * 4.0
	if sim.grid.blocked(at, 0.45):
		sim.spawn_one("dummy")
	else:
		sim.add_zombie("dummy", at)
	return true
