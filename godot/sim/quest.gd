class_name QuestModule
extends SimModule
## The main quest as a step machine. Port of ../server/quest.js. What the steps are called, what is collected and
## which signs the dials show come from data/quest.json and the map's own `quest` block.
## 0 no power  1 find pieces, bring them to the shrine  2 kill near the shrine  3 dials  4 the way down is open  5 fight  6 won

var story: Dictionary = {}

func reset(_phase: String) -> void:
	story = Data.t("quest").duplicate(true)
	story.merge(_map_story(), true)
	var symbols: int = (story["symbols"] as Array).size()
	var clues: Array[int] = []
	var dials: Array[int] = []
	for i: int in int(story["dials"]):
		clues.append(sim.rng.randi() % symbols)
		dials.append((clues[i] + 1 + sim.rng.randi() % (symbols - 1)) % symbols)
	sim.G["quest"] = {
		"step": 0, "held": 0, "placed": 0, "need": _need(), "souls": 0, "soulsNeed": 25, "clues": clues, "dials": dials,
		"symbols": story["symbols"], "piece": story["piece"], "shrine": story["shrine"]["name"], "title": story["title"],
	}
	sim.G["runes"] = [] # the collectibles lying around; the wire keeps the old key

func on_start() -> void:
	# The house rule powers every machine before the first round. There
	# will be no poweron event from the lever in this game.
	if sim.G.get("power", false) and step() == 0:
		set_step(1)

## Only the keys we know: the block also holds spots. Dictionaries merge, so a map may change just a name.
func _map_story() -> Dictionary:
	var own: Dictionary = sim.grid.map.get("quest", {})
	var out: Dictionary = {}
	for k: String in story:
		if not own.has(k):
			continue
		if own[k] is Dictionary and story[k] is Dictionary:
			out[k] = (story[k] as Dictionary).merged(own[k], true)
		elif typeof(own[k]) == typeof(story[k]):
			out[k] = own[k]
	return out

func _need() -> int:
	var spots: int = (sim.grid.quest.get("runes", []) as Array).size()
	return clampi(int(story["piece"]["count"]), 1, maxi(1, spots))

func step() -> int:
	return int(sim.G["quest"].get("step", 0))

func fighting() -> bool:
	return step() == 5

func set_step(n: int) -> void:
	var q: Dictionary = sim.G["quest"]
	q["step"] = n
	match n:
		1:
			q["held"] = 0
			q["placed"] = 0
			var spots: Array = (sim.grid.quest.get("runes", []) as Array).duplicate()
			var out: Array = []
			while out.size() < _need() and not spots.is_empty():
				var s: Dictionary = spots.pop_at(sim.rng.randi() % spots.size())
				out.append({"id": str(s["id"]), "pos": s["pos"]})
			sim.G["runes"] = out
		2:
			sim.G["runes"] = []
			q["held"] = 0
			q["placed"] = _need()
			q["souls"] = 0
			q["soulsNeed"] = int(story["shrine"]["souls"]) + int(story["shrine"]["souls_per_player"]) * sim.active().size()
		4:
			sim.G["portal"]["cd"] = 0.0
	sim.touch_state()
	if n > 0:
		sim.ev("quest", {"step": n, "key": str(story["texts"].get(str(n), "")), "vars": _vars()})

func _vars() -> Dictionary:
	return {"n": _need(), "name": story["piece"]["name"], "many": story["piece"]["many"], "shrine": story["shrine"]["name"], "place": story["arena_name"]}

func on_event(k: String, _data: Dictionary) -> void:
	if k == "poweron" and step() == 0 and sim.G["phase"] == "play":
		set_step(1)

# ---- step 1 ----
func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "use" or not m.get("id") is String or sim.G["phase"] != "play" or p.down or p.dead:
		return false
	return take_piece(p, m["id"])

func take_piece(p: SimPlayer, id: String) -> bool:
	var list: Array = sim.G["runes"]
	for i: int in list.size():
		if list[i]["id"] != id:
			continue
		var at: Vector3 = list[i]["pos"]
		if step() == 1 and AiAttacks.flat(at, p.pos) <= float(story["piece"]["reach"]) and absf(at.y - p.pos.y) <= float(story["piece"]["high"]):
			list.remove_at(i)
			sim.G["quest"]["held"] = int(sim.G["quest"]["held"]) + 1
			sim.touch_state()
			sim.ev("rune", {"id": id, "by": p.id})
			sim.points(p, int(story["piece"]["points"]), "rune")
		return true
	return false

func on_use(p: SimPlayer, item: Dictionary) -> bool:
	match str(item.get("kind", "")):
		"shrine": _shrine(p)
		"dial": turn_dial(int(item.get("dial", 0)))
		_: return false
	return true

func _shrine(_p: SimPlayer) -> void:
	var q: Dictionary = sim.G["quest"]
	if step() == 6: # paid for by the shop: once more
		(sim.module("boss") as BossModule).start_fight()
		return
	if step() != 1 or int(q["held"]) <= 0:
		return
	q["placed"] = int(q["placed"]) + int(q["held"])
	q["held"] = 0
	sim.touch_state()
	if int(q["placed"]) >= int(q["need"]):
		set_step(2)
	else:
		sim.ev("quest", {"step": 1, "key": "quest_placed", "vars": {"n": q["placed"], "max": q["need"], "many": story["piece"]["many"]}})

# ---- step 2 ----
func on_kill(z: Zom, _p: SimPlayer, h: Hit) -> void:
	if step() != 2 or (h != null and h.quiet and h.how != "nuke"):
		return
	for it: Dictionary in sim.grid.items_of("shrine"):
		var at: Vector3 = it["pos"]
		if AiAttacks.flat(at, z.pos) > float(story["shrine"]["reach"]):
			continue
		var q: Dictionary = sim.G["quest"]
		q["souls"] = int(q["souls"]) + 1
		sim.touch_state(false)
		sim.ev("soul", {"from": z.pos, "to": at})
		if int(q["souls"]) >= int(q["soulsNeed"]):
			set_step(3)
		return

# ---- step 3 ----
func turn_dial(i: int) -> void:
	var q: Dictionary = sim.G["quest"]
	var dials: Array = q["dials"]
	if step() != 3 or i < 0 or i >= dials.size():
		return
	dials[i] = (int(dials[i]) + 1) % (story["symbols"] as Array).size()
	sim.touch_state()
	sim.ev("dial", {"i": i, "v": dials[i]})
	if dials == q["clues"]:
		set_step(4)

func dev(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "quest":
		return false
	var n: int = int(m.get("n", 1))
	var boss := sim.module("boss") as BossModule
	if n >= 5:
		boss.dev_jump(p, n)
	elif step() != 5:
		if not bool(sim.G["power"]):
			sim.G["power"] = true
			sim.ev("poweron", {"by": p.id})
		set_step(n)
	return true
