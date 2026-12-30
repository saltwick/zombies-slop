extends TestCase
## Bugs the screen tour found (docs/TOUR.md).

func _at(id: int, type: String, pos: Vector3) -> ZView:
	var z := ZView.new()
	z.id = id
	z.type = type
	z.pos = pos
	z.height = float(Data.row("zombies", type).get("height", 1.8))
	return z

func test_client_stomp_finds_the_small_one_under_the_feet() -> void:
	var walker: ZView = _at(1, "walker", Vector3(4, 0, 4))
	eq(Weapons.under_feet({1: walker}, Vector3(4.3, 1.1, 4)), 1, "the top of a jump above a walker")
	eq(Weapons.under_feet({1: walker}, Vector3(4, 0, 4)), -1, "standing inside one is no stomp")
	eq(Weapons.under_feet({1: walker}, Vector3(7, 1.1, 4)), -1, "too far to the side")
	eq(Weapons.under_feet({2: _at(2, "brute", Vector3(4, 0, 4))}, Vector3(4, 1.6, 4)), -1, "big ones are not stomped")

func test_client_buffs_reach_speed_and_guns() -> void:
	var r := FxKit.new(1)
	(r.sim.module("glowups") as Glowups).take(r.p, "jump_start")
	Buffs.give(r.sim, r.p, "t_speed", "glow:jump_start", "", {"stat": "move_speed", "mul": 1.3, "secs": 3})
	var gun: Dictionary = Guns.fresh("bigiron", Guns.EPIC)
	gun.merge({"pap": true, "sig": true}, true)
	r.p.weapons.append(gun)
	r.sim.refresh_stats(r.p)
	Buffs.give(r.sim, r.p, "t_pierce", "sig:bigiron", "bigiron", {"stat": "pierce", "add": 20, "secs": 3, "bound": true})
	var rows: Array = Buffs.rows(r.sim, r.p)
	var mine := Stats.new()
	ok(mine.sync_buffs(rows), "something new")
	near(mine.value("move_speed", 5.0), 6.5, 0.01, "speed buff counts")
	eq(mine.value("pierce", 3.0), 3.0, "a gun's buff does not count for the body")
	ok(not mine.sync_buffs(rows), "the same rows again change nothing")
	var iron: WeaponSlot = WeaponSlot.make(Guns.fresh("bigiron"), [], rows)
	eq(iron.pierce, 23, "the gun it is bound to goes through everybody")
	eq(WeaponSlot.make(Guns.fresh("pistol"), [], rows).pierce, 1, "another gun does not")
	iron.refresh(Guns.fresh("bigiron"), [], [])
	eq(iron.pierce, 3, "gone when the buff is gone")
	ok(mine.sync_buffs([]) and mine.value("move_speed", 5.0) == 5.0, "and so is the speed")
	r.done()

## Deep into a game the bees take a share of a life instead of their own damage. The gun has to stay on those hits.
func test_share_damage_kills_still_feed_the_gun() -> void:
	var r := FxKit.new(1)
	var gun: Dictionary = Guns.fresh("bees")
	gun["mods"] = ["vampire"]
	r.p.weapons.append(gun)
	r.p.cur = r.p.weapons.size() - 1
	r.sim.refresh_stats(r.p)
	r.p.god = false
	var z: Zom = r.dummy(r.p.pos + Vector3(0, 0, -5), 20000.0)
	r.sim.module("wonder").call("fire", r.p, z.chest(), gun)
	var jump: float = 0.0 # health also comes back by itself, so look at the step it dies in
	for i: int in 120:
		r.p.hp = 40.0
		r.run(0.05)
		if z.gone:
			jump = r.p.hp - 40.0
			break
	ok(z.gone, "the swarm finishes it")
	ok(jump >= 7.9, "and the kill healed at once: %.1f" % jump)
	r.done()
