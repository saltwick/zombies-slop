extends SimModule
## Things you have to hold F at: valves and pump wheels. Rules.prompt says how long (`hold`); the time runs here, so nobody can be quicker than others,
## and everybody sees who is at it. Message {t: "crank", id, on}, event crank{pid, id, on, secs}. When it is done the thing is used like any other.

class Work:
	extends RefCounted
	var p: SimPlayer
	var id: String
	var t: float = 0.0
	var need: float

var _busy: Dictionary[int, Work] = {}

func reset(_phase: String) -> void:
	_busy.clear()

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if str(m.get("t", "")) != "crank":
		return false
	if m.get("on") != true:
		_stop(p)
		return true
	var id: String = str(m.get("id", "")) if m.get("id") is String else ""
	if _busy.has(p.id) and _busy[p.id].id == id or not sim.bucket(p, "crank", 4.0, 4.0):
		return true
	_stop(p)
	var need: float = _need(p, id)
	if need > 0.0:
		var w := Work.new()
		w.p = p
		w.id = id
		w.need = need
		_busy[p.id] = w
		sim.ev("crank", {"pid": p.id, "id": id, "on": true, "secs": need})
	return true

func join_events(_p: SimPlayer) -> Array:
	var out: Array = []
	for w: Work in _busy.values():
		out.append({"k": "crank", "pid": w.p.id, "id": w.id, "on": true, "secs": w.need - w.t})
	return out

func tick(dt: float) -> void:
	for pid: int in _busy.keys():
		var w: Work = _busy[pid]
		if _need(w.p, w.id) <= 0.0: # walked off, went down, somebody else was quicker
			_stop(w.p)
			continue
		w.t += dt
		if w.t >= w.need:
			w.p.mem["held"] = w.id
			sim.module("shop").call("use", w.p, w.id)
			w.p.mem.erase("held")
			_stop(w.p)

## Seconds this takes for this player right now, 0 = not possible.
func _need(p: SimPlayer, id: String) -> float:
	var it: Dictionary = sim.grid.items.get(id, {})
	if it.is_empty() or not p.alive() or not p.online or sim.G["phase"] != "play":
		return 0.0
	var shop: SimModule = sim.module("shop")
	if shop.call("_far", p, it["pos"], float(Data.row("economy", "use")["reach"])):
		return 0.0
	var q: Dictionary = Rules.prompt(it, sim.G, shop.call("row_of", p), Data.tables)
	return float(q.get("hold", 0.0)) if q.get("ok", false) else 0.0

func _stop(p: SimPlayer) -> void:
	if _busy.erase(p.id):
		sim.ev("crank", {"pid": p.id, "id": "", "on": false})

func on_down(p: SimPlayer) -> void:
	_stop(p)

func on_leave(p: SimPlayer) -> void:
	_stop(p)
