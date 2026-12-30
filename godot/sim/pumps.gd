extends SimModule
## Machines that have to be started once per game before the things they feed work (data/pumps.json). G.pumps[item id] = true while it runs.

func reset(_phase: String) -> void:
	var on: Dictionary = {}
	for it: Dictionary in sim.grid.items_of("pump"):
		on[it["id"]] = false
	sim.G["pumps"] = on

func on_use(p: SimPlayer, item: Dictionary) -> bool:
	if item.get("kind") != "pump":
		return false
	start(str(item["id"]), p)
	return true

func start(id: String, p: SimPlayer) -> void:
	if sim.G["pumps"].get(id, true):
		return
	sim.G["pumps"][id] = true
	sim.touch_state()
	sim.ev("pump", {"id": id, "pid": p.id if p != null else 0})
	sim.toast_all("events.pump_" + str(sim.grid.items[id].get("pump", "")), {"name": p.name if p != null else ""})

## {cmd: "pumps"}: both run. {cmd: "pumps", on: false}: back to the start of the game.
func dev(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "pumps":
		return false
	for id: String in sim.G["pumps"].keys():
		if m.get("on", true):
			start(id, p)
		else:
			sim.G["pumps"][id] = false
	sim.touch_state()
	return true
