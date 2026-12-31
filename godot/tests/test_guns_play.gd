extends TestCase
## The trigger, the reload, the knife and the messages they send, on the module alone.

var rig: GunsRig

func _rig() -> GunsRig:
	await tree.process_frame # the root is still busy when the first test starts
	rig = GunsRig.new()
	tree.root.add_child(rig)
	rig.setup()
	return rig

func _done() -> void:
	rig.free()

func test_every_gun_shoots_and_reloads() -> void:
	var r: GunsRig = await _rig()
	for id: String in Data.t("weapons"):
		var kind: String = str(Guns.def(id)["kind"])
		if not kind in ["hitscan", "projectile"]:
			continue
		r.w._start_over()
		r.give(id)
		r.step(0.5)
		var s: WeaponSlot = r.w.slots.active()
		r.ctx.sent.clear()
		var before: int = s.mag
		r.w.press("fire")
		r.step(0.02)
		r.w.release("fire")
		r.step(0.1)
		eq(r.ctx.of("fire").size(), 1, id + " fires once per click")
		eq(s.mag, before - 1, id + " uses one round")
		if r.ctx.of("fire").size() == 1:
			var m: Dictionary = r.ctx.of("fire")[0]
			eq(m["w"], id, id + " says who")
			eq((m["d"] as Array).size(), s.pellets, id + " one direction per pellet")
		if s.reserve > 0 and s.capacity > 1:
			r.step(s.gap)
			r.w.press("reload")
			ok(r.w.reloading, id + " reloads")
			r.step(s.reload_time + 0.1)
			ok(not r.w.reloading, id + " is done after %.2f s" % s.reload_time)
			ok(s.full(), id + " is full again")
	_done()

func test_rate_of_fire_at_any_fps() -> void:
	var r: GunsRig = await _rig()
	for fps: float in [30.0, 60.0, 240.0]:
		r.w._start_over()
		r.give("smg")
		r.step(0.5)
		r.ctx.sent.clear()
		r.w.press("fire")
		r.step(1.5, 1.0 / fps)
		r.w.release("fire")
		near(r.ctx.of("fire").size(), 1.5 / r.w.slots.active().gap, 1.5, "smg shots in 1.5 s at %d fps" % fps)
	_done()

func test_hit_message() -> void:
	var r: GunsRig = await _rig()
	r.zombie(7, Vector3(0, 0, -5))
	r.w._start_over()
	r.give("rifle")
	r.w.right = true
	r.step(0.6)
	r.ctx.player.pitch = -atan2(1.65 - 1.8 * 0.9, 5.0)
	r.ctx.sent.clear()
	r.w.press("fire")
	r.step(0.02)
	eq(r.ctx.of("hit").size(), 1, "one hit message")
	if not r.ctx.of("hit").is_empty():
		eq(r.ctx.of("hit")[0]["h"], [[7, 1, 0]], "zombie 7 in the head")
	_done()

func test_ammo_follows_server_row() -> void:
	var r: GunsRig = await _rig()
	r.ctx.me["weapons"] = [Guns.fresh("pistol"), Guns.fresh("ak")]
	r.w.sync()
	r.w.press("slot2")
	eq(r.w.current, "ak", "slot 2")
	eq(r.ctx.of("cur")[-1]["i"], 1, "tells the server")
	r.ctx.me["cur"] = 1
	r.w.sync()
	var ak: WeaponSlot = r.w.slots.active()
	ak.mag = 3
	r.ctx.me["weapons"] = [Guns.fresh("ak").merged({"tier": 4}, true)]
	r.ctx.me["cur"] = 0
	r.w.sync()
	eq(r.w.slots.active(), ak, "the pistol went, the gun in hand stays")
	eq(r.w.ammo["mag"], 3, "and so do its bullets")
	r.ctx.emit("ammo", {"pid": 1, "slot": "all"})
	eq(r.w.ammo["mag"], ak.capacity, "max ammo fills it")
	_done()

func test_what_mods_need_to_know() -> void:
	var r: GunsRig = await _rig()
	r.zombie(1, Vector3(0, 0, -4))
	r.w._start_over()
	r.give("pistol")
	r.w.right = true
	r.ctx.player.pitch = -0.1
	r.step(0.6)
	var s: WeaponSlot = r.w.slots.active()
	s.mag = 2
	r.w.press("fire")
	r.step(0.02)
	r.w.release("fire")
	r.step(s.gap + 0.05)
	r.w.press("fire")
	r.step(0.02)
	r.w._release()
	eq(r.ctx.of("hit").map(func(m: Dictionary) -> bool: return m.has("last")), [false, true], "only the last bullet says so")
	r.step(0.3)
	r.w.press("reload")
	r.step(s.reload_time + 0.1)
	eq(r.ctx.of("did"), [{"t": "did", "k": "reload", "w": "pistol", "n": s.capacity, "empty": true}] as Array[Dictionary], "an empty reload")
	r.ctx.emit("landed", {"pos": Vector3.ZERO, "speed": 9.0, "height": 3.5})
	eq(r.ctx.of("did")[-1], {"t": "did", "k": "land", "n": 3.5}, "a fall")
	s.mag = 1
	var pouch: int = s.reserve
	r.ctx.emit("boon", {"pid": 1, "what": "ammo", "w": "pistol", "n": 3, "to": "mag"})
	eq([s.mag, s.reserve], [4, pouch], "free bullets")
	r.ctx.emit("boon", {"pid": 1, "what": "ammo", "w": "pistol", "frac": 1, "to": "mag", "pay": true})
	eq([s.mag, s.reserve], [s.capacity, pouch - s.capacity + 4], "bullets out of my pouch")
	_done()

func test_down_means_handgun() -> void:
	var r: GunsRig = await _rig()
	r.ctx.me["weapons"] = [Guns.fresh("ak"), Guns.fresh("deagle")]
	r.w.sync()
	r.ctx.me["down"] = true
	r.w.sync()
	r.step(0.1)
	eq(r.w.current, "deagle", "down: handgun")
	r.w.press("slot1")
	r.step(0.05)
	eq(r.w.current, "deagle", "and nothing else")
	r.ctx.me["down"] = false
	r.w.sync()
	r.step(0.1)
	eq(r.w.current, "ak", "up again: what I had")
	_done()

func test_knife() -> void:
	var r: GunsRig = await _rig()
	r.zombie(3, Vector3(0, 0, -1.5))
	r.step(0.3)
	r.ctx.sent.clear()
	r.w.press("melee")
	eq(r.ctx.of("melee"), [{"t": "melee", "ids": [3]}] as Array[Dictionary], "V slashes at once")
	r.step(1.0)
	r.w.press("slot4")
	eq(r.ctx.of("knife")[-1], {"t": "knife", "on": true}, "4 takes it out")
	ok(r.w.knife_out, "it is out")
	r.step(0.5)
	r.ctx.sent.clear()
	r.w.press("ads")
	r.w.release("ads")
	r.step(0.15)
	eq(r.ctx.of("melee").size(), 0, "a stab takes its time")
	r.step(0.15)
	eq(r.ctx.of("melee"), [{"t": "melee", "ids": [3], "heavy": true}] as Array[Dictionary], "then it lands")
	r.step(2.0)
	r.w.press("next_weapon")
	ok(not r.w.knife_out, "the wheel puts it away")
	_done()

func test_grenade_cooks() -> void:
	var r: GunsRig = await _rig()
	r.step(0.3)
	eq(r.w.grenades, 0, "empty at spawn")
	r.w.press("grenade")
	r.w.release("grenade")
	eq(r.ctx.of("nade").size(), 0, "nothing to throw")
	r.w.slots.grenades = 4
	var n: int = r.w.grenades
	r.w.press("grenade")
	r.step(0.5)
	eq(r.ctx.of("nade").size(), 0, "still in the hand")
	r.w.release("grenade")
	eq(r.ctx.of("nade").size(), 1, "thrown on release")
	eq(r.w.grenades, n - 1, "one less")
	r.step(0.3)
	eq(r.ctx.of("boom").size(), 0, "flies")
	r.step(0.4)
	eq(r.ctx.of("boom").size(), 1, "goes off after what is left of the fuse")
	ok(r.ctx.of("boom")[0]["pos"].y > -0.1, "above the floor")
	_done()

func test_seeker_charges_three() -> void:
	var r: GunsRig = await _rig()
	r.zombie(9, Vector3(0, 0, -15))
	r.w._start_over()
	r.give("seeker")
	r.step(0.6)
	ok(r.ctx.heard.has("lock"), "it locks on")
	r.ctx.sent.clear()
	r.w.press("fire")
	r.step(0.8)
	r.w.release("fire")
	eq(r.ctx.of("fire").size(), 1, "one volley")
	eq((r.ctx.of("fire")[0]["d"] as Array).size(), mini(3, r.w.slots.active().capacity), "of three")
	r.step(3.0)
	ok(r.ctx.of("boom").size() >= 1, "they arrive")
	near(r.ctx.of("boom")[0]["pos"].z, -15.0, 1.5, "at the zombie")
	_done()

func test_scope_waits() -> void:
	var r: GunsRig = await _rig()
	r.w._start_over()
	r.give("awp")
	r.step(0.5)
	r.w.right = true
	r.step(0.1)
	ok(not r.w.scoped, "no scope before 0.13 s")
	r.step(0.1)
	ok(r.w.scoped and r.w.zoom > 0.0, "then it is up")
	_done()

func test_spring_same_at_any_fps() -> void:
	var ends: Array[float] = []
	for fps: float in [24.0, 60.0, 333.0]:
		var s := GunSpring.new(5.0, 0.6)
		s.push(s.impulse_for(Vector3(0, 0, 0.05)))
		var peak: float = 0.0
		for i: int in int(fps * 0.25):
			s.step(1.0 / fps)
			peak = maxf(peak, s.x.z)
		ends.append(s.step(0.25 - int(fps * 0.25) / fps).z)
		ok(peak < 0.0501, "never above the asked peak")
	near(ends[0], ends[2], 1e-4, "24 and 333 fps end alike")
	near(ends[1], ends[2], 1e-4, "60 and 333 fps end alike")

func test_frame_cost_speed() -> void:
	var r: GunsRig = await _rig()
	for i: int in 150:
		r.zombie(i, Vector3(randf_range(-15, 15), 0, randf_range(-30, -3)))
	r.w._start_over()
	r.give("smg")
	r.step(0.5)
	r.w.press("fire")
	var t0: int = Time.get_ticks_usec()
	for i: int in 200:
		r.step(1.0 / 60.0)
	var ms: float = (Time.get_ticks_usec() - t0) / 200000.0
	print("  weapons frame while shooting an smg into 150: %.3f ms" % ms)
	ok(ms < 1.5, "frame takes %.2f ms" % ms)
	_done()

## Sam: "sixty percent off, seventy percent off, etc". Washed it is Black Friday whatever the tier.
func test_a_name_for_each_tier() -> void:
	var got: Array = range(2, 6).map(func(t: int) -> String: return UiData.gun_name({"id": "m60", "tier": t}))
	eq(got, ["Sixty Percent Off", "Seventy Percent Off", "Eighty Percent Off", "Ninety Percent Off"], "each tier")
	eq(UiData.gun_name({"id": "m60", "tier": 0}), "Sixty Percent Off", "never less than sixty")
	eq(UiData.gun_name({"id": "m60", "tier": 4, "pap": true}), "Black Friday", "washed")
	eq(UiData.gun_name({"id": "pistol", "tier": 4}), Data.row("weapons", "pistol").name, "the others keep theirs")
	eq(Rules.weapon_name("m60", Data.tables, false, 4), "Eighty Percent Off", "prompts say the same")
