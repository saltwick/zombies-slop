class_name SpotAim
extends RefCounted
## Which of the things in front of an altar, the tutor or a bench I mean. Looking does the choosing: the one closest to the crosshair, from side to side only,
## and the one I had already gets a little more room so it does not flicker. Reaches further than other things, so it can be used on the run.

const SWAP: Array[String] = ["interact", "cast", "cast2", "cast3"] # which key puts a new mod where

var ctx: Ctx
var last: String = ""                 # "altar_a#1"
var _me: Dictionary = {}

func _init(c: Ctx) -> void:
	ctx = c

## My row as this machine knows it right now: which gun and which spell I hold is my own business and the host hears it later.
static func me_of(c: Ctx) -> Dictionary:
	var me: Dictionary = c.me.duplicate()
	if c.weapons and c.weapons.get("slots"):
		me["cur"] = c.weapons.slots.index
	if c.abilities:
		me["spell"] = c.abilities.selected
	return me

## What stands there for me, with what only I know: whether there is room for more bullets.
static func spots(c: Ctx, item: Dictionary, me: Dictionary) -> Array[Dictionary]:
	var list: Array[Dictionary] = Spots.of(item, c.G, me, c.stats)
	if item["kind"] == "bench" and not list.is_empty() and list[0]["cost"] > 0 and c.weapons and c.weapons.get("slots"):
		var s: WeaponSlot = c.weapons.slots.active()
		if s and s.id == list[0]["gun"] and s.full() and s.reserve >= s.reserve_max:
			list[0].merge({"ok": false, "why": "filled", "cost": 0}, true)
	return list

## The target for client/interact.gd, {} when it is out of reach or behind me. `score` is comparable with other things to use.
func target(item: Dictionary) -> Dictionary:
	var c: Dictionary = Spots.cfg()
	var p: Vector3 = ctx.player.pos
	var at: Vector3 = item["pos"]
	var gap := Vector2(at.x - p.x, at.z - p.z)
	if gap.length() > float(c["reach"]) or absf(at.y - p.y) > 2.2:
		return {}
	var list: Array[Dictionary] = spots(ctx, item, me_of(ctx))
	var where: PackedVector3Array = Spots.places(item, list.size())
	var best: int = -1
	var least: float = deg_to_rad(float(c["side"]))
	var step: float = float(Spots.cfg(item["kind"])["gap"])
	for i: int in list.size():
		if list[i].is_empty():
			continue
		var d := Vector2(where[i].x - p.x, where[i].z - p.z)
		var off: float = absf(angle_difference(atan2(-d.x, -d.y), ctx.player.yaw)) if d.length() > 0.35 else 0.0
		if "%s#%d" % [item["id"], i] == last:
			off -= float(c["sticky"]) * atan2(step * 0.5, maxf(0.5, d.length()))
		if off < least:
			least = off
			best = i
	if best < 0 or not _sees(where[best]):
		return {}
	var s: Dictionary = list[best]
	var says: Dictionary = SpotText.prompt(s, Rules.quiet(ctx.G) and ShopMenu.has_page(str(item["kind"])))
	if s.has("swap") and says.has("keys"):
		says["mods"] = true
		for i: int in mini(s["swap"].size(), SWAP.size()):
			says["keys"].append([KeyCap.label_for(SWAP[i]), Data.text("spot_instead", {"name": UiData.name_of("mod", str(s["swap"][i]))})])
	elif says.has("keys"):
		for id: String in SpellKeys.known(ctx):
			says["keys"].append([SpellKeys.key_of(ctx, id), Data.text("spot_instead", {"name": UiData.name_of("spells", id)})])
	return {"type": "spot", "id": "%s#%d" % [item["id"], best], "item": item, "spot": best, "offer": s, "hold": false,
		"score": gap.length() - 1.2 + (1.0 - cos(maxf(0.0, least))) * 4.0, "prompt": says}

func _sees(at: Vector3) -> bool:
	var eye: Vector3 = ctx.player.pos + Vector3.UP * 1.5
	var d: float = eye.distance_to(at)
	return d < 0.6 or ctx.grid.ray(eye, (at - eye) / d, d) >= d - 0.35

## slot = the slot whose key was pressed, -1 = F.
func buy(t: Dictionary, slot: int = -1) -> void:
	ctx.emit("spot_press", {"id": t["item"]["id"], "i": t["spot"], "want": t["offer"]["id"]})
	ctx.send({"t": "use", "id": t["item"]["id"], "spot": t["spot"], "want": t["offer"]["id"]}.merged({"slot": slot} if slot >= 0 else {}))
