class_name SimModules
extends RefCounted
## The list of features. OPEN file: add your line, touch nothing else. Order = tick order.

static func all() -> Array[GDScript]:
	var list: Array[GDScript] = []
	for path: String in [
		"res://sim/status.gd",
		"res://sim/players.gd",
		"res://sim/surfaces.gd",
		"res://sim/rounds.gd",
		"res://sim/bots.gd",
		"res://sim/combat.gd",
		"res://sim/hooks.gd",
		"res://sim/quests.gd",
		"res://sim/summons.gd",
		"res://sim/silly.gd",
		"res://sim/tally.gd",
		"res://sim/shop.gd",
		"res://sim/box.gd",
		"res://sim/drops.gd",
		"res://sim/crates.gd",
		"res://sim/offers.gd",
		"res://sim/bar.gd",
		"res://sim/slots.gd",
		"res://sim/gum.gd",
		"res://sim/lid.gd",
		"res://sim/flame.gd",
		"res://sim/cold_ray.gd",
		"res://sim/wonder.gd",
		"res://sim/ice_ride.gd",
		"res://sim/springs.gd",
		"res://sim/slides.gd", # before the brains too: it has the zombies inside a tube
		"res://sim/currents.gd", # before the brains: they decide from where the water left them
		"res://sim/hold_use.gd",
		"res://sim/pumps.gd",
		"res://sim/surges.gd", # before the brains too: whom the wave has, does not think
		"res://sim/zombies.gd", # brains first: the special types register with it
		"res://sim/spawner.gd",
		"res://sim/dummy.gd",
		"res://sim/llama.gd",
		"res://sim/boss.gd",
		"res://sim/cards.gd", # final card damage caps after the boss adjusts a hit
		"res://sim/portal.gd",
		"res://sim/quest.gd",
		"res://sim/perks.gd",
		"res://sim/bench.gd",
		"res://sim/gun_wash.gd",
		"res://sim/glowups.gd", # after rounds: it makes the break longer
		"res://sim/ice_walls.gd", # after the brains: it stops, lifts and lets them hit
		"res://sim/abilities.gd", # after zombies and ice_ride: it moves what they moved
		"res://sim/blip.gd",
		"res://sim/altars.gd",
		"res://sim/stations.gd",
		"res://sim/dev_tools.gd", # last: a feature module with the same dev command wins
	]:
		list.append(load(path) as GDScript)
	return list
