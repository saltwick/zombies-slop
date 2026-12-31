class_name HudWheel
extends HudPart
## Hold X: everything I can hold on a paper wheel (client/spell_keys.gd). Push the mouse towards it, let go. A quick tap draws the gun I had before.
## Places stay put, so the direction can be learned.

const DEAD := 26.0
const LEASH := 110.0
const TAP := 0.18
var open: bool = false
var _v := Vector2.ZERO
var _hot: int = -1
var _t: float = 0.0
var _k: float = 0.0
var items: Array[Dictionary] = []

func _input(event: InputEvent) -> void:
	if ctx == null or not hud.playing():
		return
	if event.is_action_pressed("wheel") and not event.is_echo() and not open:
		if not hud.is_menu_open() and not ctx.me.get("down", false) and not ctx.me.get("dead", false):
			show_wheel()
	elif event.is_action_released("wheel") and open:
		_commit()
	elif open and event is InputEventMouseMotion:
		_v = (_v + (event as InputEventMouseMotion).screen_relative).limit_length(LEASH)
		_aim()

func show_wheel() -> void:
	if ctx.spell_keys == null or ctx.weapons == null:
		return
	items = (ctx.spell_keys as SpellKeys).items()
	open = true
	_v = Vector2.ZERO
	_hot = -1
	_t = 0.0
	_tell(true)
	queue_redraw()

func _tell(on: bool) -> void:
	if ctx.abilities and ctx.abilities.get("wheel_open") != null:
		ctx.abilities.set("wheel_open", on)

func _aim() -> void:
	var was: int = _hot
	_hot = -1 if _v.length() < DEAD else wrapi(roundi((_v.angle() + PI / 2) / (TAU / items.size())), 0, items.size())
	if _hot != was:
		Ui.sound("ui_hover")
	queue_redraw()

func _commit() -> void:
	open = false
	_tell(false)
	var keys: SpellKeys = ctx.spell_keys as SpellKeys
	if _hot < 0:
		if _t < TAP and keys.last_gun():
			Ui.sound("ui_click")
	elif not items[_hot]["ok"]:
		hud.toast(Data.text("wheel_empty_" + str(items[_hot]["kind"])), Pal.MAGIC)
		ctx.sound("deny")
	else:
		keys.take(items[_hot])
		Ui.sound("ui_click")
	queue_redraw()

## {icon, name, note, tone, key} of one place.
func _look(it: Dictionary) -> Dictionary:
	var id: String = it["id"]
	match str(it["kind"]):
		"gun":
			var out: Dictionary = {"icon": UiData.icon_of("weapon", id) if id != "" else "slot", "name": "", "note": Data.text("wheel_empty"), "tone": Pal.GOLD, "key": Controls.label("slot%d" % (int(it["i"]) + 1))}
			if it["ok"]:
				out["name"] = UiData.gun_name(ctx.me["weapons"][it["i"]])
				var w: WeaponSlot = ctx.weapons.slots.list[it["i"]] if int(it["i"]) < ctx.weapons.slots.list.size() else null
				out["note"] = "%d / %d" % [w.mag, w.reserve] if w and not w.kind in ["melee", "shield"] else ""
			return out
		"nade": return {"icon": "grenade", "name": Data.text("wheel_nade"), "note": "x%d" % int(it["i"]), "tone": Pal.TEAL, "key": Controls.label("grenade")}
		"knife": return {"icon": "knife", "name": UiData.name_of("knife", id), "note": "", "tone": Pal.PINK, "key": Controls.label("melee")}
	var row: Dictionary = Data.row("spells", id)
	var note: String = Data.text("wheel_empty")
	if id != "":
		var cd: float = float(ctx.abilities.cds.get(id, 0.0))
		note = Data.text("wheel_cd", {"n": ceili(cd)}) if cd > 0.05 else Data.text("wheel_mana", {"n": roundi(AbilityRules.mana_cost(ctx.stats, id))})
	return {"icon": str(row.get("icon", "glow_ability")), "name": str(row.get("name", "")), "note": note, "tone": Pal.SCHOOL.get(str(row.get("school", "")), Pal.MAGIC), "key": Controls.label(SpellInput.KEYS[mini(int(it["i"]), 2)])}

func tick(dt: float) -> void:
	if open and Controls.using_pad:
		_v = Controls.stick(true) * LEASH
		_aim()
	_t += dt
	var was: float = _k
	_k = move_toward(_k, 1.0 if open else 0.0, dt / 0.1)
	if _k != was or open:
		queue_redraw()
	if open and (ctx.me.get("down", false) or hud.is_menu_open()):
		open = false
		_tell(false)

## What the thing under the pointer does, with my numbers.
func _line(it: Dictionary) -> String:
	match str(it["kind"]):
		"spell": return UiData.fill(AbilityRules.numbers(ctx.stats, it["id"])) if it["ok"] else Data.text("wheel_empty_spell")
		"gun": return Data.text("wheel_draw") if it["ok"] else Data.text("wheel_empty_gun")
	return Data.text("wheel_pad_use", {"key": Controls.label("fire")}) if Controls.using_pad and it["ok"] else Data.text("wheel_use" if it["ok"] else "wheel_empty_nade")

func _draw() -> void:
	if _k <= 0.0 or items.is_empty():
		return
	var ci: RID = get_canvas_item()
	var c: Vector2 = size * 0.5
	var n: int = items.size()
	var step: float = TAU / n
	var pop: float = 0.86 + 0.14 * _k
	draw_rect(Rect2(Vector2.ZERO, size), Color(Pal.NIGHT_DEEP, 0.42 * _k))
	for i: int in n:
		var a: float = -PI / 2 + i * step
		var hot: bool = i == _hot
		var o: Vector2 = c + Vector2.from_angle(a) * (16.0 if hot else 0.0)
		var pts := PackedVector2Array()
		var gap: float = 0.035
		for q: int in 11:
			pts.append(o + Vector2.from_angle(a - step * 0.5 + gap + (step - gap * 2) * q / 10.0) * 246.0 * pop * (1.0 + Sketch._n(i, q) * 0.012))
		for q: int in range(10, -1, -1):
			pts.append(o + Vector2.from_angle(a - step * 0.5 + gap * 2 + (step - gap * 4) * q / 10.0) * 96.0 * pop)
		var known: bool = items[i]["ok"]
		var l: Dictionary = _look(items[i])
		Sketch.shape(ci, pts, Color(l["tone"] if hot and known else (Pal.PAPER_LIGHT if known else Color("#a097c0")), _k), 4.0, Vector2(5, 7), 3.0 if hot else 0.0)
		var m: Vector2 = o + Vector2.from_angle(a) * 172.0 * pop
		if known:
			icon(str(l["icon"]), m + Vector2(0, -20), 80 if hot else 66, Color(1, 1, 1, _k))
		var nm: String = l["name"]
		var fs: int = 21
		while fs > 14 and Sketch.width(UiTheme.display, nm, fs) > 112:
			fs -= 1
		Sketch.text(ci, UiTheme.display, m + Vector2(0, 34), nm, fs, Color(Pal.INK, _k), 0, 1)
		Sketch.text(ci, UiTheme.bold, m + Vector2(0, 54 if known else 8), l["note"], 17, Color(Pal.INK, _k * 0.85), 0, 1)
		var wide: float = maxf(15.0, Sketch.width(UiTheme.display, l["key"], 19) * 0.5 + 8.0)
		var cap := Vector2.from_angle(a)
		cap *= (236.0 + (wide - 15.0) * absf(cap.x) + 16.0 * maxf(0.0, cap.y)) * pop      # off the words, however long the name of the button
		KeyCap.draw_cap(ci, Rect2(o + cap - Vector2(wide, 14), Vector2(wide * 2.0, 28)), l["key"])
	Sketch.shape(ci, Sketch.circle(c, 80, 3, 0.03, 26), Color(Pal.NIGHT, 0.95 * _k), 4.0, Vector2(3, 5))
	draw_circle(c + _v * 0.5, 9, Color(Pal.INK, _k))
	draw_circle(c + _v * 0.5, 6, Color(Pal.GOLD, _k))
	var line: String = Data.text("wheel_pad" if Controls.using_pad else "wheel_hint") if _hot < 0 else _line(items[_hot])
	var para := TextParagraph.new()
	para.width = 620
	para.alignment = HORIZONTAL_ALIGNMENT_CENTER
	para.add_string(line, UiTheme.bold, 21)
	var r := Rect2(c.x - 340, c.y + 272, 680, para.get_size().y + 24)
	Sketch.shape(ci, Sketch.rect(r, 9, 9, 3), Color(Pal.PAPER_LIGHT, _k), 3.2, Vector2(4, 6))
	para.draw(ci, r.position + Vector2(30, 12), Color(Pal.INK, _k))
