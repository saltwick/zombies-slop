class_name FxKit
extends SimRig
## SimRig with helpers for the effects tests: give things, shoot, run a single action, read boons.

var aims: Array = []           # calls to free_cast when the real spells are not there

class FakeMagic extends SimModule:
	var casts: Array = []
	func free_cast(p: SimPlayer, spell: String, mul: float, aim: String, ctx: Dictionary) -> void:
		casts.append({"p": p, "spell": spell, "mul": mul, "aim": aim, "ctx": ctx})

## Puts a stand-in under the name "abilities": these tests look at what is asked for, not at the spell.
func fake_magic() -> FakeMagic:
	var m := FakeMagic.new()
	m.sim = sim
	sim._by_name["abilities"] = m
	return m

func gun(id: String, tier: int = -1, mods: Array = [], washed: bool = false, q: SimPlayer = null) -> Dictionary:
	var o: SimPlayer = q if q != null else p
	sim.give_weapon(o, id, tier)
	for i: int in o.weapons.size():
		if o.weapons[i]["id"] == id:
			o.cur = i
	var w: Dictionary = o.weapon()
	w["mods"] = mods.duplicate()
	w["pap"] = washed
	sim.refresh_stats(o)
	return w

func glow(id: String, q: SimPlayer = null) -> void:
	(sim.module("glowups") as Glowups).take(q if q != null else p, id)

func perk(id: String, q: SimPlayer = null) -> void:
	sim.module("perks").call("give", q if q != null else p, id)

## One bullet through the front door: checks, tags, hooks and all.
func shoot(z: Variant, head: bool = false, last: bool = false) -> void:
	var list: Array = (z if z is Array else [z]).map(func(o: Zom) -> Array: return [o.id, head])
	sim.message(p, {"t": "fire", "w": p.weapon()["id"], "o": p.pos + Vector3.UP * 1.5, "d": [Vector3.FORWARD]})
	sim.message(p, {"t": "hit", "w": p.weapon()["id"], "h": list, "last": last})

func hurt(z: Zom, amount: float, tags: Array = ["bullet", "gun"], more: Dictionary = {}) -> Hit:
	var h: Hit = Hit.make(z, p, amount, PackedStringArray(tags))
	for k: String in more:
		h.set(k, more[k])
	sim.hit(h)
	return h

func act(action: String, e: Dictionary, ctx: Dictionary = {}, q: SimPlayer = null) -> void:
	var o: SimPlayer = q if q != null else p
	ctx.merge({"pos": o.pos, "row": {"source": "test", "key": "test" + action}})
	SimActions.run(sim, action, o, ctx, e)

func boons(what: String = "") -> Array:
	return events(read(), "boon").filter(func(m: Dictionary) -> bool: return what == "" or m["what"] == what)

func row(q: SimPlayer = null) -> Dictionary:
	return WorldState.player_row(sim, q if q != null else p)

func rh() -> float:
	return Hooks.rh(sim)

## Puts a thing on the map next to the player and presses F.
func use(kind: String, more: Dictionary = {}, q: SimPlayer = null) -> void:
	var o: SimPlayer = q if q != null else p
	var id: String = "t_" + kind + str(more.get("perk", ""))
	sim.grid.items[id] = {"id": id, "kind": kind, "pos": o.pos + Vector3(1, 0, 0)}.merged(more)
	sim.now += 1.0
	sim.message(o, {"t": "use", "id": id})
