class_name Damage
extends RefCounted
## The one resolver every hit goes through, in the documented order. Called by sim.hit(h) and sim.kill().

const MELEE_HOWS: Array[String] = ["melee", "blade"]

static func resolve(sim: Sim, h: Hit) -> bool:
	var z: Zom = h.z
	if z == null or z.gone:
		return false
	var p: SimPlayer = h.p
	if h.linked and p != null and not _may_echo(sim, p):
		return false
	h.bits = z.status_bits
	h.hp_before = z.hp
	var amount: float = h.amount
	if not h.raw:
		# 1. tier and machine, 2. what the player and the gun itself add for matching tags
		amount = full(p, h.weapon, amount, h.tags, h.no_tier)
		if p != null and z.heavy and not z.big:
			amount *= p.stats.ask("damage_to_heavy", 1.0, h.tags)
		# 3. head
		if p != null and h.head:
			amount *= head_mult(p, h.weapon, h.tags)
	# 4. statuses on the zombie
	if sim.status != null and z.status_bits != 0:
		amount = sim.status.call("scale_damage", z, amount, h)
	h.amount = amount
	# 5. `pre` hooks: conditional bonuses
	if p != null and not h.linked:
		Hooks.pre(sim, h)
	# 6. rules for the big ones, instant kills
	if h.instakill or (h.boss_dmg > 0.0 and z.big):
		h.amount = h.boss_dmg * h.scaled if z.big else maxf(h.amount, z.hp)
	elif h.boss_cap > 0.0 and z.big:
		h.amount = minf(h.amount, h.boss_cap * z.max_hp)
	# 7. team power-ups
	if p != null and sim.fx_on("insta"):
		h.amount = h.amount * 2.0 if z.big else maxf(h.amount, z.hp)
	# 8. modules: shields, boss phases
	for m: SimModule in sim.on_hit:
		m.on_hit(h)
	if z.gone:
		return true
	if h.amount <= 0.0:
		return false
	h.dealt = minf(h.amount, z.hp)
	h.over = h.amount - h.dealt
	z.hp -= h.amount
	if p != null:
		z.last_by = p
	if z.hp <= 0.0:
		for m: SimModule in sim.on_lethal:
			if m.on_lethal(h):
				return false
		kill(sim, z, p, h)
		return true
	_survived(sim, z, p, h)
	return false

## Damage with every bonus of the player and the gun in it: tier, machine, `damage` stats (all of them together x0.25 to x8). w = {} for things without a gun.
static func full(p: SimPlayer, w: Dictionary, amount: float, tags: PackedStringArray, no_tier: bool = false) -> float:
	if not w.is_empty() and not no_tier:
		amount *= Guns.damage_mult(w)
	if p == null:
		return amount
	var more: float = p.stats.value("damage", amount, tags)
	var own: Stats = p.wstats.get(w.get("id", ""))
	if own != null:
		more = own.value("damage", more, tags)
	return more if more == amount else Stats.limit("damage", more, amount)

static func head_mult(p: SimPlayer, w: Dictionary, tags: PackedStringArray) -> float:
	var base: float = float(Guns.def(w["id"]).get("head", 1.0)) if not w.is_empty() else 1.0
	var v: float = p.stats.value("head_mult", base, tags)
	var own: Stats = p.wstats.get(w.get("id", ""))
	if own != null:
		v = own.value("head_mult", v, tags)
	return maxf(0.01, Stats.limit("head_mult", v, base))

## Hits made by hooks have a budget per player and tick, whatever the build: the rest is dropped.
static func _may_echo(sim: Sim, p: SimPlayer) -> bool:
	if p.linked_t != sim.ticks:
		p.linked_t = sim.ticks
		p.linked_n = 0
	p.linked_n += 1
	return p.linked_n <= int(Data.tables["progress"]["limits"]["linked"])

static func _survived(sim: Sim, z: Zom, p: SimPlayer, h: Hit) -> void:
	if p != null:
		sim.note_hit(z, p, h.dealt, h.head)
		if not h.no_points and not h.quiet:
			sim.points(p, int(Data.tables["economy"]["points"]["hit"]), "hit")
	if h.knock != 0.0 and not z.heavy and z.climb.is_empty():
		sim.shove(z, h.dir, h.knock * (p.stats.ask("knockback", 1.0, h.tags) if p != null else 1.0), h.knock_time, h.stun)
	if sim.status != null:
		for s: Array in h.statuses:
			sim.status.call("add", z, s[0], float(s[1]), float(s[2]) if s.size() > 2 else 1.0, p, h.linked)
	for m: SimModule in sim.on_hurt:
		m.on_hurt(h, h.dealt)

static func kill(sim: Sim, z: Zom, p: SimPlayer, h: Hit) -> void:
	if z.gone:
		return
	z.hp = 0.0
	sim.remove_zombie(z)
	if h == null:
		h = Hit.make(z, p, 0.0, [], "gun")
	var e: Dictionary = {"id": z.id, "ty": z.ty, "pos": z.pos, "head": h.head, "by": p.id if p != null else 0, "how": h.how, "dir": h.dir, "bits": z.status_bits}
	e.merge(h.extra)
	sim.ev("zdie", e)
	if p != null:
		p.kills += 1
		if h.head:
			p.heads += 1
		if h.how != "nuke" and z.ty != "boss":
			_pay_kill(sim, z, p, h)
	for m: SimModule in sim.on_kill:
		m.on_kill(z, p, h)
	sim.touch_state(false)

static func _pay_kill(sim: Sim, z: Zom, p: SimPlayer, h: Hit) -> void:
	var pts: Dictionary = Data.tables["economy"]["points"]
	var melee: bool = MELEE_HOWS.has(h.how)
	var n: float = float(pts["melee"] if melee else pts["power"] if h.has_tag("ability") else pts["head"] if h.head else pts["kill"])
	n = float(Data.tables["zombies"].get(z.ty, Hit.EMPTY).get("points", n))
	n = p.stats.ask("kill_points", n, h.tags) * sim.income() * float(sim.grid.flags.get("income_mul", 1.0))
	if z.ty == "hound":
		n *= float(sim.grid.flags.get("hound_pay_mul", 1.0))
	h.paid = roundi(n) * (2 if sim.fx_on("double") else 1)
	sim.points(p, roundi(n), "melee" if melee else "head" if h.head else "kill")
