class_name MockCtx
extends RefCounted
## An invented game for the gallery: a Ctx full of believable numbers, without server, player or world.

class Hands extends Node:
	var ammo: Dictionary = {"mag": 23, "reserve": 184, "capacity": 30, "endless": false}
	var reloading: bool = false
	var grenades: int = 3
	var knife_out: bool = false
	var ads: float = 0.0
	var bloom: float = 0.3
	var scoped: bool = false
	var slots := WeaponSlots.new()
	var knife: Dictionary = {"out": false}
	var pressed: Array[String] = []        # what the wheel asked for
	func press(action: String) -> void: pressed.append(action)
	func enabled() -> bool: return true

class Magic extends Node:
	var selected: String = "fireball"
	var cds: Dictionary = {"blip": 0.0, "fireball": 0.0, "ward": 3.4}
	var wheel_open: bool = false
	var input := Taken.new()
	func select(_school: String, spell: String) -> void: selected = spell

class Taken extends RefCounted:
	var in_hand: String = ""
	func take_in_hand(id: String) -> void: in_hand = id

static func player(id: int, name: String, color: int, more: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"id": id, "name": name, "color": color, "points": 3480, "kills": 61, "heads": 22, "downs": 1, "revives": 2, "hp": 100, "maxHp": 100, "down": false, "dead": false, "bleed": 0, "rev": 0.0, "ping": 28,
		"perks": [], "weapons": [{"id": "pistol", "tier": 0, "pap": false, "mods": []}], "cur": 0, "knife": "bowie", "gloves": "plain", "glow": [], "schools": {}, "spells": ["", ""], "bought": [], "slots": 2, "quests": [], "bananas": 0, "fx": []}
	r.merge(more, true)
	return r

static func make(host: Node) -> Ctx:
	var c := Ctx.new()
	c.my_id = 1
	c.time = 100.0
	c.me = player(1, "Rat Dad", 0, {"points": 12840, "kills": 214, "heads": 88, "revives": 4, "downs": 2, "hp": 212, "maxHp": 290, "ping": 0, "bananas": 1,
		"perks": ["jug", "speed", "stam", "luck"], "knife": "karambit", "gloves": "driver", "cur": 1,
		"weapons": [{"id": "pistol", "tier": 3, "pap": false, "mods": ["ricochet", "fifth_bang"], "sig": false}, {"id": "smg", "tier": 2, "pap": true, "el": "ice", "mods": ["ricochet"], "sig": true}, {"id": "shotgun", "tier": 4, "pap": false, "mods": []}],
		"glow": ["thick_skin", "thick_skin", "double_jump", "heavy_handed"], "quests": [{"id": "double_jump", "n": 3, "need": 5}],
		"spells": ["fireball", "ward"], "bought": ["fireball", "ward", "halo"], "slots": 3, "schools": {"blip": {"ups": ["far", "quick"]}}})
	c.G = {"phase": "play", "map": "classic", "difficulty": "normal", "seed": 48213, "round": 14, "left": 23, "inter": 0.0, "quiet": true, "power": true, "price_mul": 1.0, "rules": ["fog", "double_boxes"], "layout": {"seed": 48213, "picks": {}},
		"quest": {"step": 1, "placed": 2, "held": 1}, "fx": {"insta": 21.0, "double": 4.0},
		"players": [c.me, player(2, "Plank Enjoyer", 1, {"points": 9120, "kills": 160, "hp": 64, "maxHp": 140}), player(3, "Gary the Damp", 2, {"points": 420, "hp": 0, "down": true, "bleed": 17.0, "ping": 61, "downs": 6}), player(4, "Granny Two-Guns", 4, {"points": 21350, "kills": 301, "hp": 140, "maxHp": 140, "ping": 143})]}
	var p := Player.new() # the real one, never set up: it stands still
	p.mover = Mover.new()
	p.mover.pos = Vector3(20, 0, 20)
	p.mover.vel = Vector3(3, 0, 1)
	p.mana = 62.0
	p.spectating = 2
	c.player = p
	var w := Hands.new()
	w.slots.sync(c.me, false)
	var a := Magic.new()
	for n: Node in [p, w, a]:
		host.add_child(n)
	c.weapons = w
	c.abilities = a
	c.scene = Node3D.new()
	host.add_child(c.scene)
	return c
