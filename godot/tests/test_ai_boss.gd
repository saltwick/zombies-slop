extends TestCase
## THE ROTFATHER and LLAMAGEDDON from start to finish with a scripted gun.

const Rig := preload("res://tests/ai_rig.gd")

func _shoot(r: Rig, p: SimPlayer, z: Zom, dps: float) -> void:
	if z != null and not z.gone:
		r.sim.hit(Hit.make(z, p, dps * Rig.DT, ["bullet"], "gun"))

func test_full_fight() -> void:
	var r := Rig.new("classic", 2, 21)
	r.sim.G["round"] = 10
	r.sim.G["power"] = true
	var boss := r.sim.module("boss") as BossModule
	var quest := r.sim.module("quest") as QuestModule
	quest.set_step(4)
	r.step(5)
	(r.sim.module("portal") as PortalModule).on_use(r.player(), {"kind": "portal", "id": "portal"})
	eq(quest.step(), 5, "quest step")
	ok(boss.up(), "boss is there")
	for p: SimPlayer in r.sim.active():
		ok(r.z.map.away(p.node), "player %d was not taken along: %s" % [p.id, p.pos])
		p.god = true
	var stages: Dictionary = {}
	var hearts: int = 0
	var t0: float = r.sim.now
	var most: int = 0
	var first_hp: float = boss.boss.max_hp
	while quest.step() == 5 and r.sim.now - t0 < 420.0:
		r.step()
		if not boss.up():
			break
		stages[boss.stage] = r.sim.now - t0
		most = maxi(most, r.sim.zombies.size())
		var target: Zom = boss.boss
		for z: Zom in r.sim.zombies.values():
			if z.ty == "heart":
				target = z
		for i: int in 2:
			var p: SimPlayer = r.player(i)
			_shoot(r, p, target, first_hp / 55.0)
			for z: Zom in r.sim.near(p.pos, 4.0): # and keeps the small fry off
				if not z.big:
					_shoot(r, p, z, 2000.0)
			if r.ticks % 20 == 0: # keeps running in circles
				var a: float = r.sim.now * 0.5 + i * PI
				r.move(p, boss.middle + Vector3(sin(a), 0, cos(a)) * 9.0)
	eq(quest.step(), 6, "won after %.0f s" % (r.sim.now - t0))
	ok(stages.has(1) and stages.has(2) and stages.has(3), "stages seen: %s" % [stages.keys()])
	for a: String in ["rise", "stage", "hearts", "shieldoff", "die", "wave", "stomp", "charge", "scream", "throw"]:
		ok(r.count("boss", a) > 0, "no '%s' during the fight" % a)
	ok(r.count("win") == 1, "win event")
	ok(r.sim.G["boss"] == null and not r.sim.hold_rounds, "the world goes on")
	print("      fight: %.0f s, stages end at %s, at most %d zombies, %d attacks" % [r.sim.now - t0, stages.values().map(func(v: float) -> int: return int(v)), most, r.count("boss")])
	r.step(200)
	for p: SimPlayer in r.sim.active():
		ok(not r.z.map.away(p.node), "player %d is still down there" % p.id)
	r.done()

func test_every_attack_hurts() -> void:
	for move: String in ["wave", "circles", "throw", "charge", "sweep", "pull", "rain", "scream"]:
		var r := Rig.new("classic", 1, 3)
		var p: SimPlayer = r.player()
		r.sim.G["round"] = 1
		var boss := r.sim.module("boss") as BossModule
		boss.start_fight()
		boss.boss.state = E.ZS.CHASE
		boss.boss.rise_t = 0.0
		boss._add_t = INF
		boss.moves.next = 0.0
		boss.moves.force = move
		p.safe_t = 0.0
		r.move(p, boss.middle + Vector3(6.5, 0, 0) if move != "pull" else boss.boss.pos + Vector3(3.0, 0, 0))
		var hp := 100000.0
		p.hp = hp
		p.max_hp = hp
		r.step(100)
		if move == "scream":
			ok(r.count("drain") > 0, "scream drains nobody")
		else:
			ok(p.hp < hp, "%s never hurt somebody who stands still" % move)
		r.done()

func test_soak_and_shield() -> void:
	var r := Rig.new("classic", 1, 3)
	r.player().god = true
	var boss := r.sim.module("boss") as BossModule
	boss.start_fight()
	var z: Zom = boss.boss
	r.sim.hit(Hit.make(z, r.player(), 1000.0, ["bullet"]))
	eq(z.hp, z.max_hp, "hp while he rises")
	r.step(110)
	boss._add_t = INF
	r.sim.hit(Hit.make(z, r.player(), z.max_hp, ["bullet"]))
	var lost: float = (z.max_hp - z.hp) / z.max_hp
	near(lost, 1.0 / 32.0 + (31.0 / 32.0) * 0.12, 0.01, "one huge hit takes only a slice")
	r.step(25)
	z.hp = z.max_hp * 0.5
	r.step(2)
	ok(boss.hearts_left() >= 2, "hearts at half health: %d" % boss.hearts_left())
	var hp: float = z.hp
	r.sim.hit(Hit.make(z, r.player(), 5000.0, ["bullet"]))
	eq(z.hp, hp, "hp behind the hearts")
	for h: Zom in r.sim.zombies.values():
		if h.ty == "heart":
			r.sim.kill(h, r.player(), null)
	r.step(2)
	eq(r.count("boss", "shieldoff"), 1, "shieldoff")
	ok(z.stun_t > r.sim.now + 3.0, "stunned")
	r.done()

## Found by the balance bots: wedged behind the courtyard furniture it spat over the wall for minutes, out of everybody's sight.
func test_llama_does_not_stay_wedged() -> void:
	var r := Rig.new("classic", 2, 9)
	r.open_all()
	r.sim.G["round"] = 17
	for i: int in 2:
		r.player(i).god = true
		r.move(r.player(i), Vector3(45.0 + i, 0.0, 51.0))
	var m := r.sim.module("llama") as LlamaModule
	var z: Zom = m.spawn()
	var at := Vector3(36.4, 0.0, 33.2)
	r.step(20 * 3)
	var free: bool = false
	for i: int in 20 * 30:
		if not free:
			z.pos = at   # something holds it here
			z.node = r.sim.grid.node_at(at)
		r.step(1)
		free = free or AiAttacks.flat(z.pos, at) > 4.0
		if free:
			break
	ok(free, "still at %s" % z.pos)
	r.done()

func test_llama() -> void:
	var r := Rig.new("classic", 2, 9)
	r.open_all()
	r.sim.G["round"] = 7
	r.put(r.player(0), 18, 20)
	r.put(r.player(1), 26, 18)
	var m := r.sim.module("llama") as LlamaModule
	var z: Zom = m.spawn()
	ok(z != null and z.max_hp > 5000.0, "hp %s" % (z.max_hp if z != null else 0.0))
	for p: SimPlayer in r.sim.active():
		p.hp = 100000.0
		p.max_hp = p.hp
	r.step(20 * 20)
	var seen: int = 0
	for a: String in ["stomp", "spit", "charge"]:
		seen += 1 if r.count("llama", a) > 0 else 0
	ok(seen >= 2, "only %d kinds of attack in 20 s" % seen)
	ok(r.player(0).hp < 100000.0 or r.player(1).hp < 100000.0, "it hurt nobody")
	var before: int = r.player(0).points
	z.hp = 1.0
	r.sim.hit(Hit.make(z, r.player(0), 100.0, ["bullet"]))
	ok(z.gone and r.player(0).points >= before + 1000, "reward")
	ok((r.sim.G["drops"] as Array).size() >= 3, "loot: %s" % [r.sim.G["drops"]])
	ok(r.sim.G["boss"] == null, "bar gone")
	r.done()
