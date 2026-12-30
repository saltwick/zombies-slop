extends TestCase
## Every condition of docs/CONTENT.md section 6: once true, once false.

var r: FxKit
var z: Zom

func _is(what: String, ctx: Dictionary = {}) -> bool:
	ctx.merge({"z": z, "pos": z.pos, "row": {"source": "test"}})
	return Hooks.holds(r.sim, what, r.p, ctx)

func _both(what: String, yes: Callable, no: Callable, ctx: Dictionary = {}) -> void:
	yes.call()
	ok(_is(what, ctx), what + " should hold")
	ok(not _is("!" + what, ctx), "!" + what + " should not")
	no.call()
	ok(not _is(what, ctx), what + " should not hold")

func test_me() -> void:
	r = FxKit.new(2)
	z = r.dummy(r.at(0, -5))
	var p: SimPlayer = r.p
	for row: Array in [["airborne", "AIR"], ["sliding", "SLIDE"], ["sprinting", "SPRINT"], ["aiming", "ADS"]]:
		_both(row[0], func() -> void: p.flags = int(E.F[row[1]]), func() -> void: p.flags = 0)
	_both("downed", func() -> void: p.down = true, func() -> void: p.down = false)
	_both("still", func() -> void: p.moved_t = r.sim.now - 1.5, func() -> void: p.moved_t = r.sim.now)
	_both("ball", func() -> void: p.mem["ball"] = true, func() -> void: p.mem["ball"] = false)
	_both("low_hp", func() -> void: p.hp = 30.0, func() -> void: p.hp = 100.0)
	_both("high_hp", func() -> void: p.hp = 80.0, func() -> void: p.hp = 60.0)
	_both("near:8", func() -> void: z.pos = r.at(0, -7), func() -> void: z.pos = r.at(0, -9))
	_both("above:2", func() -> void: p.pos.y = 2.5, func() -> void: p.pos.y = 0.0)
	_both("zombie_within:5", func() -> void: _put(r.at(0, -4)), func() -> void: _put(r.at(0, -9)))
	_both("buffed:damage", func() -> void: r.act("buff", {"stat": "damage", "mul": 2, "secs": 3}), func() -> void: Buffs.drop(r.sim, p, "testbuff"))
	var q: SimPlayer = r.sim.players[2]
	_both("near_downed", func() -> void: _down(q, true, r.at(1, 0)), func() -> void: _down(q, true, r.at(9, 0)), {"pos": p.pos})
	_both("alone", func() -> void: _down(q, true, r.at(9, 0)), func() -> void: _down(q, false, r.at(9, 0)))
	r.done()

func _put(at: Vector3) -> void:
	z.pos = at
	r.sim.rehash()

func _down(q: SimPlayer, on: bool, at: Vector3) -> void:
	q.pos = at
	q.down = on
	r.sim.touch_standing()

func test_target() -> void:
	r = FxKit.new()
	z = r.dummy(r.at(0, -5))
	ok(_is("small") and not _is("elite") and not _is("big"), "a walker")
	z = r.dummy(r.at(0, -5), 1000.0, "brute")
	ok(not _is("small") and _is("elite") and not _is("big"), "a brute")
	z = r.dummy(r.at(0, -5), 1000.0, "llama")
	ok(_is("elite") and _is("big"), "a llama")
	z = r.dummy(r.at(3, -5))
	var h: Hit = Hit.make(z, r.p, 10.0, PackedStringArray(["bullet"]))
	_both("head", func() -> void: h.head = true, func() -> void: h.head = false, {"h": h})
	_both("new_target", func() -> void: r.p.mem["hk_last"] = 999, func() -> void: r.p.mem["hk_last"] = z.id, {"h": h})
	_both("bodies:3", func() -> void: h.bodies = 3, func() -> void: h.bodies = 2, {"h": h})
	_both("full", func() -> void: z.hp = z.max_hp, func() -> void: z.hp = 900.0, {"h": h})
	h.weapon = r.gun("ak")
	_both("last_round", func() -> void: h.last_round = true, func() -> void: h.last_round = false, {"h": h})
	h.last_round = true
	for id: String in Data.t("weapons"):
		if Guns.def(id).get("kind", "") == "hitscan" and int(Guns.def(id).get("mag", 9)) < 5:
			h.weapon = Guns.fresh(id)
			ok(not _is("last_round", {"h": h}), id + " has a small magazine and no last bullet")
	r.done()

func test_event_numbers() -> void:
	r = FxKit.new()
	z = r.dummy(r.at(0, -5))
	ok(_is("empty", {"empty": true}) and not _is("empty", {"empty": false}), "empty")
	ok(_is("spent:8", {"spent": 8}) and not _is("spent:8", {"spent": 7}), "spent")
	ok(_is("fell:3", {"drop": 3.0}) and not _is("fell:3", {"drop": 2.9}), "fell")
	r.done()

func test_ground() -> void:
	r = FxKit.new(2)
	z = r.dummy(r.at(6, -5))
	ok(not _is("me_on:fire") and not _is("on_surface") and not _is("on_friend_surface"), "nothing there")
	r.sim.surfaces.call("add", "fire", r.p.pos, {"r": 1.5, "ttl": 9.0, "by": r.sim.players[2]})
	ok(not _is("me_on:fire"), "a friend's fire is not mine")
	r.sim.surfaces.call("add", "fire", r.p.pos, {"r": 1.5, "ttl": 9.0, "by": r.p})
	ok(_is("me_on:fire") and not _is("me_on:ice"), "my own is")
	r.sim.surfaces.call("add", "ice", z.pos, {"r": 1.5, "ttl": 9.0, "by": r.p})
	ok(_is("on_surface") and not _is("on_friend_surface"), "it stands on mine")
	z = r.dummy(r.at(-6, -5))
	r.sim.surfaces.call("add", "ice", z.pos, {"r": 1.5, "ttl": 9.0, "by": r.sim.players[2]})
	ok(_is("on_friend_surface"), "it stands on a friend's")
	r.done()

func test_statuses_before_the_hit() -> void:
	r = FxKit.new()
	z = r.dummy(r.at(0, -5))
	var h: Hit = Hit.make(z, r.p, 1.0, PackedStringArray(["bullet"]))
	h.bits = z.status_bits
	for id: String in Data.t("statuses"):
		if not Data.t("statuses")[id] is Dictionary or not Data.t("statuses")[id].has("bit"):
			continue
		z.status_bits = 0
		ok(not _is(id), id + " absent")
		z.status_bits = 1 << int(Data.t("statuses")[id]["bit"])
		ok(_is(id), id + " present")
		ok(not _is(id, {"h": h}), id + " came with this hit, so it was not there before")
	z.status_bits = 1 << int(Data.t("statuses")["frozen"]["bit"])
	ok(_is("chilled|frozen") and not _is("chilled|burning"), "either of them")
	ok(Hooks.all_hold(r.sim, ["frozen", "small"], r.p, {"z": z}) and not Hooks.all_hold(r.sim, ["frozen", "elite"], r.p, {"z": z}), "a list needs all of them")
	z.status_bits = 0
	r.done()
