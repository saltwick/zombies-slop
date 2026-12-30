extends SimModule
## The side nonsense: the chair that pays while others work, the goose that takes bribes, the ducks and the toilet.
## Port of the chair / duck / bribe / flush parts of ../server/quest.js.

## A sitter has both hands on the armrests: these messages are swallowed.
const BLOCKED: Array[String] = ["card", "fire", "hit", "boom", "blade", "melee", "nade", "power", "cast", "gum", "flame", "shield"]

var data: Dictionary
var _song_end := 0.0

func setup() -> void:
	data = Data.tables

func _cfg(key: String) -> Dictionary:
	return data.get("economy", {}).get(key, {})

func _points(key: String, fallback: int) -> int:
	return int(_cfg("points").get(key, fallback))

func _mem(p: SimPlayer) -> Dictionary:
	return p.mem.get_or_add("silly", {"sit_t": 0.0, "chair_s": 0.0, "flush_t": 0.0})

func reset(_phase: String) -> void:
	_song_end = 0.0
	sim.G["chair"] = null
	sim.G["goose"] = 0
	sim.G["ducks"] = []

# ---- the chair ----
func seated(p: SimPlayer) -> bool:
	return sim.G.get("chair") != null and int(sim.G["chair"]) == p.id

func _chair_pos() -> Vector3:
	for id: String in sim.grid.items:
		if str(sim.grid.items[id].get("kind", "")) == "chair":
			return WorldState.vec(sim.grid.items[id].get("pos", sim.grid.items[id]))
	return Vector3.ZERO

func sit(p: SimPlayer) -> void:
	if sim.G.get("chair") != null:
		return
	sim.G["chair"] = p.id
	p.pos = _chair_pos()
	p.node = sim.grid.node_at(p.pos)
	p.reviving = -1
	_mem(p)["sit_t"] = sim.now + float(_cfg("chair").get("grace", 0.8))
	sim.ev("chair", {"pid": p.id, "on": true})
	sim.touch_state()

func stand(p: SimPlayer) -> void:
	if seated(p):
		_vacate(p.id)

func _vacate(id: int) -> void:
	sim.G["chair"] = null
	var p: SimPlayer = sim.players.get(id)
	if p != null:
		p.flags &= ~int(E.F["SIT"])
	sim.ev("chair", {"pid": id, "on": false})
	sim.touch_state()

func tick(dt: float) -> void:
	if sim.G.get("chair") == null:
		return
	var p: SimPlayer = sim.players.get(int(sim.G["chair"]))
	if p == null or not p.online or p.down or p.dead:
		_vacate(int(sim.G["chair"]))
		return
	var at: Vector3 = _chair_pos()
	if sim.now < float(_mem(p)["sit_t"]):
		p.pos = at # positions sent before the client knew it was seated
	elif Vector2(p.pos.x - at.x, p.pos.z - at.z).length() > float(_cfg("chair").get("leave_dist", 1.6)):
		_vacate(p.id)
		return
	_mem(p)["chair_s"] = float(_mem(p)["chair_s"]) + dt
	p.flags |= int(E.F["SIT"])

## The sitter is paid for every kill somebody else makes.
func on_kill(_z: Zom, p: SimPlayer, _h: Hit) -> void:
	if p == null or sim.G.get("chair") == null or int(sim.G["chair"]) == p.id:
		return
	var sitter: SimPlayer = sim.players.get(int(sim.G["chair"]))
	if sitter != null and sitter.online:
		sim.points(sitter, _points("chair", 20), "chair")

func on_player_damage(p: SimPlayer, amount: float, _from: Vector3, _tags: PackedStringArray) -> float:
	stand(p)
	return amount

func on_down(p: SimPlayer) -> void:
	stand(p)

func on_teleport(p: SimPlayer, _pos: Vector3) -> void:
	stand(p)

func before_message(p: SimPlayer, m: Dictionary) -> bool:
	return BLOCKED.has(str(m.get("t", ""))) and seated(p)

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "duck":
		return false
	if m.get("id") is String:
		duck(p, m["id"])
	return true

func player_row(p: SimPlayer, row: Dictionary) -> void:
	row["chair"] = roundi(float(p.mem.get("silly", {}).get("chair_s", 0.0)))

# ---- goose, ducks, toilet ----
func on_use(p: SimPlayer, item: Dictionary) -> bool:
	match str(item.get("kind", "")):
		"chair":
			if seated(p):
				stand(p)
			else:
				sit(p)
		"goose":
			_bribe(p)
		"toilet":
			_flush(p)
		_:
			return false
	return true

func _bribe(p: SimPlayer) -> void:
	var needed: int = int(_cfg("goose").get("bribes", 3))
	if int(sim.G["goose"]) < needed:
		sim.G["goose"] = int(sim.G["goose"]) + 1
		var offers: SimModule = sim.module("offers")
		if int(sim.G["goose"]) == needed and offers != null:
			offers.call("offer", p, "goose", float(_cfg("offers").get("gift_time", 60.0)))
			sim.toast_all("prompt_goose_gift", {"name": p.name})
	sim.ev("goose", {"n": sim.G["goose"], "by": p.id})
	sim.touch_state()

func duck_ids() -> Array:
	var out: Array = []
	for d: Variant in sim.grid.quest.get("ducks", []):
		out.append(str((d as Dictionary).get("id", "")))
	return out

## A rubber duck was shot.
func duck(p: SimPlayer, id: String) -> void:
	var ids: Array = duck_ids()
	if p.dead or not ids.has(id) or sim.G["ducks"].has(id):
		return
	sim.G["ducks"].append(id)
	if sim.G["ducks"].size() == 3:
		_song_end = sim.now + 60.0
	sim.ev("duck", {"id": id, "n": sim.G["ducks"].size(), "by": p.id})
	sim.points(p, _points("duck", 100), "duck", true)
	if sim.G["ducks"].size() == ids.size():
		for q: SimPlayer in sim.active():
			sim.points(q, _points("ducks_all", 2000), "ducks", true)
		sim.toast_all("prompt_ducks_done", {"n": _points("ducks_all", 2000)})
	sim.touch_state()

func world_state(g: Dictionary) -> void:
	if _song_end > sim.now:
		g["duckSong"] = _song_end - sim.now

func _flush(p: SimPlayer) -> void:
	var cfg: Dictionary = _cfg("toilet")
	var mem: Dictionary = _mem(p)
	sim.ev("toilet", {"by": p.id})
	if sim.now < float(mem["flush_t"]):
		sim.toast(p, "prompt_toilet_refill")
		return
	mem["flush_t"] = sim.now + float(cfg.get("cooldown", 25.0))
	var odds: Dictionary = cfg.get("odds", {})
	var r: float = sim.rng.randf()
	var edge: float = float(odds.get("points", 0.2))
	if r < edge:
		var found: int = _points("toilet", 250)
		sim.points(p, found, "toilet", true)
		sim.toast(p, "prompt_toilet_points", {"n": found})
		return
	edge += float(odds.get("drop", 0.1))
	if r < edge:
		sim.drop_at(str(sim.pick(cfg.get("drops", ["maxammo"]))), p.pos)
		sim.toast(p, "prompt_toilet_drop")
		return
	edge += float(odds.get("firesale", 0.1))
	if r < edge:
		var drops: SimModule = sim.module("drops")
		if drops != null:
			drops.call("collect", "firesale", p)
		sim.toast_all("prompt_toilet_firesale")
		return
	edge += float(odds.get("tenant", 0.1))
	if r < edge and not sim.hold_rounds:
		var rounds: SimModule = sim.module("rounds")
		if rounds != null and float(sim.G.get("inter", 0.0)) <= 0.0:
			rounds.call("cut_in", "runner")
		sim.toast(p, "prompt_toilet_tenant")
		return
	sim.toast(p, "prompt_flush")
