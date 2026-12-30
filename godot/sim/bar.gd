extends SimModule
## The bar: one drink on offer at a time, the same for everybody. Buying it turns the bar to another one (never one of the last two).
## A drink is an effect source ("drink:<id>") with an end time. The same drink again starts its time anew. Different drinks work side by side,
## at most economy.json bar.most of them: one more pushes out the one with the least time left. Time runs on while down; dying ends them.
## Any map item of kind "bar" is a bar. State g.bar {item id: {drink, turn: seconds until it serves again}}, own drinks in the player row: `drinks` [[id, seconds left]], -1 = until the round ends.
## Events: buy{kind: "bar", what} and bar{id, pid, drink, next}; drink_end{pid, drink} for the player alone.

const FOREVER := INF
var _last: Dictionary = {}       # item id -> the drinks served before this one, newest last

func _cfg() -> Dictionary:
	return Data.t("economy").get("bar", {})

func reset(_phase: String) -> void:
	_last.clear()
	var bars: Dictionary = {}
	for id: String in sim.grid.items:
		if str(sim.grid.items[id].get("kind", "")) == "bar":
			bars[id] = {"drink": _next(id, ""), "turn": 0.0}
	sim.G["bar"] = bars

## Another drink than the last two.
func _next(id: String, now: String) -> String:
	var old: Array = _last.get_or_add(id, [])
	if now != "":
		old.append(now)
		while old.size() > 2:
			old.pop_front()
	var pool: Array = Data.t("drinks").keys().filter(func(k: String) -> bool: return not old.has(k))
	return str(sim.pick(pool)) if not pool.is_empty() else now

func _mine(p: SimPlayer) -> Dictionary: # drink id -> end time
	return p.mem.get("drinks", {})

func effect_sources(p: SimPlayer) -> Array[String]:
	var out: Array[String] = []
	for id: String in _mine(p):
		out.append("drink:" + id)
	return out

func on_use(p: SimPlayer, item: Dictionary) -> bool:
	if str(item.get("kind", "")) != "bar":
		return false
	var id: String = str(item["id"])
	var b: Dictionary = sim.G["bar"].get(id, {})
	if b.is_empty():
		return false
	var got: String = str(b["drink"])
	sim.ev("buy", {"pid": p.id, "what": got, "kind": "bar"})
	drink(p, got)
	b["drink"] = _next(id, got)
	b["turn"] = float(_cfg().get("turn", 1.8)) # nobody pays for the wrong glass while it goes round
	sim.ev("bar", {"id": id, "pid": p.id, "drink": got, "next": b["drink"]})
	return true

func drink(p: SimPlayer, id: String) -> void:
	var row: Dictionary = Data.row("drinks", id)
	if row.is_empty():
		return
	var mine: Dictionary = p.mem.get_or_add("drinks", {})
	mine[id] = sim.now + float(row["secs"]) if float(row.get("secs", 0.0)) > 0.0 else FOREVER
	while mine.size() > int(_cfg().get("most", 2)):
		var first: String = ""
		for k: String in mine:
			if k != id and (first == "" or float(mine[k]) < float(mine[first])):
				first = k
		mine.erase(first)
	sim.refresh_stats(p)

func tick(dt: float) -> void:
	for id: String in sim.G["bar"]:
		var b: Dictionary = sim.G["bar"][id]
		if float(b["turn"]) > 0.0:
			b["turn"] = maxf(0.0, float(b["turn"]) - dt)
			if float(b["turn"]) <= 0.0:
				sim.touch_state()
	for p: SimPlayer in sim.players.values():
		for id: String in _mine(p).keys():
			if sim.now >= float(_mine(p)[id]):
				_end(p, id)

func _end(p: SimPlayer, id: String) -> void:
	_mine(p).erase(id)
	sim.ev_to(p, "drink_end", {"pid": p.id, "drink": id})
	sim.refresh_stats(p)

func on_round_end(_n: int) -> void:
	for p: SimPlayer in sim.players.values():
		for id: String in _mine(p).keys():
			if is_inf(float(_mine(p)[id])):
				_end(p, id)

func on_player_death(p: SimPlayer) -> void:
	if not _mine(p).is_empty():
		p.mem.erase("drinks")
		sim.refresh_stats(p)

func player_row(p: SimPlayer, row: Dictionary) -> void:
	var list: Array = []
	for id: String in _mine(p):
		var end: float = float(_mine(p)[id])
		list.append([id, -1.0 if is_inf(end) else snappedf(maxf(0.0, end - sim.now), 0.1)])
	row["drinks"] = list

## {cmd: "drink", id} puts a drink on every bar, no id: turns to the next one. with `now` I drink it at once.
func dev(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("cmd", "")) != "drink":
		return false
	var want: String = str(m.get("id", ""))
	if want != "" and Data.row("drinks", want).is_empty():
		return true
	if m.get("now", false) == true and want != "":
		drink(p, want)
		return true
	for id: String in sim.G["bar"]:
		var b: Dictionary = sim.G["bar"][id]
		b["drink"] = want if want != "" else _next(id, str(b["drink"]))
		b["turn"] = 0.0
	return true
