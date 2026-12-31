extends TestCase
## The pictures of the twelve spells: every one is drawn through the real keys and gives back what it borrowed (props, orbs, jets, lamps), and the breath of
## Ice Patch becomes the ribbon of the slide without a gap.

const TWELVE: Array[String] = ["fireball", "firewall", "frost_shot", "ice_wall", "chain_lightning", "thunder", "smite", "halo", "toon_trouble", "pocket_hole", "ward", "bubble"]

var rig: SpellRig

func _start() -> void:
	await tree.process_frame
	rig = SpellRig.new()
	tree.root.add_child(rig)
	rig.start()

func _done() -> void:
	rig.queue_free()
	await tree.process_frame

func _borrowed() -> Dictionary:
	var ab: SpellCasting = rig.ab
	var out: Dictionary = {"orbs": -ab.looks._orbs.size(), "jets": -ab.looks._jets.size(), "props": ab.props._out.size(), "lamps": 0, "todo": ab.vfx._todo.size()}
	for l: SpellVfx.Lamp in ab.vfx._lamps:
		out["lamps"] += 1 if l.life > 0.0 else 0
	return out

func test_every_spell_gives_back_what_it_borrowed() -> void:
	for id: String in TWELVE:
		await _start()
		rig.carry([id])
		rig.magic.tank(rig.p.pos + Vector3(0.3, 0, -6))
		rig.run(0.2)
		var before: Dictionary = _borrowed()
		rig.face(rig.p.pos + Vector3(0, 0, -7))
		rig.key("cast", true)
		rig.run(0.7)
		rig.key("cast", false)
		rig.run(1.0)
		ok(rig.heard("cast").size() > 0, id + " was cast")
		rig.run(21.0, 30.0)
		eq(_borrowed(), before, id)
		await _done()

func test_the_breath_becomes_the_ribbon() -> void:
	await _start()
	rig.carry(["frost_shot"])
	rig.magic.trick(rig.p, "frost_shot", "slide")
	rig.face(rig.p.pos + Vector3(0, 3, -20))
	var ice: SpellSchool = rig.ab.schools["ice"]
	var breath: FrostBreath = ice.get("breath")
	var ride: SpellRide = ice.get("ride")
	rig.key("cast", true)
	var gaps: int = 0
	var rode: bool = false
	for i: int in 84:
		rig.frame(1.0 / 60.0)
		rode = rode or ride.me != null
		var there: bool = not breath.blows.is_empty() or ride.riders.has(rig.p.id) and ride.riders[rig.p.id].jet != null
		if i > 10 and not there:
			gaps += 1
	ok(rode, "it became a ride")
	eq(gaps, 0, "the jet out of the hand never stops")
	ok(breath.blows.is_empty(), "one jet, not two")
	rig.key("cast", false)
	rig.run(1.0)
	ok(ride.riders.is_empty(), "off again")
	await _done()

func test_a_tap_only_breathes() -> void:
	await _start()
	rig.carry(["frost_shot"])
	rig.magic.trick(rig.p, "frost_shot", "slide")
	rig.face(rig.p.pos + Vector3(0, 0, -9))
	rig.key("cast", true)
	rig.run(0.1)
	rig.key("cast", false)
	rig.run(1.2)
	var ice: SpellSchool = rig.ab.schools["ice"]
	ok((ice.get("ride") as SpellRide).riders.is_empty(), "no ride")
	ok((ice.get("breath") as FrostBreath).blows.is_empty(), "the breath is over")
	ok(rig.heard("surf").size() > 0, "ice lies there")
	await _done()

## The host's last word about the load may come after I let go: that must not put the ward up again.
func test_a_ward_that_is_down_stays_down() -> void:
	await _start()
	rig.carry(["ward"])
	rig.key("cast", true)
	rig.run(0.6)
	var ward: WardView = rig.ab.schools["shield"].get("ward")
	var up: Callable = func() -> int: return ward.walls.filter(func(w: WardView.Wall) -> bool: return w.used).size()
	eq(up.call(), 1, "it stands")
	rig.key("cast", false)
	rig.run(1.0)
	rig.ab.ctx.emit("ward", {"id": 7, "pid": rig.ab.ctx.my_id, "yaw": 0.0, "share": 0.2, "load": 1.0})
	rig.run(0.5)
	eq(up.call(), 0, "a late word does not raise it")
	await _done()
