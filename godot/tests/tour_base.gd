class_name TourBase
extends Scenario
## What the tour scenarios share: a free patch of floor, zombies where I want them, real key and mouse input,
## a record of every server event, and one printed line per checked item: "TOUR | area | id | state | what was seen".

var keys := PlayKeys.new()
var home := Vector3.ZERO
var home_yaw: float = 0.0
var heard: Array[Dictionary] = []      # every server event since the last mark()
var area: String = "tour"
var _seen_text: PackedStringArray = []

func options() -> Dictionary:
	return {"map": "classic", "seed": 8} # no house rules on this seed

## Called at the start of run(): quiet map, god mode, nothing spawning by itself.
func begin() -> void:
	add_child(keys)
	ctx.on("event", func(e: Dictionary) -> void:
		if str(e.get("k", "")) not in ["zhit", "pts"] or heard.size() < 4000:
			heard.append(e))
	dev("god")
	dev("calm", {"on": true})
	await wait(1.2) # the loading curtain
	find_room()
	await clean()
	await home_again()

func report(id: String, state: String, what: String) -> void:
	print("TOUR | %s | %s | %s | %s" % [area, id, state, what])

func verdict(id: String, ok: bool, what: String) -> void:
	report(id, "ok" if ok else "WRONG", what)

# ---- the floor ----
func find_room() -> void:
	var best: float = 0.0
	var from: Vector3 = ctx.player.pos
	for ix: int in range(-6, 7):
		for iz: int in range(-6, 7):
			var p: Vector3 = from + Vector3(ix * 1.5, 0.0, iz * 1.5)
			if ctx.grid.blocked(p, 0.5, 1.8, 0.1) or absf(ctx.grid.floor_at(p + Vector3(0, 0.5, 0), p.y) - from.y) > 0.1:
				continue
			for a: int in 8:
				var y: float = a * TAU / 8.0
				var d := Vector3(-sin(y), 0.0, -cos(y))
				var l: float = INF
				for s: float in [-0.25, 0.0, 0.25]:
					l = minf(l, ctx.grid.ray(p + Vector3(0, 1.2, 0), d.rotated(Vector3.UP, s), 26.0))
				for s: float in [-0.5, 0.0, 0.5]: # and nothing low in the way: the ray above looks over crates
					l = minf(l, ctx.grid.ray(p + Vector3(d.z, 0.0, -d.x) * s + Vector3(0, 0.3, 0), d, 26.0))
				if l > best:
					best = l
					home = p
					home_yaw = y
	home = fwd(2.0) if best > 8.0 else home
	print("[tour] room of %.1f m at %s" % [best, home])

func fwd(m: float, side: float = 0.0) -> Vector3:
	return home + Vector3(-sin(home_yaw), 0.0, -cos(home_yaw)) * m + Vector3(cos(home_yaw), 0.0, -sin(home_yaw)) * side

func home_again() -> void:
	keys.let_go()
	ctx.player.vel = Vector3.ZERO
	await tp(home, home_yaw)
	ctx.player.pitch = 0.0

## Nothing left over from the last check.
func clean() -> void:
	keys.let_go()
	dev("killall")
	dev("forget")
	dev("freeze", {"on": false})
	await wait(0.25)

## A real round start, which the tour's calm would otherwise swallow. Sets how tough the dev spawns are.
func new_round(n: int) -> void:
	dev("calm", {"on": false})
	dev("round", {"n": n})
	await frames(3)
	dev("calm", {"on": true})
	await wait(0.2)
	dev("killall")
	await wait(0.5)

# ---- places on the map ----
## Stands me in front of a thing on the map, looking at it, and presses the use key. True when a menu or page came up.
func use_item(item: Dictionary, opens: bool = true) -> bool:
	var front := Vector3(float(item.get("fx", 0)), 0.0, float(item.get("fz", 1)))
	var sells: bool = Spots.sells(item) # several things to look at: the first one. Its page only opens in the quiet, for a held key
	var at_: Vector3 = Spots.places(item, 3)[0] if sells and not opens else item["pos"] + Vector3.UP * 1.1
	if sells and opens and not Rules.quiet(ctx.G):
		dev("break", {"n": 600})
	for d: float in [1.3, 1.7, 1.0]:
		var at: Vector3 = item["pos"] + front * d
		await tp(at, atan2(front.x, front.z))
		face(at_)
		await wait(0.3)
		if _aimed(item):
			break
	if not _aimed(item):
		print("[tour] no prompt for ", item["id"], " at ", item["pos"], ", got ", ctx.interact.target.get("id"))
		return false
	await keys.tap("interact", 0.5 if sells and opens else 0.06)
	if not opens:
		await wait(0.4)
		return true
	return await until(func() -> bool: return ctx.hud.shop.visible, 1.5)

func _aimed(item: Dictionary) -> bool:
	return str(ctx.interact.target.get("id", "")).get_slice("#", 0) == str(item["id"])

## A real mouse click on the button with this name in the open shop page. False when it is missing or grey.
func press_button(name_: String) -> bool:
	var b: Node = ctx.hud.shop.find_child(name_, true, false)
	if not b is Button or (b as Button).disabled or not (b as Button).is_visible_in_tree():
		print("[tour] no button ", name_, " ", b)
		return false
	await keys.click(b)
	await wait(0.4)
	return true

# ---- zombies ----
## One zombie exactly there (metres ahead of home, to the side). Returns its id, -1 when it did not show up.
func put(ahead: float, side: float = 0.0, ty: String = "walker") -> int:
	var had: Array = ctx.zombies.keys()
	dev("spawn", {"ty": ty, "pos": fwd(ahead, side)})
	var got: Array[int] = [-1]
	await until(func() -> bool:
		for id: int in ctx.zombies:
			if not had.has(id):
				got[0] = id
				return true
		return false, 2.0)
	await wait(0.28) # it climbs out first: frozen before that it stays "spawning", which nothing bumps or pushes
	return got[0]

## A formation: all spawned in one go and stopped together. One after the other the first ones walk off while the rest climb out.
func line_up(spots: Array, ty: String = "walker") -> Array[int]:
	await freeze(false)
	var had: Array = ctx.zombies.keys()
	for s: Vector2 in spots:
		dev("spawn", {"ty": ty, "pos": fwd(s.x, s.y)})
	await until(func() -> bool: return ctx.zombies.size() >= had.size() + spots.size(), 2.0)
	await wait(0.28)
	await freeze()
	await wait(0.3)
	var out: Array[int] = []
	for id: int in ctx.zombies:
		if not had.has(id):
			out.append(id)
	out.sort() # ids rise in the order asked for
	return out

## Stops all of them where they are.
func freeze(on: bool = true) -> void:
	dev("freeze", {"on": on})
	await wait(0.12)

func zed(id: int) -> ZView:
	return ctx.zombies.get(id)

func has_status(id: int, status: String) -> bool:
	var z: ZView = zed(id)
	return z != null and z.status & (1 << int(Data.row("statuses", status)["bit"])) != 0

func face(at: Vector3) -> void:
	look_at(at)

func aim_at(id: int, part: float = 0.55) -> void:
	var z: ZView = zed(id)
	if z:
		face(z.pos + Vector3.UP * z.height * part)

# ---- events ----
func mark() -> void:
	heard.clear()

func events(kind: String) -> Array[Dictionary]:
	return heard.filter(func(e: Dictionary) -> bool: return str(e.get("k", "")) == kind)

func saw(kind: String, most: float = 2.0, test: Callable = Callable()) -> bool:
	return await until(func() -> bool:
		return events(kind).any(func(e: Dictionary) -> bool: return not test.is_valid() or bool(test.call(e))), most)

## Damage the server told me about, for one zombie or for all of them.
func damage_to(id: int = -1) -> int:
	var n: int = 0
	for e: Dictionary in events("zhit"):
		if id < 0 or int(e.get("id", -2)) == id:
			n += int(e.get("n", 0))
	for e: Dictionary in events("zdie"):
		if id >= 0 and int(e.get("id", -2)) == id:
			n = maxi(n, 1)
	return n

# ---- my hands ----
func gun(id: String, tier: int = -1, pap: bool = false, mods: Array = []) -> void:
	dev("give", {"w": id, "tier": tier, "pap": pap, "mods": mods})
	await until(func() -> bool: return ctx.weapons.current == id, 2.0)
	await wait(0.45) # drawn
	dev("banana", {"n": 0})

func slot() -> WeaponSlot:
	return (ctx.weapons as Weapons).slots.active()

## One real click.
func shoot(secs: float = 0.08) -> void:
	keys.put("fire", true)
	await wait(secs)
	keys.put("fire", false)

## Damage of one real shot into a standing zombie.
func hit_once(id: int, part: float = 0.55, settle: float = 0.45) -> int:
	var w: Weapons = ctx.weapons
	await until(func() -> bool: return w.cd <= 0.0 and not w.reloading, 3.0)
	aim_at(id, part)
	await frames(2)
	mark()
	await shoot()
	await wait(settle)
	return damage_to(id)

# ---- menus ----
func find_label(root: Node, text: String, anywhere: bool = false) -> bool:
	for l: Node in root.find_children("*", "Label", true, false):
		if (text in (l as Label).text if anywhere else (l as Label).text.begins_with(text)) and (l as Label).is_visible_in_tree():
			return true
	return false

## Holds Tab, says whether the text stands on it, takes a picture.
func tab_shows(text: String, picture: String = "", anywhere: bool = false) -> bool:
	keys.put("score", true)
	await wait(0.5)
	var ok: bool = ctx.hud.tab.visible and find_label(ctx.hud.tab, text, anywhere)
	if picture != "":
		await shot(picture)
	keys.put("score", false)
	await wait(0.1)
	return ok

func finish_tour() -> void:
	keys.let_go()
