extends TestCase
const Deck := preload("res://sim/deck.gd")
## Host authority, persistence and finite supply. The individual attacks are in test_toys_cards.gd.

func _send(r: FxKit, h: Dictionary, who: SimPlayer = null, more: Dictionary = {}) -> void:
	r.sim.message(r.p if who == null else who, {"t": "card", "c": h.c, "uid": h.uid, "yaw": 0.0, "pitch": -0.3}.merged(more, true))

func test_distribution_and_stack() -> void:
	var r := FxKit.new()
	r.gun("cards")
	var d: Deck = r.sim.module("cards").deck_for(r.p)
	var all: Array = d.hand.map(func(h: Dictionary) -> String: return h.c) + d.pile
	for i: int in d.pages:
		all.append("rent")
	eq(all.size(), 40, "including pages")
	for id: String in Data.t("cards"):
		eq(all.count(id), Data.row("cards", id).count, id)
	r.glow("stacked_deck")
	r.run(0.1)
	for i: int in 10:
		var now: Array = d.hand.map(func(h: Dictionary) -> String: return h.c) + d.pile
		var spare: int = 0
		var gains: int = 0
		for id: String in now:
			var kind: String = Data.row("cards", id).kind
			spare += 1 if kind == "small" else (-2 if kind == "big" else 0)
		for id: String in Data.row("card_rules", "deck").good:
			gains += now.count(id) - all.count(id)
		eq(gains, 6, "six conversions")
		ok(spare >= 0, "enough small creatures")
		eq(d.left() + d.pages, 40, "no ammo bonus")
		d.refill()
	r.done()

func test_private_hand_and_choice() -> void:
	var r := FxKit.new(2)
	r.gun("cards")
	var d: Deck = r.sim.module("cards").deck_for(r.p)
	var friend: SimPlayer = r.sim.players[2]
	d.refill(["mat", "mat", "monitor", "bunny", "kettle"])
	var h: Dictionary = d.hand[1]
	var other: Dictionary = d.hand[0]
	_send(r, h, friend)
	_send(r, h, null, {"c": "monitor"})
	_send(r, h, null, {"pitch": NAN})
	eq(d.left(), 5, "forged actions ignored")
	_send(r, h, null, {"select": true})
	eq(d.selected, h.uid, "aim")
	_send(r, h)
	_send(r, h)
	eq(d.hand[0], other, "identical neighbour was not played")
	eq(d.left(), 4, "only one spent")
	for out: Array in r.sim.take_outbox():
		if out[2].get("k", "") in ["card", "deck"]:
			eq(out[0], r.p.id, "owner only")
	for e: Dictionary in d.cards.join_events(friend):
		ok(e.k != "deck", "late friend sees no hand")
	r.p.cur = 0
	_send(r, other)
	r.run(0.85)
	eq(d.left(), 4, "cannot play from the other slot")
	eq(d.hand.size(), 3, "still draws")
	var keep: Dictionary = d.state()
	r.sim.leave(r.p)
	var same: SimPlayer = r.join("P1", r.p.token)
	eq(same, r.p, "reconnected")
	eq(d.cards.join_events(same)[0].hand, keep.hand, "same hand")
	d.cards.end_all()
	eq(d.state().hand, keep.hand, "boss transition")
	r.done()

func test_deck_on_ground() -> void:
	var r := FxKit.new(2)
	var p: SimPlayer = r.p
	var friend: SimPlayer = r.sim.players[2]
	var w: Dictionary = r.gun("cards")
	var d: Deck = r.sim.module("cards").deck_for(r.p)
	d.refill(["rent", "mat", "bunny", "monitor", "clamp", "nurse"])
	_send(r, d.hand[0])
	r.run(0.9)
	var keep: Dictionary = d.state()
	r.sim.module("drops").collect("maxammo", p)
	p.points = 99999
	ok(not r.sim.module("bench")._buy_ammo(p, w), "cannot buy ammunition")
	r.sim.module("crates")._take(p, ["gun", "cards", 5])
	r.sim.module("gun_wash").wash(p, w)
	eq(d.hand.size(), 4, "wash deals one immediately")
	keep = d.state()
	var pile: Array = d.pile.duplicate()
	r.sim.give_weapon(p, "cards", 5)
	r.act("ammo", {"n": 100})
	eq(r.boons("ammo").size(), 0, "no ammo boon")
	eq(w.n, keep.left, "no refill")
	eq(Guns.mag(w), 40, "fixed capacity")
	var slot := WeaponSlot.make(w, [])
	slot.gain(30, false)
	slot.fill()
	slot.load_mag()
	eq(slot.mag, keep.left, "even after a client reload")
	eq(slot.reserve, 0, "no reserve")
	r.sim.give_weapon(p, "smg", -1, p.cur)
	r.run(0.55)
	ok(d.owner == null and d.floor_id >= 0, "on floor")
	friend.pos = p.pos
	r.sim.message(friend, {"t": "use", "id": "gun:%d" % d.floor_id})
	eq(d.owner, friend, "new owner")
	eq(d.hand, keep.hand, "same tickets")
	eq(d.pile, pile, "same order")
	eq(d.pages, 1, "same pages")
	ok(friend.weapon().pap, "wash kept")
	r.sim.module("players").bleed_out(friend)
	ok(d.owner == null and d.floor_id >= 0, "death drops deck")
	eq(d.left(), keep.left, "still finite")
	r.done()

func test_empty_and_heart() -> void:
	for heart: bool in [false, true]:
		var r := FxKit.new()
		r.gun("cards")
		var d: Deck = r.sim.module("cards").deck_for(r.p)
		d.refill(["mat"])
		if heart:
			r.glow("heart_cards")
		_send(r, d.hand[0])
		r.run(1.4)
		eq(d.left(), 0, "spent")
		eq(r.p.weapon().id == "cards", heart, "only Heart keeps the tray")
		eq(d.cards.held.has(r.p), heart, "only a retained deck blocks rolls")
		d.cards.on_round_start(2)
		if heart:
			eq(d.left() + d.pages, 40, "refill")
			var keep: Array = d.hand.duplicate(true)
			d.cards.on_round_start(3)
			eq(d.hand, keep, "hand carried")
		else:
			eq(d.left(), 0, "gone")
			r.gun("cards")
			ok(d.cards.deck_for(r.p) != d, "fresh deck after break")
		r.done()

func test_sacrifice_and_fusion() -> void:
	var r := FxKit.new(2)
	r.gun("cards")
	var d: Deck = r.sim.module("cards").deck_for(r.p)
	d.refill(["bunny", "moth", "monitor", "bunny", "monitor", "kettle", "fusion", "bill"])
	d.cards.play({"p": r.sim.players[2], "pap": false, "c": "monitor"})
	for i: int in 2:
		_send(r, d.hand[0])
		r.run(0.85)
	eq(d.pile.back(), "moth", "buried")
	eq(d.left(), 7, "no loss")
	eq(d.cards.creatures(r.p, true).size(), 1, "one pack")
	eq(d.cards.monitors.size(), 1, "friend's monitor untouched")
	d.refill(["monitor", "moth", "bunny", "monitor", "kettle", "fusion", "bill"])
	for i: int in 5:
		_send(r, d.hand[0])
		r.run(0.85)
	eq(d.cards.creatures(r.p, true).size(), 0, "four paid")
	eq(d.cards.creatures(r.p, false).size(), 2, "two big")
	var old: float = maxf(d.cards.moths[0].end, d.cards.kettles[0].end) - r.sim.now
	_send(r, d.hand[0])
	eq(d.cards.moths[0].wear, "kettle", "kettle moth")
	eq(d.cards.creatures(r.p, false).size(), 1, "one target")
	near(d.cards.moths[0].end - r.sim.now, old * 2, 0.01, "twice as long")
	eq(d.cards.moths[0].end, d.cards.kettles[0].end, "both powers")
	r.done()

func test_caps_and_show_off() -> void:
	var r := FxKit.new()
	r.gun("cards", 5, [], true)
	r.glow("show_off")
	var d: Deck = r.sim.module("cards").deck_for(r.p)
	d.cards.strike(r.dummy(r.at(0, -3), 1), r.p, "bill")
	eq(r.boons("cooldown:spells").size(), 1, "Show Off")
	var z := r.dummy(r.at(0, -4), 10000, "llama")
	for i: int in 100:
		d.cards.strike(z, r.p, "gary")
	ok(z.hp >= z.max_hp * 0.55 and z.hp < z.max_hp, "one deck cannot kill a boss")
	var brute := r.dummy(r.at(1, -4), 1e6, "brute")
	d.cards.strike(brute, r.p, "rent")
	ok(brute.max_hp - brute.hp <= 6 * r.rh(), "brute cap")
	r.done()

func test_box_odds() -> void:
	var r := FxKit.new(2)
	var box: SimModule = r.sim.module("box")
	var n: int = 0
	for i: int in 30000:
		n += int(box.roll_weapon(r.p) == "cards")
	print("Banned Deck rolls ", n, " / 30000")
	near(n / 30000.0, 0.005, 0.0016, "one in 200")
	r.gun("cards")
	n = 0
	for i: int in 2000:
		ok(box.roll_weapon(r.p) != "cards", "holder excluded")
		n += int(box.roll_weapon(r.sim.players[2]) == "cards")
	ok(n > 0, "friend can roll")
	r.done()

func test_heart_odds() -> void:
	var r := FxKit.new()
	var g: Glowups = r.sim.module("glowups")
	for id: String in ["heart_cards", "stacked_deck"]:
		ok(not Progress.fits(id, r.row(), 1), "no deck")
	r.gun("cards")
	r.p.cur = 0
	for id: String in ["heart_cards", "stacked_deck"]:
		ok(Progress.fits(id, r.row(), 1), "in another slot")
		eq(Progress.weight(id), 4.0 * Data.row("glowups", id).weight, "fourfold")
	for spells: Array in [[], ["fireball", "ice_wall"]]:
		r.p.spells.assign(spells)
		var n: int = 0
		for i: int in 2400:
			n += int(g.deal(r.p, "unhinged").has("heart_cards"))
		print("Heart offers ", spells, " ", n, " / 2400")
		near(n / 2400.0, 1.0 / 12, 0.022, "about one in twelve")
	r.done()

func test_monitor_is_a_decoy() -> void:
	var r := FxKit.new()
	r.gun("cards")
	var d: Deck = r.sim.module("cards").deck_for(r.p)
	d.refill(["monitor", "monitor", "bill"])
	_send(r, d.hand[0])
	var m: Dictionary = d.cards.monitors[0]
	near(m.end - r.sim.now, 15, 0.01, "fifteen seconds")
	var z := r.dummy(r.at(0, -0.4))
	z.speed = 1.0
	var ai: SimModule = r.sim.module("zombies")
	r.run(0.3)
	eq(ai.brain_of(z).decoy.get("id"), m.id, "even when closer to me")
	z.pos = m.pos + Vector3.RIGHT * 0.4
	var hp: float = r.p.hp
	r.run(3.0)
	ok(m.hits < int(Data.row("cards", "monitor").hits), "takes hits")
	eq(r.p.hp, hp, "protects me")
	r.run(12.0)
	ok(d.cards.monitors.is_empty(), "expired")
	r.done()

func test_tray_break_on_last_unpayable_card() -> void:
	var r := FxKit.new()
	r.gun("cards")
	var d: Deck = r.sim.module("cards").deck_for(r.p)
	d.refill(["gary", "fusion", "moth", "monitor", "bunny"])
	_send(r, d.hand[0])
	eq(d.left(), 5, "bottoming a locked card cannot spend it")
	eq(d.hand[-1].c, "monitor", "replacement immediately")
	d.refill(["gary", "moth"])
	r.run(1)
	_send(r, d.hand[0])
	eq(d.left(), 1, "no other card lost")
	r.run(1)
	_send(r, d.hand[0])
	r.run(1)
	ok(d.owner == null and d.cards.moths.is_empty(), "no infinite impossible draws or free summons")
	r.done()

func test_stack_draw_weight() -> void:
	var r := FxKit.new()
	r.gun("cards")
	var d: Deck = r.sim.module("cards").deck_for(r.p)
	d.stacked = true
	var good: int = 0
	for i: int in 1800:
		d.pile.assign(["bill", "mat"])
		d._shuffle()
		good += int(d.pile[0] == "bill")
	near(good / 1800.0, 2.0 / 3.0, 0.05, "twice the chance")
	r.done()

func test_pending_prizes_do_not_reserve_the_deck() -> void:
	var r := FxKit.new()
	var box: SimModule = r.sim.module("box")
	box._hidden["spin"] = {"weapon": "cards"}
	r.sim.G.box.weapon = "cards"
	r.sim.module("drops").toss("gun", r.p.pos + Vector3.UP, r.p.pos, 0.4, {"w": "cards", "tier": 3})
	var n := 0
	for i: int in 3000:
		n += int(box.roll_weapon(r.p) == "cards")
	ok(n > 0, "hidden, ready and airborne prizes leave the roll open")
	r.done()

func test_two_hands_play_and_trade() -> void:
	var r := FxKit.new(2)
	var p := r.p
	var q := r.sim.players[2]
	var cards: SimModule = r.sim.module("cards")
	for who: SimPlayer in [p, q]:
		cards.dev(who, {"cmd": "card", "l": ["monitor", "bunny", "moth", "mat", "bill"]})
	var a: Deck = cards.deck_for(p)
	var b: Deck = cards.deck_for(q)
	_send(r, a.hand[0], q)
	eq(b.left(), 40, "other tray's ticket rejected even for the same card")
	for i: int in 2:
		_send(r, a.hand[0], p)
		_send(r, b.hand[0], q)
		r.run(0.85)
	eq(cards.creatures(p, true).size(), 2, "player pair")
	eq(cards.creatures(q, true).size(), 2, "bot pair")
	_send(r, a.hand[0], p)
	eq(cards.creatures(q, true).size(), 2, "sacrifice only mine")
	cards.bot_play(q)
	eq(cards.moths.size(), 2, "two paid summons")
	r.sim.module("gun_wash").wash(p, p.weapon())
	_send(r, a.hand[1], p, {"select": true})
	var saved := a.state()
	var kept := b.state()
	r.sim.give_weapon(p, "smg", -1, p.cur)
	r.run(0.5)
	q.pos = p.pos
	var use_a := {"t": "use", "id": "gun:%d" % a.floor_id}
	r.sim.message(q, use_a)
	eq(cards.deck_for(q), b, "no replacement")
	eq(b.left(), kept.left, "no refill")
	ok(cards.floor_decks.has(a.floor_id), "duplicate remains available")
	r.sim.give_weapon(q, "smg", -1, q.cur)
	r.run(0.5)
	eq(cards.floor_decks.size(), 2, "both trays on ground")
	r.sim.message(p, {"t": "use", "id": "gun:%d" % b.floor_id})
	r.sim.message(q, use_a)
	r.run(0.4)
	eq(cards.deck_for(p), b, "first takes second")
	eq(cards.deck_for(q), a, "second takes first")
	ok(q.weapon().pap and not p.weapon().pap, "wash follows tray")
	eq(a.selected, saved.uid, "selection kept")
	eq(a.hand.size(), 4, "draw in progress resumed")
	eq(b.hand.size(), 3, "unwashed hand")
	eq(cards.join_events(q)[0].hand, a.hand, "own hand on join")
	eq(cards.join_events(p)[0].hand, b.hand, "other hand on join")
	ok(cards.floor_decks.is_empty(), "both claimed")
	r.done()

func test_two_landlords_and_separate_boss_limits() -> void:
	var r := FxKit.new(2)
	var q := r.sim.players[2]
	var cards: SimModule = r.sim.module("cards")
	var z := r.dummy(r.at(0, -5), 10000, "llama")
	for who: SimPlayer in [r.p, q]:
		r.sim.give_weapon(who, "cards")
		cards.deck_for(who).refill(["rent", "rent", "rent", "rent", "rent", "mat"])
	eq(cards.rents.size(), 2, "both Landlords arrive immediately")
	eq(cards.pend.size(), 0, "neither queued")
	eq(cards.join_events(q).filter(func(e: Dictionary) -> bool: return e.get("a") == "rent").size(), 2, "late arrival sees both")
	r.run(3.5)
	for who: SimPlayer in [r.p, q]:
		var d: Deck = cards.deck_for(who)
		ok(d.boss_paid.get(z.id, 0.0) > 0, "each visit damages the boss")
		for i: int in 100:
			cards.strike(z, who, "gary")
		near(d.boss_paid[z.id], 4500, 0.01, "one budget per physical deck")
	near(z.hp, 1000, 0.1, "two decks together cap at 90 percent")
	cards.end_all()
	ok(cards.rents.is_empty(), "arena clears both effects")
	eq(cards.held.size(), 2, "arena keeps both hands")
	r.done()

func test_separate_glows_and_disconnects() -> void:
	var r := FxKit.new(2)
	var q := r.sim.players[2]
	var cards: SimModule = r.sim.module("cards")
	r.sim.give_weapon(r.p, "cards")
	r.sim.give_weapon(q, "cards")
	var a: Deck = cards.deck_for(r.p)
	var b: Deck = cards.deck_for(q)
	a.refill(["mat"])
	b.refill(["bill", "monitor"])
	r.glow("heart_cards")
	r.glow("stacked_deck")
	_send(r, a.hand[0])
	r.run(1.2)
	cards.on_round_start(2)
	eq(a.left() + a.pages, 40, "only Heart refills")
	ok(a.stacked and not b.stacked, "only Stacked Deck converts")
	eq(b.left(), 2, "friend's hand untouched")
	r.sim.leave(q)
	r.run(0.1)
	eq(r.join("P1", q.token), q, "returns to same player")
	eq(cards.deck_for(q), b, "reconnected deck")
	r.sim.leave(q, true)
	r.run(0.1)
	ok(not cards.held.has(q) and cards.floor_decks.has(b.floor_id), "permanent departure drops only their tray")
	r.sim.G.drops.clear()
	r.run(0.1)
	ok(cards.floor_decks.is_empty() and cards.deck_for(r.p) == a, "floor cleanup leaves carried deck")
	r.done()

func test_wash_and_overdraft() -> void:
	var r := FxKit.new()
	var w := r.gun("cards")
	var d: Deck = r.sim.module("cards").deck_for(r.p)
	d.refill(["debt", "monitor", "bunny", "rent", "mat", "clamp", "nurse", "bill", "gary", "moth"])
	_send(r, d.hand[0])
	eq(d.hand.size(), 4, "unwashed Overdraft")
	r.sim.module("gun_wash").wash(r.p, w)
	eq(d.hand.size(), 5, "extra place immediately during delayed draw")
	r.run(0.85)
	eq(d.hand.size(), 6, "six after normal draw")
	eq(d.left() + d.pages, 9, "one spent, no refill")
	eq(w.backs, 6, "six anonymous backs")
	for n: int in [5, 4, 4]:
		_send(r, d.hand[0])
		r.run(0.85)
		eq(d.hand.size(), n, "shrinks to four")
	r.done()

func test_signature_and_trap_follow_their_source() -> void:
	var r := FxKit.new(2)
	var p := r.p
	var q := r.sim.players[2]
	var cards: SimModule = r.sim.module("cards")
	r.gun("cards", 5, [], true)
	var a: Deck = cards.deck_for(p)
	a.refill(["mat", "monitor", "monitor", "clamp", "mat", "nurse"])
	for i: int in 3:
		_send(r, a.hand[0])
		r.run(0.85)
	r.sim.give_weapon(p, "smg", -1, p.cur)
	r.run(0.5)
	q.pos = p.pos
	r.sim.message(q, {"t": "use", "id": "gun:%d" % a.floor_id})
	r.gun("cards", 5, [], true)
	var b: Deck = cards.deck_for(p)
	b.refill(["monitor", "monitor", "monitor", "bill", "clamp", "debt"])
	r.read()
	_send(r, a.hand[0], q)
	_send(r, b.hand[0], p)
	var z := r.dummy(cards.mats[0].pos, 10000, "llama")
	var events := SimRig.events(r.run(0.55), "card")
	var repeats := events.filter(func(e: Dictionary) -> bool: return e.i == 1)
	eq(repeats.size(), 1, "only the tray on its fourth card repeats")
	if not repeats.is_empty():
		eq(repeats[0].pid, q.id, "new owner receives the repeat")
	ok(a.boss_paid.has(z.id) and not b.boss_paid.has(z.id), "old trap charges the old deck")
	r.done()
