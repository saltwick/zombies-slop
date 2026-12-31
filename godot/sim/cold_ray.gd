extends SimModule
## Ice Cold Take. flame.gd checks the hand, direction and message bucket.
## A sample buys one pulse. Only the host clock can spend it. Keep one extra
## sample for jitter, never turn a backlog of packets into a burst of cold.

const Combat := preload("res://sim/combat.gd")
const ID := "freezer"
var _pending: Dictionary = {} # player -> aim, due time and pulses left
var _thaw: Dictionary = {}    # zombie -> end of grace
var _gun: Dictionary
var _ray: Dictionary
var _step: float

func reset(_phase: String) -> void:
	_pending.clear()
	_thaw.clear()
	_gun = Guns.def(ID)
	_ray = _gun.ray
	_step = 60.0 / float(_gun.rpm)

func aim(p: SimPlayer, w: Dictionary, d: Vector3) -> void:
	var a: Dictionary = _pending.get_or_add(p, {"due": sim.now + _step, "n": 0})
	a["w"] = w
	a["d"] = d
	a.n = mini(2, a.n + 1)

func tick(dt: float) -> void:
	# A thaw ends the freeze. The next exposure has to earn it all over again.
	if not _thaw.is_empty():
		for z: Zom in _thaw.keys():
			if z.gone:
				_thaw.erase(z)
			elif not z.status.has("frozen") and sim.now > float(_thaw[z]) + 0.00001:
				var thawed := z.cold >= 1.0 and not z.big
				sim.status.cold(z, 0.0 if thawed else z.cold - dt * float(_ray.decay))
				if z.cold == 0.0:
					_thaw.erase(z)
	if not _pending.is_empty():
		for p: SimPlayer in _pending.keys():
			var a: Dictionary = _pending[p]
			if not p.alive() or p.kout or not is_same(a.w, p.weapon()):
				_pending.erase(p)
				continue
			if sim.now + 0.00001 < a.due:
				continue
			a.due += _step
			a.n -= 1
			if a.n == 0:
				_pending.erase(p)
			_pulse(p, a.w, a.d)

## The HUD predicts these same fuel counts. Replacing or washing the gun gives
## a fresh tank. Extra reserve from tiers and mods is granted only once.
func _tank(p: SimPlayer, w: Dictionary) -> Dictionary:
	var tags := Guns.tags(w)
	var cap: int = roundi(Combat.stat(p, w, "mag_size", Guns.mag(w), tags))
	var supply: int = roundi(Combat.stat(p, w, "reserve", Guns.reserve(w), tags))
	var tank: Dictionary = p.mem.get(ID, {})
	if not is_same(tank.get("gun"), w) or tank.pap != w.pap:
		tank = {"gun": w, "pap": w.pap, "mag": cap, "reserve": supply, "max": supply, "last": -INF, "show": 0.0}
		p.mem[ID] = tank
	tank["cap"] = cap
	tank.mag = mini(cap, tank.mag)
	tank.reserve += maxi(0, supply - int(tank.max))
	tank.max = supply
	return tank

func on_event(k: String, data: Dictionary) -> void:
	if k != "ammo":
		return
	var p: SimPlayer = sim.players.get(data.get("pid"))
	if p == null or not p.mem.has(ID):
		return
	var slot: Variant = data.get("slot", "all")
	if (slot is String and slot == "all") or (slot is int and slot >= 0 and slot < p.weapons.size() and p.weapons[slot].id == ID):
		p.mem.erase(ID)

func gain(p: SimPlayer, e: Dictionary) -> void:
	var w := p.owned(ID, sim.now)
	if w.is_empty():
		return
	var tank := _tank(p, w)
	var n := mini(tank.cap - tank.mag, int(e.get("n", 0)) + roundi(float(e.get("frac", 0.0)) * tank.cap))
	if e.get("pay", false):
		n = mini(n, tank.reserve)
		tank.reserve -= n
	tank.mag += n

## The client says it finished a reload. Never trust its amount or duration.
func before_message(p: SimPlayer, m: Dictionary) -> bool:
	if m.t != "did" or Combat.str_of(m.get("k")) != "reload" or Combat.str_of(m.get("w", p.weapon().get("id"))) != ID:
		return false
	var w := p.weapon()
	if w.get("id") != ID or p.down or p.kout:
		return true
	var tank := _tank(p, w)
	var patch := 1.0
	if sim.surfaces:
		for s: SurfacePatch in sim.surfaces.at(p.pos):
			patch = minf(patch, s.reload)
	var secs := Combat.stat(p, w, "reload_time", _gun.reload, Guns.tags(w)) * patch
	if sim.now - float(tank.last) + _step < secs or tank.reserve == 0 or tank.mag == tank.cap:
		return true
	m["empty"] = tank.mag == 0
	m["n"] = mini(tank.reserve, tank.cap - tank.mag)
	tank.mag += m.n
	tank.reserve -= m.n
	return false # normal reload hooks

func _pulse(p: SimPlayer, w: Dictionary, d: Vector3) -> void:
	var tank := _tank(p, w)
	if not p.mem.has("unlimited"):
		if tank.mag <= 0:
			return
		tank.mag -= 1
	var fresh: bool = sim.now - float(tank.last) >= float(_ray.grace)
	tank.last = sim.now
	Hooks.shot(sim, p, w)
	var tags := Combat.tags_of(p, w)
	var scale := Combat.stat(p, w, "blast_radius", 1.0, tags)
	var reach: float = float(_gun.range) * scale
	var eye := SpellKit.eye(p)
	var limit := sim.grid.ray(eye, d, reach)
	var line := _line(eye, d, limit, float(_ray.width) * scale)
	var stream := Data.row("flame", "stream")
	if sim.now >= tank.show or fresh:
		tank.show = sim.now + float(stream.event_every)
		sim.ev("cold_ray", {"pid": p.id, "pap": w.pap, "d": d, "reach": reach}, p)
	var rate := Combat.stat(p, w, "fire_rate", 1.0, tags)
	var power: float = rate * (float(_ray.wash) if w.pap else 1.0) * (1.0 + float(_ray.per_tier) * (Guns.tier_of(w) - Guns.native_tier(ID)))
	var count := mini(line.size(), _ray.cold.size())
	for i: int in count:
		var z: Zom = line[i][1]
		if z.gone:
			continue
		if z.status.has("frozen"):
			# A held beam, including a friend's, cannot pop the ice it just made.
			if not fresh or sim.now < float(_thaw.get(z, 0.0)):
				continue
		var share: float = _ray.cold[i]
		var h := Hit.make(z, p, float(_gun.dmg) * rate * share, tags, "gun")
		h.weapon = w
		h.dir = d
		h.bodies = count
		h.nth = i
		h.no_points = not sim.bucket(p, "flamepts", stream.points_rate, stream.points_burst)
		if sim.hit(h) or z.gone:
			continue
		_thaw[z] = sim.now + float(_ray.grace)
		var seconds: float = _ray.heavy_seconds if z.heavy else _ray.seconds
		var level := z.cold + _step * power * share / seconds
		sim.status.cold(z, 1.0 if level >= 0.99999 else level)
		if z.cold >= 1.0 and not z.big:
			# Hot Wash can light its own target. Quench that burn before
			# adding ice so the same shot cannot trigger Hot And Cold.
			if z.status.get("burning", {}).get("p") == p and w.el == "fire":
				sim.status.remove(z, "burning")
			sim.status.add(z, "frozen", _ray.solid, 1.0, p)
			if z.status.has("frozen"):
				sim.ev("cold_snap", {"pos": z.chest(), "id": z.id})
	Hooks.shot_done(sim, p, w, tags, count)

## Closest point on a vertical body axis to the ray. The centre line stops at
## the first wall. Check the short sideways reach too, e.g. beside a door jamb.
func _line(eye: Vector3, d: Vector3, limit: float, width: float) -> Array:
	var out: Array = []
	var flat := Vector3(d.x, 0, d.z)
	var norm := flat.length_squared()
	for z: Zom in sim.near(eye, limit + width + 1.0):
		if z.gone or (z.state == E.ZS.SPAWN and z.win.is_empty()):
			continue
		var v := z.pos - eye
		var t := v.dot(flat) / norm if norm > 0.00001 else v.dot(d)
		v.y = clampf(t * d.y, v.y, v.y + z.height)
		var along := v.dot(d)
		if along <= 0.0 or along > limit or (v - d * along).length_squared() > (z.radius + width) ** 2:
			continue
		var dist := v.length()
		if sim.grid.ray(eye, v / dist, dist) < dist - 0.01:
			continue
		out.append([along, z])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out
