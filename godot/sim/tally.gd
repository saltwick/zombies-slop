extends SimModule
## Counts what the prizes at the end ask about (ui/screens/awards.gd). Only counts: nothing in the game reads it.

const EVENTS := {"door": ["doors", "by"], "board": ["boards", "by"], "goose": ["goose", "by"], "toilet": ["flushes", "by"], "blip": ["blips", "pid"]}
const NAMES: Array[String] = ["melee", "doors", "boards", "boxes", "flushes", "blips", "slides", "goose", "spent"]

func _mem(p: SimPlayer) -> Dictionary:
	return p.mem.get_or_add("tally", {})

func _add(p: SimPlayer, stat: String, n: int = 1) -> void:
	if p != null:
		var m: Dictionary = _mem(p)
		m[stat] = int(m.get(stat, 0)) + n

func on_event(k: String, data: Dictionary) -> void:
	if EVENTS.has(k):
		_add(sim.players.get(int(data.get(EVENTS[k][1], 0))), EVENTS[k][0])
	elif k == "buy" and str(data.get("what", "")) == "box":
		_add(sim.players.get(int(data["pid"])), "boxes")

func on_kill(_z: Zom, p: SimPlayer, h: Hit) -> void:
	if h.how == "melee":
		_add(p, "melee")

func tick(_dt: float) -> void:
	for p: SimPlayer in sim.standing():
		var now: bool = p.flags & int(E.F["SLIDE"]) != 0
		if now and not _mem(p).get("sliding", false):
			_add(p, "slides")
		_mem(p)["sliding"] = now

## sim.pay tells me.
func paid(p: SimPlayer, n: int) -> void:
	_add(p, "spent", n)

func player_row(p: SimPlayer, row: Dictionary) -> void:
	if sim.G["phase"] == "over":
		for stat: String in NAMES:
			row[stat] = int(_mem(p).get(stat, 0))
