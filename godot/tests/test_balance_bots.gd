extends TestCase
## The balance bots (tests/balance/, docs/BALANCE.md): a short game has to work, and the same seed has to give the same game, or comparing two runs means nothing.

const Game := preload("res://tests/balance/balance_game.gd")
const ROUNDS := 3

func _play(seed_: int) -> Dictionary:
	var game := Game.new({"map": "classic", "difficulty": "normal", "seed": seed_, "players": 2, "skill": "average", "plans": ["wall", "ice"], "rounds": ROUNDS})
	var out: Dictionary = game.play()
	game.done()
	out.erase("ms") # the only thing that may differ
	return out

func test_same_seed_same_game() -> void:
	var a: Dictionary = _play(4)
	var b: Dictionary = _play(4)
	eq(JSON.stringify(a), JSON.stringify(b), "seed 4 twice")
	ok(JSON.stringify(a) != JSON.stringify(_play(5)), "another seed is another game")

func test_bots_play() -> void:
	var a: Dictionary = _play(4)
	eq(a["why"], "limit", "two average bots get through %d rounds" % ROUNDS)
	ok((a["rounds"] as Array).size() >= ROUNDS, "every round is counted")
	for who: Dictionary in a["people"]:
		ok(int(who["kills"]) > 5, "%s shoots" % who["plan"])
		ok(int(who["spent"].values().reduce(func(x: float, y: float) -> float: return x + y, 0.0) if who["spent"] is Dictionary else who["spent"]) > 0, "%s buys" % who["plan"])

## Damage and speed used to stop growing at round 50, and a third of the bot games never ended.
func test_late_rounds_keep_growing() -> void:
	for preset: String in ["casual", "normal", "overtime"]:
		var d: Difficulty = Difficulty.make(preset)
		ok(d.zombie_dmg(40) > d.zombie_dmg(25) * 1.3, "%s: hits get harder after round 25" % preset)

func test_camp_reachable_without_buying_another_door() -> void:
	for id: String in ["classic", "big", "resort"]:
		var game := Game.new({"map": id, "difficulty": "normal", "seed": 1, "players": 1, "skill": "average", "plans": ["wall"]})
		var ways: RefCounted = game.team["ways"]
		var sim := game.sim
		var path: Array = ["d_pool", "d_kitchen", "d_pump_e", "d_arcade"] if id == "resort" else ["d_court"] if id == "classic" else ["d_pier"]
		for gate: String in [""] + path:
			if gate != "":
				sim.grid.set_open(gate)
				sim.nav.refresh()
				ways.sync()
			var route: Dictionary = ways.route(sim.grid.spawn_node, {ways.camp: true})
			ok(not route.is_empty() and route.doors.is_empty(), "%s: cannot get to %s after %s" % [id, sim.grid.node_room(ways.camp), gate])
		game.done()
