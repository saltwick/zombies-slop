class_name HudGun
extends HudPart
## Bottom right: what is in my hands. Big number = shots before reload. Tier has a shape and a colour, mods and element are little stickers.

var _last_gun: Dictionary
var _last_ammo: Dictionary
var _grenades := -1
var _reload := false
var _pulse: float = 0.0
var _swap: float = 0.0
var _cur: String = ""
var _deck_revision: int = -1

func setup() -> void:
	anchor(Control.PRESET_BOTTOM_RIGHT, Vector2(24, 16), Vector2(430, 210))

func _gun() -> Dictionary:
	var list: Array = ctx.me.get("weapons", [])
	var i: int = int(ctx.me.get("cur", 0))
	return list[i] if i >= 0 and i < list.size() else {}

func _ammo() -> Dictionary:
	var a: Variant = ctx.weapons.get("ammo") if ctx.weapons else null
	if a is Dictionary:
		return a
	var d: Dictionary = Data.row("weapons", str(_gun().get("id", "")))
	return {"mag": int(d.get("mag", 0)), "reserve": int(d.get("reserve", 0)), "capacity": int(d.get("mag", 1)), "endless": str(d.get("kind", "")) in ["melee", "shield"]}

func _get_w(key: String, or_else: Variant) -> Variant:
	var v: Variant = ctx.weapons.get(key) if ctx.weapons else null
	return v if v != null else or_else

func tick(dt: float) -> void:
	var w: Dictionary = _gun()
	var a: Dictionary = _ammo()
	var knife: bool = bool(_get_w("knife_out", ctx.me.get("kout", false)))
	var grenades: int = _get_w("grenades", 0)
	var reload_active: bool = _get_w("reloading", false)
	var id: String = "knife" if knife else str(w.get("id", ""))
	if id == "cards" and ctx.weapons is Weapons and _deck_revision != ctx.weapons.kinds.cards.revision:
		_deck_revision = ctx.weapons.kinds.cards.revision
		queue_redraw()
	if id != _cur:
		_cur = id
		_swap = 1.0
		_teach(id)
	if _swap > 0.0:
		_swap = maxf(0.0, _swap - dt * 6.0)
		queue_redraw()
	if _low(a) or reload_active:
		_pulse = fmod(_pulse + dt, 1.0)
		queue_redraw()
	if _last_gun != w or _last_ammo != a or _grenades != grenades or _reload != reload_active:
		_last_gun = w
		_last_ammo = a
		_grenades = grenades
		_reload = reload_active
		queue_redraw()

## The blade works in a way nobody guesses: said the first three times it is in the hand.
func _teach(id: String) -> void:
	var seen: Variant = Settings.value("blade_hint")
	var n: int = int(seen) if seen != null else 0
	if n < 3 and bool(Data.row("weapons", id).get("airKill", false)):
		Settings.put("blade_hint", n + 1)
		hud.toast(Data.text("hint_blade", {"name": UiData.name_of("weapon", id)}), Pal.CYAN)

func _low(a: Dictionary) -> bool:
	return not bool(a.get("endless", false)) and int(a.get("mag", 0)) <= ceili(int(a.get("capacity", 1)) * 0.25)

func _draw() -> void:
	var ci: RID = get_canvas_item()
	var w: Dictionary = _gun()
	if w.is_empty():
		return
	var a: Dictionary = _ammo()
	var knife: bool = bool(_get_w("knife_out", ctx.me.get("kout", false)))
	var right: float = size.x
	var slide: float = _swap * _swap * 40.0
	var tier: String = UiData.tier_of(w)
	var gun: String = UiData.name_of("knife", str(ctx.me.get("knife", "bowie"))) if knife else UiData.gun_name(w)
	# name on a strip in the tier's colour, the tier's shape in front
	var fs: int = 27
	var tw: float = minf(300.0, Sketch.width(UiTheme.display, gun, fs))
	var c: Color = Pal.tier(tier) if not knife else Pal.LOOT.get(str(UiData.row("knife", str(ctx.me.get("knife", "bowie"))).get("rarity", "grey")), Pal.GREY)
	var strip := Rect2(right - tw - 58 + slide, 62, tw + 54, 38)
	Sketch.shape(ci, Sketch.turned(Sketch.rect(strip, gun.length(), 6, 2), -0.012, strip.get_center()), c, 3.2, Vector2(3, 5))
	Sketch.text(ci, UiTheme.display, Vector2(strip.end.x - 14, 90), gun, fs, Pal.PAPER_LIGHT if tier in ["rare", "epic"] and not knife else Pal.on(c), 0, 2)
	icon("knife" if knife else "tier_" + tier, Vector2(strip.position.x + 4, 80), 52)
	# extras: element, mods, signature
	var x: float = right - 18
	var extras: Array[String] = []
	if not knife:
		if bool(w.get("sig", false)):
			extras.append(str(UiData.row("sig", str(w["id"])).get("icon", "credits")))
		if str(w.get("el", "")) != "":
			extras.append({"shock": "lightning"}.get(str(w["el"]), str(w["el"])))
		for m: Variant in w.get("mods", []):
			extras.append(UiData.icon_of("mod", str(m)))
	for e: String in extras:
		icon(e, Vector2(x, 42), 36)
		x -= 38
	# ammo
	if knife or bool(a.get("endless", false)):
		icon("infinity", Vector2(right - 52, 136), 86)
	elif w.id == "cards" and ctx.weapons is Weapons:
		var deck: WeaponKind = ctx.weapons.kinds.cards
		ink_text(Vector2(right - 5, 158), str(deck.left), 69, Pal.PAPER_LIGHT, 2)
		var front: int = deck.index()
		if front >= 0:
			# The hand beside the name, in aim order. The front card has a gold rim.
			for i: int in deck.hand.size():
				var card_id: String = deck.hand[(front + i) % deck.hand.size()].c
				var rect := Rect2(strip.position.x - 42 - i * 18, 64 if i == 0 else 71, 15, 22)
				draw_rect(rect.grow(2), Pal.NIGHT_DEEP)
				draw_rect(rect, CardFaces.ink(card_id))
				if i == 0:
					draw_rect(rect.grow(1), Pal.GOLD, false, 3)
			var id: String = deck.hand[front].c
			var label: String = Data.row("cards", id).name
			ink_text(Vector2(right - 89, 130), label, 27, Pal.PAPER_LIGHT, 2)
			if not deck.playable(id):
				ink_text(Vector2(right - 89, 158), Data.text("toys.need_fusion" if id == "fusion" else "toys.need_big"), 21, Pal.GOLD, 2)
			else:
				ink_text(Vector2(right - 89, 158), Data.text("toys.kind_" + str(Data.row("cards", id).kind)), 21, Pal.CYAN, 2)
		elif deck.heart and deck.left == 0:
			ink_text(Vector2(right - 89, 146), Data.text("toys.wait"), 26, Pal.GOLD, 2)
	else:
		var low: bool = _low(a)
		var spare: String = "/ %d" % int(a.get("reserve", 0))
		var sw: float = ink_text(Vector2(right - 4, 154), spare, 34, Pal.PAPER if int(a.get("reserve", 0)) > 0 else Pal.RED, 2)
		var beat: float = sin(_pulse * TAU) * 3.0 if low else 0.0
		var mag: String = "..." if _get_w("reloading", false) else str(int(a.get("mag", 0)))
		var mw: float = ink_text(Vector2(right - sw - 16, 158), mag, int(78 + beat), Pal.RED if low else Pal.PAPER_LIGHT, 2)
		if low and not _get_w("reloading", false) and int(a.get("reserve", 0)) > 0:
			var k := Rect2(right - sw - mw - 62, 116, 34, 32)
			KeyCap.draw_cap(ci, k, KeyCap.label_for("reload"), _pulse > 0.5)
			icon("speed", k.get_center() + Vector2(-38, 0), 34)
	# slots, knife, grenades
	x = right - 2
	var n: int = int(_get_w("grenades", 0))
	ink_text(Vector2(x, 201), str(n), 28, Pal.PAPER_LIGHT if n > 0 else Pal.GREY, 2)
	icon("grenade", Vector2(x - 36, 190), 40, Color.WHITE if n > 0 else Color(0.6, 0.6, 0.7))
	KeyCap.draw_cap(ci, Rect2(x - 86, 178, 26, 25), KeyCap.label_for("grenade"))
	x -= 104
	var list: Array = ctx.me.get("weapons", [])
	var cur: int = int(ctx.me.get("cur", 0))
	for i: int in range(3, -1, -1):
		var on: bool = (i == 3 and knife) or (i == cur and not knife)
		var have: bool = i == 3 or i < list.size()
		x -= 56
		var cell := Rect2(x, 174 if not on else 168, 50, 32 if not on else 38)
		var tone: Color = Pal.PAPER_LIGHT if on else Color("#4a4078")
		Sketch.shape(ci, Sketch.rect(cell, i + 3, 6, 1), tone if have else Color(Pal.NIGHT_DEEP, 0.6), 2.6, Vector2(2, 3))
		if have:
			draw_texture_rect(UiIcon.tex("knife") if i == 3 else UiIcon.gun(str(list[i]["id"])), Rect2(cell.position + Vector2(10, -3), Vector2(38, 38)), false)
		Sketch.text(ci, UiTheme.display, cell.position + Vector2(3, 15), Controls.label("slot%d" % (i + 1)), 17, Pal.PAPER_LIGHT, 6)
