extends Node
## Is a knife a choice? One player with 250 health (Big Lunch) stands in an open field and fights a crowd that never gets smaller.
## godot --headless --path . res://tests/balance/melee_bench.tscn -- --rounds=5,10 [--knives=bowie,m9] [--guns=no] [--out=file]
## --set=falchion.k=.7,m9.cooldown=.5 tries other numbers without touching the table.
## Columns: seconds for one fresh walker, the biggest crowd it lives through for HOLD seconds (median of the seeds), kills a minute at that crowd.
## Everybody stands still and turns to the nearest one (a knife steps up to it), so guns look worse here than when you run in circles: "back" is the same gun walking backwards.

const HOLD := 30.0
const SEEDS := 3
const CROWDS: Array[int] = [2, 4, 6, 9, 13, 18, 24, 32]
const DT := 0.05
## What a player usually has by then, and what a good one has. [gun, tier, washed]
const GUNS := {
	5: {"ordinary": ["ak", 1, false], "good": ["famas", 2, false]},
	10: {"ordinary": ["ak", 1, false], "good": ["famas", 3, false]},
	15: {"ordinary": ["ak", 2, false], "good": ["ak", 3, true]},
	20: {"ordinary": ["ak", 2, true], "good": ["ak", 4, true]},
	25: {"ordinary": ["ak", 3, true], "good": ["ak", 4, true]},
}

var rng := RandomNumberGenerator.new()

func _ready() -> void:
	var arg: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		arg[a.trim_prefix("--").get_slice("=", 0)] = a.substr(a.find("=") + 1)
	for one: String in str(arg.get("set", "")).split(",", false):
		var at: PackedStringArray = one.get_slice("=", 0).split(".")
		Data.row("knives", at[0])[at[1]] = one.get_slice("=", 1).to_float()
	var knives: Array = Array(str(arg.get("knives", ",".join(Data.t("knives").keys()))).split(","))
	var out: Array = []
	for r: String in str(arg.get("rounds", "5,10,15,20,25")).split(","):
		var n: int = int(r)
		if arg.get("guns", "yes") == "yes":
			for g: String in GUNS[n]:
				out.append(_line(n, "gun %s" % g, {"gun": GUNS[n][g]}))
				out.append(_line(n, "gun %s back" % g, {"gun": GUNS[n][g], "back": true}))
		for k: String in knives:
			out.append(_line(n, "knife " + k, {"knife": k}))
	var text: String = "\n".join(out)
	print(text)
	if arg.has("out"):
		FileAccess.open(arg["out"], FileAccess.WRITE).store_string(text + "\n")
	get_tree().quit()

func _line(round_: int, name_: String, build: Dictionary) -> String:
	var one: float = _duel(round_, build)
	var best: int = 0
	var kpm: float = 0.0
	for n: int in CROWDS:
		var lived: int = 0
		var kills: float = 0.0
		for s: int in SEEDS:
			var got: Vector2 = _stand(round_, build, n, s + 1)
			lived += 1 if got.x >= HOLD else 0
			kills += got.y * 60.0 / maxf(got.x, 1.0) / SEEDS
		if lived * 2 < SEEDS:
			if best == 0:
				kpm = kills
			break
		best = n
		kpm = kills
	return "round %2d  %-18s  one %5.2f s   crowd %2d   kills/min %4d" % [round_, name_, one, best, roundi(kpm)]

func _rig(round_: int, build: Dictionary, seed_: int) -> SimRig:
	var r := SimRig.new()
	r.sim.rng.seed = seed_
	rng.seed = seed_ * 77
	r.sim.G["round"] = round_
	r.sim.hold_rounds = true
	r.p.perks = ["jug"]
	r.p.load_t = 0.0
	if build.has("knife"):
		r.p.knife = build["knife"]
	else:
		var g: Array = build["gun"]
		r.sim.give_weapon(r.p, g[0], g[1])
		r.p.weapon()["pap"] = g[2]
	r.sim.refresh_stats(r.p)
	r.p.hp = r.p.max_hp
	return r

## Starts right in front of it.
func _duel(round_: int, build: Dictionary) -> float:
	var sum: float = 0.0
	var n: int = 1 if build.has("knife") else 12
	for i: int in n:
		var r: SimRig = _rig(round_, build, i + 1)
		var z: Zom = r.dummy(r.at(0, -1.8), r.sim.diff.zombie_hp(round_))
		var st: Dictionary = {"next": 0.0, "mag": 0}
		var t: float = 0.0
		while not z.gone and t < 40.0:
			_act(r, build, st, [z])
			if z.gone:
				break
			r.sim.step(DT)
			r.p.hp = r.p.max_hp
			t += DT
		sum += t
		r.done()
	return sum / n

## x = seconds it lived, y = kills
func _stand(round_: int, build: Dictionary, crowd: int, seed_: int) -> Vector2:
	var r: SimRig = _rig(round_, build, seed_)
	var mix: Dictionary = r.sim.diff.mix(round_, 1)
	mix.erase("spitter")
	var st: Dictionary = {"next": 0.0, "mag": 0}
	var t: float = 0.0
	while t < HOLD and not r.p.down:
		if r.sim.zombies.size() < crowd:
			var a: float = rng.randf() * TAU
			var at: Vector3 = r.p.pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(7.0, 12.0)
			at = Vector3(clampf(at.x, 4, 76), 0, clampf(at.z, 4, 76))
			r.sim.add_zombie(r.sim.weighted(mix), at, 0.0)
		_act(r, build, st, r.sim.zombies.values())
		r.sim.step(DT)
		r.sim.take_outbox()
		t += DT
	var out := Vector2(t if r.p.down else HOLD, r.p.kills)
	r.done()
	return out

func _act(r: SimRig, build: Dictionary, st: Dictionary, list: Array) -> void:
	var p: SimPlayer = r.p
	if p.down or list.is_empty():
		return
	list.sort_custom(func(a: Zom, b: Zom) -> bool: return Combat_flat(a, p) < Combat_flat(b, p))
	var foe: Zom = list[0]
	var dir: Vector3 = (foe.pos - p.pos).normalized()
	var gap: float = Combat_flat(foe, p)
	if build.has("knife"):
		_knife(r, st, list, dir, gap)
		return
	if build.get("back", false) and gap < 6.0:
		_walk(r, (-dir + dir.cross(Vector3.UP) * 0.5).normalized() * 5.2 * 0.85 * DT)
	_gun(r, st, list, dir)

static func Combat_flat(z: Zom, p: SimPlayer) -> float:
	return Vector2(z.pos.x - p.pos.x, z.pos.z - p.pos.z).length()

func _walk(r: SimRig, by: Vector3) -> void:
	var to: Vector3 = r.p.pos + by
	r.p.pos = Vector3(clampf(to.x, 3, 77), 0, clampf(to.z, 3, 77))
	r.sim.module("players").call("set_node", r.p)

func _knife(r: SimRig, st: Dictionary, list: Array, dir: Vector3, gap: float) -> void:
	var p: SimPlayer = r.p
	var k: Dictionary = Data.row("knives", p.knife)
	var reach: float = p.stats.ask("melee_range", float(k["range"]))
	var foe: Zom = list[0]
	var ready: bool = r.sim.now >= float(st["next"])
	var leap: float = float(k.get("lunge", 0.0)) if ready else 0.0
	if gap > reach + foe.radius - 0.2:
		if gap < reach + foe.radius + leap:
			_walk(r, dir * (gap - 1.3))
		else:
			_walk(r, dir * minf(5.6 * DT, gap - 1.2))
			return
	if not ready:
		return
	var ids: Array = []
	for z: Zom in list:
		var way: Vector3 = z.pos - p.pos
		if ids.size() < int(k.get("most", 3)) and Vector2(Combat_flat(z, p), 0.65).length() < reach + z.radius and way.normalized().dot(dir) > float(k.get("arc", 0.52)):
			ids.append(z.id)
	if ids.is_empty():
		return
	st["next"] = r.sim.now + float(k["cooldown"]) / p.stats.ask("melee_rate", 1.0) * 1.08
	r.sim.message(p, {"t": "melee", "ids": ids})

## Three of four bullets hit, one of four of those the head.
func _gun(r: SimRig, st: Dictionary, list: Array, dir: Vector3) -> void:
	var p: SimPlayer = r.p
	var w: Dictionary = p.weapon()
	var d: Dictionary = Guns.def(w["id"])
	if int(st["mag"]) <= 0:
		if st.get("loading", false):
			if r.sim.now < float(st["next"]):
				return
			st["mag"] = Guns.mag(w)
			st["loading"] = false
		else:
			st["loading"] = r.sim.now > 1.0 and st.has("shot")
			st["next"] = r.sim.now + (float(d["reload"]) if st["loading"] else 0.0)
			if not st["loading"]:
				st["mag"] = Guns.mag(w)
			else:
				return
	while float(st["next"]) <= r.sim.now and int(st["mag"]) > 0:
		st["next"] = maxf(float(st["next"]), r.sim.now - DT) + 60.0 / float(d["rpm"])
		st["mag"] = int(st["mag"]) - 1
		st["shot"] = true
		if rng.randf() > 0.75:
			continue
		var hits: Array = []
		for z: Zom in list:
			if not z.gone and (z.pos - p.pos).normalized().dot(dir) > 0.97 and hits.size() < int(d.get("pierce", 1)):
				hits.append([z.id, rng.randf() < 0.25])
		if not hits.is_empty():
			r.sim.message(p, {"t": "hit", "w": w["id"], "h": hits})
