extends SimModule
## Things that are wrong with a zombie: burning, frozen, flat... Rules per status are in data/statuses.json.
## Everybody asks here: add, has, power_of, remove. Zombies without a status cost one comparison per tick.

var defs: Dictionary = {}
var _all_held: bool = false     # "time stands still" power-up

func setup() -> void:
	defs = Data.t("statuses")

func reset(_phase: String) -> void:
	defs = Data.t("statuses")
	_all_held = false

## Puts a status on a zombie. linked: a hook made it, so what it does sets off no hooks. power: burning = damage per second, chilled = 0..1 share of the slow, others 1. False = immune.
func add(z: Zom, id: String, seconds: float, power: float = 1.0, p: SimPlayer = null, linked: bool = false) -> bool:
	var d: Dictionary = defs.get(id, {})
	if d.is_empty() or z == null or z.gone or seconds <= 0.0:
		return false
	if z.big:
		var b: Dictionary = d.get("big", {})
		seconds *= float(b.get("time", 1.0))
		if b.has("becomes"):
			return add_plain(z, b["becomes"], seconds, power, p, linked)
	elif z.heavy and d.get("immune_heavy", false):
		return false
	if seconds <= 0.0:
		return false
	if sim.surfaces != null and z.status_bits != 0 and sim.surfaces.call("react_status", z, id, power, p):
		return true # the two cancelled out in some spectacular way
	return add_plain(z, id, seconds, power, p, linked)

func add_plain(z: Zom, id: String, seconds: float, power: float, p: SimPlayer, linked: bool = false) -> bool:
	var d: Dictionary = defs[id]
	if p != null:
		seconds *= p.stats.ask("status_time", 1.0, [id])
		power *= p.stats.ask("status_power", 1.0, [id])
	var end: float = sim.now + minf(seconds, float(d["max"]))
	for gone: String in d.get("removes", []):
		z.status.erase(gone)
	var s: Dictionary = z.status.get(id, {})
	if s.is_empty():
		var due: float = sim.now + float(d.get("dot", Hit.EMPTY).get("every", 0.5))
		z.status[id] = {"end": end, "power": power, "p": p, "linked": linked, "next": due}
		if d.has("dot"):
			z.status_t = minf(z.status_t, due)
	else:
		s["end"] = maxf(s["end"], end) if d["stack"] != "extend" else minf(float(s["end"]) + seconds, sim.now + float(d["max"]))
		if power >= float(s["power"]) or d["stack"] != "strongest":
			s["power"] = power
			s["p"] = p
			s["linked"] = linked
	z.status_t = minf(z.status_t, end)
	_refresh(z)
	return true

func has(z: Zom, id: String) -> bool:
	return z.status_bits != 0 and z.status.has(id)

func left(z: Zom, id: String) -> float:
	return maxf(0.0, float(z.status[id]["end"]) - sim.now) if z.status.has(id) else 0.0

func remove(z: Zom, id: String) -> void:
	if z.status.erase(id):
		_refresh(z)

func clear(z: Zom) -> void:
	z.status.clear()
	_refresh(z)

## Independent of a spell's chilled status. Thawing must never erase another player's slow.
func cold(z: Zom, level: float) -> void:
	z.cold = clampf(level, 0.0, 1.0)
	_refresh(z)

func _refresh(z: Zom) -> void:
	z.status_bits = 0
	z.slow = 1.0
	z.held = _all_held and not z.big
	var tiny: bool = false
	var size: float = 1.0
	for id: String in z.status:
		var d: Dictionary = defs[id]
		z.status_bits |= 1 << int(d["bit"])
		if d.has("slow"):
			var full: float = float(d["big"].get("slow", d["slow"])) if z.big else float(d["slow"])
			z.slow *= 1.0 - (1.0 - full) * clampf(float(z.status[id]["power"]), 0.0, 1.3)
		if d.get("holds", false):
			z.held = true
		if d.get("tiny", false):
			tiny = true
		size *= float(d.get("scale", 1.0))
	if z.status_bits & 1 and z.flame_end > sim.now:
		z.status_bits |= Snapshot.VIOLET
	if z.cold > 0.0:
		var ray: Dictionary = Guns.def("freezer")["ray"]
		z.slow *= 1.0 - z.cold * float(ray["boss_slow" if z.big else "slow"])
	z.slow = maxf(z.slow, 0.05)
	if z.held or tiny:
		z.atk = {}
	if z.held:
		z.knock_t = 0.0
	if tiny != z.tiny or size != 1.0:
		z.tiny = tiny
		z.scale = size * float(z.data.get("scale", 1.0))

func tick(_dt: float) -> void:
	var stop: bool = sim.fx_on("time")
	if stop != _all_held:
		_all_held = stop
		for z: Zom in sim.bodies():
			_refresh(z)
	for z: Zom in sim.bodies():
		if z.status_bits != 0 and sim.now >= z.status_t:
			_run(z)

func on_spawn(z: Zom) -> void:
	z.held = _all_held and not z.big

func _run(z: Zom) -> void:
	# Refreshing or removing a status may wake us early, never late.
	z.status_t = INF
	var over: bool = false
	for id: String in z.status.keys():
		var s: Dictionary = z.status.get(id, {})
		if s.is_empty():
			continue
		if sim.now >= s["end"]:
			z.status.erase(id)
			over = true
			continue
		z.status_t = minf(z.status_t, s["end"])
		if not defs[id].has("dot"):
			continue
		if sim.now >= s["next"]:
			var dot: Dictionary = defs[id]["dot"]
			s["next"] = sim.now + float(dot["every"])
			var h: Hit = Hit.make(z, s["p"], float(s["power"]) * float(dot["every"]), PackedStringArray(dot["tags"]), dot["how"])
			h.no_points = true
			h.linked = s.get("linked", false)
			if sim.hit(h):
				return
		z.status_t = minf(z.status_t, s["next"])
	if over and not z.gone:
		_refresh(z)

## How the statuses change a hit. Called by sim/damage.gd.
func scale_damage(z: Zom, amount: float, h: Hit) -> float:
	var more: float = 1.0
	for id: String in z.status:
		var d: Dictionary = defs[id]
		if d.get("kill_on_hit", false) and not z.big and not h.tags.has("dot"):
			return maxf(amount, z.hp)
		if d.has("taken"):
			var t: Dictionary = d["taken"]
			var best: float = float(t.get("*", 1.0))
			if d.get("by_power", false): # a stronger mark counts for more
				best = 1.0 + (best - 1.0) * float(z.status[id]["power"])
			for tag: String in h.tags:
				if t.has(tag):
					best = maxf(best, float(t[tag]))
			more *= best
	return amount * minf(more, float(Data.row("progress", "limits")["taken"]))

func can_target(_p: SimPlayer, z: Zom) -> bool:
	return z.status_bits == 0 or not z.status.has("blinded")
