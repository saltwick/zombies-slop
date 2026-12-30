class_name Buffs
extends RefCounted
## Temporary stat effects given by hooks. They live in p.buffs and in the player's Stats (or the gun's, when bound to it).
## In the `g` row: buffs [{id: source, stat, tag, add, mul, stacks, secs, uses, gun}], because speed, reload and price are the client's.

## key: which effect gives it. e: {stat, for, add, mul, secs, stacks, uses, bound}. Again: the time restarts, one stack more.
static func give(sim: Sim, p: SimPlayer, key: String, source: String, gun: String, e: Dictionary) -> void:
	var stats: Stats = _stats(p, gun if e.get("bound", false) else "")
	if stats == null:
		return
	var b: Dictionary = p.buffs.get(key, {})
	var secs: float = float(e.get("secs", 0.0))
	var end: float = sim.now + secs if secs > 0.0 else INF
	if b.is_empty():
		b = {"source": source, "stat": str(e["stat"]), "tag": str(e.get("for", "")), "stacks": 0, "gun": gun if e.get("bound", false) else ""}
		for k: String in ["add", "mul"]:
			if e.has(k):
				b[k] = float(e[k])
		p.buffs[key] = b
	b["end"] = end
	b["uses"] = int(e.get("uses", 0))
	var stacks: int = mini(int(b["stacks"]) + 1, maxi(1, int(e.get("stacks", 1))))
	if stacks != int(b["stacks"]):
		b["stacks"] = stacks
		stats.set_buff(key, b, stacks)
		if b["stat"] == "max_hp":
			sim.refresh_stats(p)
	sim.touch_state(false)

static func _stats(p: SimPlayer, gun: String) -> Stats:
	return p.stats if gun == "" else p.wstats.get(gun)

static func drop(sim: Sim, p: SimPlayer, key: String) -> void:
	var b: Dictionary = p.buffs.get(key, {})
	if b.is_empty():
		return
	p.buffs.erase(key)
	var stats: Stats = _stats(p, b["gun"])
	if stats != null:
		stats.clear_buff(key)
	if b["stat"] == "max_hp":
		sim.refresh_stats(p)
	sim.touch_state(false)

static func tick(sim: Sim, p: SimPlayer) -> void:
	for key: String in p.buffs.keys():
		if sim.now >= float(p.buffs[key]["end"]):
			drop(sim, p, key)

## One use is over: a shot with this gun, or a purchase ("price"). Buffs without `uses` do not care.
static func use(sim: Sim, p: SimPlayer, what: String, gun: String = "") -> void:
	for key: String in p.buffs.keys():
		var b: Dictionary = p.buffs[key]
		if int(b["uses"]) <= 0 or (b["stat"] == "price") != (what == "price") or (b["gun"] != "" and b["gun"] != gun):
			continue
		b["uses"] = int(b["uses"]) - 1
		if b["uses"] <= 0:
			drop(sim, p, key)

static func running(p: SimPlayer, source: String, stat: String) -> bool:
	for b: Dictionary in p.buffs.values():
		if b["source"] == source and b["stat"] == stat:
			return true
	return false

static func rows(sim: Sim, p: SimPlayer) -> Array:
	var out: Array = []
	for b: Dictionary in p.buffs.values():
		var r: Dictionary = {"id": b["source"], "stat": b["stat"], "tag": b["tag"], "stacks": b["stacks"], "secs": snappedf(float(b["end"]) - sim.now, 0.1) if is_finite(b["end"]) else 0.0}
		for k: String in ["add", "mul"]:
			if b.has(k):
				r[k] = b[k]
		if b["uses"] > 0:
			r["uses"] = b["uses"]
		if b["gun"] != "":
			r["gun"] = b["gun"]
		if b["gun"] != "":
			r["gun"] = b["gun"]
		out.append(r)
	return out
