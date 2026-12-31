extends SimModule
## The luggage case: a reel of cards, mostly guns, rarely a knife, rarely gloves. The host picks the winner when the case opens, the clients only show it.
## When the reel stops the item lies in the case and only its owner can take it (F), or leaves it to whoever wants it, or says no and has some points back. It waits while they are down or dead. Left behind too long it turns into points.
## Everybody sees the case itself: G.cases[item id] = {s: idle|spin|wait, by, t: seconds since s began, left: seconds until it is gone, item: [kind, id, tier] once the reel stopped, shared: anybody may take it}.
## Events: case{pid, crate, at, strip, win, stop, secs, gone?} it opens, unbox{pid, at, item, rare} the reel stopped, case_got{pid, item, how: new|better|spare|left|no, refund}, case_shared{pid, at, item}. Message case{id, do: share|no} from the owner.
## Numbers: data/crates.json and economy.crates.

const KINDS := {"knife": "knives", "gloves": "gloves"}

var data: Dictionary
var _rolls: Dictionary = {}              # case id -> {item, show: what the reel needs}. Not in G: the clients must not see the item early
var _rigged: Dictionary = {}             # player id -> item, dev and tests

func setup() -> void:
	data = Data.tables

func reset(_phase: String) -> void:
	_rolls.clear()
	_rigged.clear()
	sim.G["cases"] = {}
	for id: String in sim.grid.items:
		if str(sim.grid.items[id].get("kind", "")) == "case":
			_case(id, "idle", 0)

func _cfg() -> Dictionary:
	return data.get("economy", {}).get("crates", {})

func _row(id: String) -> Dictionary:
	return data.get("crates", {}).get(str(sim.grid.items[id].get("crate", "stash")), {})

func _case(id: String, s: String, by: int, left: float = 0.0, item: Array = []) -> void:
	sim.G["cases"][id] = {"s": s, "by": by, "t": 0.0, "left": left, "item": item}
	sim.touch_state()

## Dev and tests: the next case of this player ends on this.
func rig(p: SimPlayer, kind: String, id: String, tier: int = -1) -> void:
	_rigged[p.id] = [kind, id, maxi(tier, Guns.native_tier(id)) if kind == "gun" else 0]

# ---- what can be in it ----
func _rank(table: Dictionary, id: String) -> int:
	return int(Rules.RARITY_RANK.get(str(table.get(id, {}).get("rarity", "grey")), 0))

## Knives and gloves this player can still win: not the one they have, nor one of a lower rarity.
func pool(p: SimPlayer, c: Dictionary, kind: String) -> Dictionary:
	if kind == "gun":
		return c.get("guns", {})
	var table: Dictionary = data.get(KINDS[kind], {})
	var have: String = p.gloves if kind == "gloves" else p.knife
	var out: Dictionary = {}
	for id: String in c.get(KINDS[kind], {}):
		if id != have and _rank(table, id) >= _rank(table, have) and not table.get(id, {}).get("off", false):
			out[id] = c[KINDS[kind]][id]
	return out

## One card. A kind with nothing left for this player counts as a gun.
func draw(p: SimPlayer, c: Dictionary) -> Array:
	var kind: String = str(sim.weighted(c["odds"]))
	var from: Dictionary = pool(p, c, kind)
	if from.is_empty():
		kind = "gun"
		from = pool(p, c, kind)
	var id: String = str(sim.weighted(from))
	return [kind, id, _tier(p, c, id) if kind == "gun" else 0]

func _tier(p: SimPlayer, c: Dictionary, id: String) -> int:
	var box: SimModule = sim.module("box")
	return int(box.call("roll_tier", p, id, float(c.get("luck", 0.0)))) if box != null else Guns.native_tier(id)

func is_rare(item: Array) -> bool:
	return item[0] != "gun" or int(item[2]) >= E.TIERS.find("unreal")

# ---- opening ----
func open(p: SimPlayer, at: String) -> void:
	var c: Dictionary = _row(at)
	var item: Array = _rigged.get(p.id, []) # the winner first, on its own: the cards around it cannot change the odds
	_rigged.erase(p.id)
	if item.is_empty():
		item = draw(p, c)
	var strip: Array = []
	for i: int in int(_cfg().get("strip", 48)):
		strip.append(draw(p, c))
	var win: int = mini(int(_cfg().get("win", 42)), strip.size() - 2)
	strip[win] = item
	var stop: float = sim.rng.randf_range(-0.36, 0.36) # where on the card the reel halts, 0 = its middle
	if not is_rare(item) and sim.chance(float(c.get("near_miss", 0.0))):
		var side: int = 1 if sim.chance(0.5) else -1
		strip[win + side] = _tease(p, c)
		stop = side * sim.rng.randf_range(0.42, 0.47)
	var secs: float = float(c.get("roll_time", 5.4))
	var show: Dictionary = {"pid": p.id, "crate": str(sim.grid.items[at].get("crate", "stash")), "at": at, "strip": strip, "win": win, "stop": stop, "secs": secs}
	_rolls[at] = {"item": item, "show": show}
	_case(at, "spin", p.id, secs)
	sim.ev("case", show)

## The one that just was not it.
func _tease(p: SimPlayer, c: Dictionary) -> Array:
	var kind: String = "knife" if sim.chance(0.6) else "gloves"
	var from: Dictionary = pool(p, c, kind)
	return [kind, str(sim.weighted(from)), 0] if not from.is_empty() else ["gun", "raygun", Guns.native_tier("raygun")]

func tick(dt: float) -> void:
	for id: String in sim.G["cases"]:
		var k: Dictionary = sim.G["cases"][id]
		if k["s"] == "idle":
			continue
		var p: SimPlayer = sim.players.get(int(k["by"]))
		k["t"] = float(k["t"]) + dt
		if k["s"] == "spin" or p == null or not p.online or p.alive(): # an owner on the floor loses no time
			k["left"] = float(k["left"]) - dt
		if float(k["left"]) > 0.0:
			continue
		if k["s"] == "spin":
			var item: Array = _rolls[id]["item"]
			_case(id, "wait", int(k["by"]), float(_cfg().get("wait", 25.0)), item)
			sim.ev("unbox", {"pid": int(k["by"]), "at": id, "item": item, "rare": is_rare(item)})
		else:
			_close(id, p, "left")

# ---- taking it ----
func _close(id: String, p: SimPlayer, how: String) -> void:
	var refund: int = int(_row(id).get("refund", 750)) if how in ["spare", "left", "no"] else 0
	var item: Array = sim.G["cases"][id]["item"]
	_rolls.erase(id)
	_case(id, "idle", 0)
	if p == null:
		return
	sim.points(p, refund, "refund", true)
	sim.ev("case_got", {"pid": p.id, "item": item, "how": how, "refund": refund})

## Same rule as every gun in the game: with full hands the one in the hand goes, the prompt said so. One I own already gets the better tier, or is worth points.
func _take(p: SimPlayer, item: Array) -> String:
	if item[0] != "gun":
		if item[0] == "gloves":
			p.gloves = item[1]
		else:
			p.knife = item[1]
		sim.refresh_stats(p)
		return "new"
	var own: int = Rules.slot_of(p.weapons, item[1])
	var how: String = "new" if own < 0 else ("better" if int(item[2]) > int(p.weapons[own]["tier"]) else "spare")
	sim.give_weapon(p, item[1], item[2]) # fills up the ammo too
	return how

func on_use(p: SimPlayer, item: Dictionary) -> bool:
	if str(item.get("kind", "")) != "case":
		return false
	var id: String = str(item["id"])
	var k: Dictionary = sim.G["cases"].get(id, {})
	if k.get("s") == "idle":
		sim.ev("buy", {"pid": p.id, "what": str(item.get("crate", "stash")), "kind": "case"})
		open(p, id)
	elif k.get("s") == "wait" and (int(k["by"]) == p.id or k.get("shared", false)): # what is worth nothing to a friend, the prompt has refused
		_close(id, p, _take(p, k["item"]))
	else:
		return false
	return true

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "case":
		return false
	var id: Variant = m.get("id")
	if not id is String or not p.alive() or not sim.G["cases"].has(id):
		return true
	var k: Dictionary = sim.G["cases"][id]
	if k["s"] != "wait" or int(k["by"]) != p.id or sim.module("shop").call("_far", p, sim.grid.items[id]["pos"], 4.2):
		return true
	match str(m.get("do", "")):
		"no": _close(id, p, "no")
		"share":
			if not k.get("shared", false) and sim.players.values().any(func(q: SimPlayer) -> bool: return q != p and q.online):
				k["shared"] = true
				k["left"] = float(_cfg().get("wait", 25.0)) # they have to get here first
				sim.touch_state()
				sim.ev("case_shared", {"pid": p.id, "at": id, "item": k["item"]})
	return true

## Back after a lost connection while it was spinning: the reel goes on where it would be.
func join_events(p: SimPlayer) -> Array:
	for id: String in _rolls:
		var k: Dictionary = sim.G["cases"][id]
		if int(k["by"]) == p.id and k["s"] == "spin":
			return [{"t": "e", "k": "case", "gone": float(k["t"])}.merged(_rolls[id]["show"])]
	return []

func world_state(g: Dictionary) -> void:
	for id: String in g["cases"]:
		for f: String in ["t", "left"]:
			g["cases"][id][f] = snappedf(float(g["cases"][id][f]), 0.05)

## {cmd: "knife" | "gloves", w, next?}: put it on, or let my next case end on it. {cmd: "case", w, tier}: the same for a gun.
func dev(p: SimPlayer, m: Dictionary) -> bool:
	var cmd: String = str(m.get("cmd", ""))
	if not m.get("w") is String:
		return false
	var id: String = m["w"]
	if cmd == "case":
		if not Guns.def(id).is_empty():
			rig(p, "gun", id, int(m.get("tier", -1)))
		return true
	if not KINDS.has(cmd):
		return false
	if not data.get(KINDS[cmd], {}).has(id):
		return true
	if m.get("next", false):
		rig(p, cmd, id)
		return true
	p.set(cmd, id)
	sim.refresh_stats(p)
	sim.touch_state()
	return true
