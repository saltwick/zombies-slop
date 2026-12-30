extends SimModule
## The Gun Wash, once per gun: more damage and ammo, a new name. From epic on the gun's signature wakes up (Guns.wake), below it comes out with a random element.
## A second visit rolls another element. Prices and "already done" are in core/rules.gd, sim/shop.gd takes the points.

func on_use(p: SimPlayer, item: Dictionary) -> bool:
	if not str(item.get("kind", "")) in ["machine", "pap"]:
		return false
	var w: Dictionary = p.weapon()
	if w.is_empty():
		return false
	if not w["pap"]:
		wash(p, w)
	elif str(w["el"]) != "":
		w["el"] = _other(w["el"])
		sim.refresh_stats(p)
		_tell(p, w, true)
	else:
		return false
	return true

func wash(p: SimPlayer, w: Dictionary) -> void:
	var first: bool = not w.pap
	w["pap"] = true
	if first and w.id == "cards" and sim.module("cards"):
		sim.module("cards").deck_for(p).washed()
	if Guns.tier_of(w) < Guns.EPIC:
		w["el"] = _other("")
	sim.refresh_stats(p)
	_tell(p, w, false)
	sim.send_state() # the client fills the bigger magazine it knows about
	if w.id != "cards":
		sim.ev("ammo", {"pid": p.id, "slot": p.weapons.find(w)})

func _other(not_this: String) -> String:
	return sim.pick((Progress.cfg("wash")["elements"] as Array).filter(func(el: String) -> bool: return el != not_this))

func _tell(p: SimPlayer, w: Dictionary, again: bool) -> void:
	sim.ev("buy", {"pid": p.id, "what": w["id"], "kind": "pap"})
	sim.ev("wash", {"pid": p.id, "w": w["id"], "el": w["el"], "sig": w["sig"], "again": again})

func dev(p: SimPlayer, m: Dictionary) -> bool:
	if m.get("cmd") != "wash":
		return false
	wash(p, p.weapon())
	return true
