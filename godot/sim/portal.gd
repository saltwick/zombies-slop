class_name PortalModule
extends SimModule
## The way down: short trips to the machine room, the way into and out of the boss arena.
## Rooms down there are a world of their own: zombies inside and players outside do not see each other.

var trip: bool = false
var _c: Dictionary
var _z: ZombiesModule

func setup() -> void:
	_c = Data.t("quest")["trip"]
	_z = sim.module("zombies") as ZombiesModule

func reset(_phase: String) -> void:
	trip = false
	sim.G["portal"] = {"cd": 0.0, "inside": 0.0}

func below(p: SimPlayer) -> bool:
	return _z.map.away(p.node)

func can_target(p: SimPlayer, z: Zom) -> bool:
	return _z.map.away(p.node) == _z.map.away(z.node)

func _quest_step() -> int:
	return int((sim.G["quest"] as Dictionary).get("step", 0))

func on_use(p: SimPlayer, item: Dictionary) -> bool:
	match str(item.get("kind", "")):
		"portal":
			match _quest_step():
				4: (sim.module("boss") as BossModule).start_fight()
				5: pass
				_:
					if not trip:
						trip = true
						sim.G["portal"]["inside"] = float(_c["secs"])
					go_down(p, p.id, "forge")
					p.safe_t = maxf(p.safe_t, sim.now + float(_c["safe"]))
		"exit":
			go_up(p, p.id)
		_:
			return false
	return true

## which: "arena" for the fight, "forge" for the machine room.
func go_down(p: SimPlayer, i: int, which: String) -> void:
	var list: Array = sim.grid.spawns.get(which, [])
	if list.is_empty():
		push_warning("map has no %s spawns" % which)
		return
	sim.teleport(p, list[i % list.size()], 0.0)

func go_up(p: SimPlayer, i: int) -> void:
	p.safe_t = maxf(p.safe_t, sim.now + float(_c["safe"]))
	var doors: Array[Dictionary] = sim.grid.items_of("portal")
	if doors.is_empty():
		var s: Dictionary = sim.player_spawn(i)
		sim.teleport(p, s["pos"], s["yaw"])
		return
	var it: Dictionary = doors[0]
	var f: Vector3 = it["facing"]
	var side := Vector3(f.z, 0.0, -f.x)
	var at: Vector3 = (it["pos"] as Vector3) + f * 2.4 + side * ((i % 8 - 3) * 1.1)
	if sim.grid.blocked(at, 0.4):
		at = sim.grid.free_spot(it["stand"], 0.4)
	at.y = sim.grid.floor_at(at)
	sim.teleport(p, at, atan2(-f.x, -f.z)) # facing away from it

func everybody_up() -> void:
	var i: int = 0
	for p: SimPlayer in sim.players.values():
		if below(p):
			go_up(p, i)
			i += 1

func tick(dt: float) -> void:
	var g: Dictionary = sim.G["portal"]
	if float(g["cd"]) > 0.0:
		g["cd"] = maxf(0.0, float(g["cd"]) - dt)
		if float(g["cd"]) <= 0.0:
			sim.touch_state()
	if not trip:
		return
	g["inside"] = float(g["inside"]) - dt
	var some: bool = false
	for p: SimPlayer in sim.active():
		some = some or below(p)
	if float(g["inside"]) <= 0.0 or not some:
		end_trip()

func end_trip() -> void:
	trip = false
	sim.G["portal"]["inside"] = 0.0
	sim.G["portal"]["cd"] = float(_c["cooldown"])
	sim.touch_state()
	everybody_up()
	var rounds: SimModule = sim.module("rounds")
	for z: Zom in sim.zombies.values(): # whoever is left behind down there comes again upstairs
		if _z.map.away(z.node) and not z.big:
			sim.remove_zombie(z)
			if rounds != null:
				rounds.call("give_back", z.ty)

## Somebody reconnects: is the place where they were not where they belong any more?
func moved_on(p: SimPlayer) -> bool:
	return not p.dead if _quest_step() == 5 else below(p) and not trip

## Back in the middle of a trip that is over, or of the fight: put them where they belong.
func respawn_at(_p: SimPlayer, i: int) -> Dictionary:
	if _quest_step() != 5:
		return {}
	var list: Array = sim.grid.spawns.get("arena", [])
	return {} if list.is_empty() else {"pos": list[i % list.size()], "yaw": 0.0}
