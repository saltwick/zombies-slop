extends RefCounted
## One physical deck. Only its holder sees the hand. Effects can keep this reference
## after a trade or the last play, so their weapon and boss budget follow the tray.
var sim: Sim
var cards: SimModule:
	get: return sim.module("cards")
const WEAPON := "cards"
var owner: SimPlayer
var gun: Dictionary = {}
var hand: Array = []
var pile: Array = []
var draws: Array[float] = []
var pages: int = 0
var rent_round: int = -99
var selected: int = -1
var floor_id: int = -1
var stacked: bool = false
var signature_counts: Dictionary = {}
var _ready: int = -1
var _heart: bool = false
var _break_at: float = INF
var boss_paid: Dictionary = {}
var _cfg: Dictionary

func _init(host: Sim, p: SimPlayer, w: Dictionary) -> void:
	sim = host
	owner = p
	gun = w
	_cfg = Data.row("card_rules", "deck")

func hand_size() -> int:
	return int(_cfg.hand2 if gun.pap else _cfg.hand)

func max_hand() -> int:
	return int(_cfg.max_hand2 if gun.pap else _cfg.max_hand)

func washed() -> void:
	# Add one place even during Overdraft. Regular draws keep their original deadlines.
	_deal(mini(max_hand(), hand.size() + int(_cfg.hand2) - int(_cfg.hand)))
	_sync()

func pickup(p: SimPlayer, w: Dictionary) -> void:
	w.merge(gun, true)
	floor_id = -1
	gun = w
	owner = p
	_sync(true)

func drop() -> void:
	var p: SimPlayer = owner
	owner = null
	_break_at = INF
	if left() == 0 and not p.glow.has("heart_cards"):
		return
	sim.module("drops").call("toss", "gun", p.pos + Vector3.UP, p.pos, 0.4, {"w": WEAPON, "tier": gun.tier, "pap": gun.pap, "backs": hand.size(), "t": float(_cfg.floor_time)})
	floor_id = sim.G.drops[-1].id

func left() -> int:
	return pile.size() + hand.size()

func refill(order: Array = []) -> void:
	draws.clear()
	pile.clear()
	pages = 0
	_break_at = INF
	stacked = false
	if not order.is_empty(): # scripted hands for the developer panel
		hand.clear()
		pile.assign(order)
	else:
		for id: String in Data.t("cards"):
			var c: Dictionary = Data.row("cards", id)
			for i: int in int(c["count"]):
				if id == "rent" and int(sim.G["round"]) < rent_round + int(c["rounds"]):
					pile.append("bill" if i % 2 == 0 else "nurse")
				else:
					pile.append(id)
		for h: Dictionary in hand:
			if pile.has(h.c):
				pile.erase(h.c)
			else: # a converted card from a previous stacked deck
				for weak: String in _cfg.weak:
					if pile.has(weak):
						pile.erase(weak)
						break
		_shuffle()
		if owner.glow.has("stacked_deck"):
			_stack()
	_deal(hand_size())
	_sync()

func _shuffle() -> void:
	var bag: Array = pile.duplicate()
	pile.clear()
	while not bag.is_empty():
		var total: int = bag.size()
		if stacked:
			for id: String in bag:
				if id in _cfg.good:
					total += int(_cfg.boost) - 1
		var roll: int = sim.rng.randi_range(0, total - 1)
		for i: int in bag.size():
			roll -= int(_cfg.boost) if stacked and bag[i] in _cfg.good else 1
			if roll < 0:
				pile.append(bag.pop_at(i))
				break

func _stack() -> void:
	stacked = true
	var spare: int = 0
	for id: String in pile + hand.map(func(h: Dictionary) -> String: return h.c):
		match Data.row("cards", id).kind:
			"small": spare += 1
			"big": spare -= 2
	var n: int = int(_cfg.stack)
	for weak: String in _cfg.weak:
		var cost: int = int(Data.row("cards", weak).kind == "small")
		while n > 0 and pile.has(weak) and (cost == 0 or spare > 0):
			spare -= cost
			var good: Array = _cfg.good
			if spare < 2:
				good = good.filter(func(id: String) -> bool: return Data.row("cards", id).kind != "big")
			var id: String = sim.pick(good)
			if Data.row("cards", id).kind == "big":
				spare -= 2
			pile[pile.find(weak)] = id
			n -= 1
	_shuffle()

func _deal(target: int) -> void:
	while hand.size() < target and not pile.is_empty():
		var id: String = pile.pop_front()
		if id == "rent":
			pages += 1
			if pages == int(Data.row("cards", id).count):
				rent_round = int(sim.G["round"])
				_resolve(id, false)
			continue
		# A late input for a previous tray must never match a draw on its replacement.
		hand.append({"c": id, "uid": sim.new_id()})
	if not hand.is_empty() and _index(selected) < 0:
		selected = hand[0].uid

func _index(uid: int) -> int:
	for i: int in hand.size():
		if hand[i].uid == uid:
			return i
	return -1

func state() -> Dictionary:
	return {"pid": owner.id, "hand": hand.duplicate(true), "uid": selected, "pages": pages, "left": left(), "ready": _ready, "heart": owner.glow.has("heart_cards")}

func _sync(picked_up: bool = false) -> void:
	_ready = cards.readiness(owner)
	_heart = owner.glow.has("heart_cards")
	gun["n"] = left()
	gun["backs"] = hand.size()
	var event := state()
	if picked_up:
		event["pickup"] = true
	sim.ev_to(owner, "deck", event)
	sim.touch_state(false)

func possible(id: String) -> bool:
	if Data.row("cards", id).kind == "big":
		return (_ready & 1) != 0
	return id != "fusion" or (_ready & 2) != 0

func bot_play(p: SimPlayer) -> void:
	if p != owner or hand.is_empty():
		return
	var h: Dictionary = hand[0]
	for choice: Dictionary in hand:
		if possible(choice.c):
			h = choice
			if Data.row("cards", h.c).kind == "big" or h.c == "fusion":
				break
	sim.message(p, {"t": "card", "uid": h.uid, "c": h.c, "yaw": p.yaw, "pitch": p.pitch})

func on_message(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("t") != "card":
		return false
	if p != owner or not p.alive() or sim.G.phase != "play" or p.weapon().get("id") != WEAPON:
		return true
	if not m.get("uid") is int:
		return true
	var i: int = _index(m.uid)
	if i < 0 or m.get("c") != hand[i].c:
		return true
	if m.get("select") == true:
		selected = m.uid
		return true
	var yaw: Variant = m.get("yaw")
	var pitch: Variant = m.get("pitch")
	if not (yaw is float or yaw is int) or not (pitch is float or pitch is int):
		return true
	if not is_finite(yaw) or not is_finite(pitch) or absf(yaw) > 1e5 or absf(pitch) > 1.7:
		return true
	if not sim.bucket(p, "card", float(Guns.def(WEAPON).rpm) / 60.0 * float(_cfg.rpm_slack), float(_cfg.burst)):
		_sync()
		return true
	p.yaw = fmod(float(yaw), TAU)
	p.pitch = float(pitch)
	_ready = cards.readiness(p)
	var id: String = hand[i].c
	var before: int = hand.size()
	hand.remove_at(i)
	selected = -1 if hand.is_empty() else hand[i % hand.size()].uid
	if not possible(id):
		pile.append(id)
		_deal(before)
		# A locked card normally cycles for free. At the very end, if payment can never
		# become possible, retire only the attempted card. Heart can always recover.
		if not p.glow.has("heart_cards") and not cards.can_recover(p) and not hand.any(func(h: Dictionary) -> bool: return possible(h.c)) and not pile.any(func(c: String) -> bool: return possible(c)):
			if pile.is_empty():
				hand.pop_back() # the very same card just came back
			else:
				pile.pop_back()
			sim.toast(p, "toys.spent")
		else:
			sim.toast(p, "toys.under")
	else:
		if before <= hand_size():
			draws.append(sim.now + float(_cfg.draw))
		_resolve(id, true)
		Hooks.shot(sim, p, gun, {"card": id, "deck": self})
	_sync()
	return true

func _resolve(id: String, paid: bool) -> void:
	var p: SimPlayer = owner
	var pap: bool = gun.pap
	var event: Dictionary = {"pid": p.id, "c": id, "pap": pap, "i": 0 if paid else 1, "w": 0.0, "left": left() if paid else -1}
	sim.ev_to(p, "card", event)
	if id == "debt":
		sim.ev("cfx", {"a": "wallet", "pid": p.id}, p)
		_deal(mini(max_hand(), hand.size() + int(Data.row("cards", id).n)))
	else:
		cards.play({"deck": self, "p": p, "c": id, "pap": pap, "paid": paid})

func again(p: SimPlayer, id: String) -> void:
	if p == owner and id != "rent":
		_resolve(id, false)
		_sync()

func deck_tick(waiting: bool) -> void:
	if not owner.online:
		return
	# The deck keeps its ammunition on the server, outside the weapon slots.
	if owner.mem.has("unlimited") and left() == 0:
		refill()
		return
	var changed: bool = false
	if not stacked and owner.glow.has("stacked_deck"):
		_stack()
		changed = true
	while not draws.is_empty() and sim.now + 0.0001 >= draws[0]:
		draws.pop_front()
		_deal(mini(max_hand(), hand.size() + 1))
		changed = true
	if changed or _heart != owner.glow.has("heart_cards") or _ready != cards.readiness(owner):
		_sync()
	if left() > 0 or waiting or owner.glow.has("heart_cards"):
		_break_at = INF
	elif _break_at == INF:
		_break_at = sim.now + float(_cfg["break"])
		sim.ev("cfx", {"a": "break", "pid": owner.id, "pos": owner.pos})
	elif sim.now >= _break_at:
		sim.module("players").call("take_weapon", owner, WEAPON)

func stage(m: Dictionary) -> void:
	var p: SimPlayer = owner
	var order: Array = []
	for c: Variant in m.get("l", [m.get("n", "")]):
		if c is String and Data.t("cards").has(c):
			order.append(c)
	if m.get("free", false):
		rent_round = -99
	if not order.is_empty():
		# One-card art previews stage the payment first. These never run in a normal game.
		if m.get("free", false) and order.size() == 1:
			var id: String = order[0]
			if Data.row("cards", id).kind == "big" or id == "fusion":
				cards.play({"deck": self, "p": p, "c": "monitor", "pap": gun.pap})
				cards.play({"deck": self, "p": p, "c": "bunny", "pap": gun.pap})
			elif id == "rent":
				order = ["mat", "monitor", "bunny", "rent", "rent", "rent", "rent", "rent"]
		if order.size() < Guns.mag(gun):
			var rest: Array = []
			for id: String in Data.t("cards"):
				for i: int in maxi(0, int(Data.row("cards", id).count) - order.count(id)):
					rest.append(id)
			order.append_array(rest.slice(0, Guns.mag(gun) - order.size()))
		refill(order.slice(0, Guns.mag(gun)))
	elif m.get("fresh", false) or p.glow.has("heart_cards"):
		refill()
