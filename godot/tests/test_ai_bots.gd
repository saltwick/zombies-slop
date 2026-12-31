extends TestCase
## Six rounds with real bots: every round ends and no zombie hangs about forever.

const Rig := preload("res://tests/ai_rig.gd")
const TOO_OLD := 150.0 # seconds; a round of the bots takes about a minute

func _game(map: String, game_seed: int) -> int:
	var r := Rig.new(map, 0, game_seed)
	for i: int in 4:
		r.sim.add_bot()
	r.sim.module("bots").set("alone", true)
	r.sim.module("bots").set("aim", 0.12) # good shots kill everything in the windows, then nobody walks
	r.sim.start()
	r.sim.hold_rounds = false
	for p: SimPlayer in r.sim.active():
		p.god = true # about the zombies, not about how well bots survive
	var oldest := [0.0, ""]
	var swings := [0]
	var done: bool = r.until(900.0, func() -> bool:
		for z: Zom in r.sim.zombies.values():
			swings[0] += 1 if not z.atk.is_empty() else 0
			if r.sim.now - z.born > oldest[0]:
				oldest[0] = r.sim.now - z.born
				oldest[1] = "%s in round %s at %s, state %d" % [z.ty, r.sim.G["round"], z.pos, z.state]
		return int(r.sim.G["round"]) >= 7 or r.sim.G["phase"] != "play")
	ok(done and int(r.sim.G["round"]) >= 7, "%s: stuck in round %s after %d s, %d zombies" % [map, r.sim.G["round"], int(r.sim.now), r.sim.zombies.size()])
	ok(oldest[0] < TOO_OLD, "%s: %.0f s old: %s" % [map, oldest[0], oldest[1]])
	print("      %s: 6 rounds in %d s of game time, oldest zombie %.0f s (%s), %.2f ms per tick for the brains" % [map, int(r.sim.now), oldest[0], oldest[1], r.total / 1000.0 / maxi(1, r.ticks)])
	r.done()
	return swings[0]

## Include round six, when the runners put pressure on bots with the free first spell.
## Keep the same contact rate (40 ticks per round), averaged across the same five seeds.
func _games(map: String) -> void:
	var sum: int = 0
	for game_seed: int in [1234, 5, 6, 7, 8]:
		sum += _game(map, game_seed)
	print("      %s: %d ticks of swings a game" % [map, sum / 5])
	ok(sum / 5 > 6 * 40, "%s: zombies hardly ever got to anybody (%d ticks of swings a game)" % [map, sum / 5])

func test_bots_classic() -> void:
	_games("classic")

func test_bots_big() -> void:
	_games("big")
