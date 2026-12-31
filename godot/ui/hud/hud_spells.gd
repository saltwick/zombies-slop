class_name HudSpells
extends HudPart
## My spells, one button per slot, right of the mana: picture, key, what it waits for. An empty slot stays as an empty ring.

const AT := Vector2(588, 134)
const STEP := 100.0
var _sig: Array = []
var _left: float = 0.0

func setup() -> void:
	anchor(Control.PRESET_CENTER_BOTTOM, Vector2(0, 14), Vector2(700, 190)) # the same sheet as HudVitals

func tick(_dt: float) -> void:
	var v: HudVitals = hud.part("HudVitals") as HudVitals
	var sig: Array = []
	var list: Array = ctx.me.get("spells", [])
	var left: float = -50.0 if list.size() > 2 else 0.0 # a third one would lie on the guns
	if _left != left:
		_left = left
		for part: HudPart in [self, v]:
			part.offset_transform_enabled = true
			part.offset_transform_position = Vector2(left, 0)
	for i: int in list.size():
		var id: String = str(list[i])
		if id == "":
			sig.append([i, "", 0, false, false])
		else:
			sig.append([i, id, roundi(v.cooldown(id) * 10.0), v.no_cost() or v._pays(id, 0.0), ctx.abilities != null and ctx.abilities.input.in_hand == id])
	if sig != _sig:
		_sig = sig
		queue_redraw()

func _draw() -> void:
	var ci: RID = get_canvas_item()
	var v: HudVitals = hud.part("HudVitals") as HudVitals
	for s: Array in _sig:
		var c: Vector2 = AT + Vector2(STEP * int(s[0]), 0)
		var action: String = SpellInput.KEYS[mini(int(s[0]), 2)]
		if s[1] == "":
			var ring: PackedVector2Array = Sketch.circle(c, 36.0, int(s[0]) + 3, 0.035, 26)
			Sketch.fill(ci, ring, Color(Pal.NIGHT_DEEP, 0.35))
			Sketch.line(ci, ring, Color(Pal.PAPER_LIGHT, 0.45), 2.5)
			v.key_cap(ci, c, action, 0.55)
			continue
		var row: Dictionary = Data.row("spells", s[1])
		if s[4]:
			Sketch.fill(ci, Sketch.circle(c, 47.0, 7, 0.03, 26), Color(Pal.PAPER_LIGHT, 0.8))
		v._ability(self, c, str(row.get("icon", s[1])), action, int(s[2]) * 0.1, AbilityRules.cooldown(ctx.stats, s[1]) if ctx.stats else float(row.get("cd", 1.0)), s[3], Pal.SCHOOL.get(str(row.get("school", "")), Pal.GOLD))
