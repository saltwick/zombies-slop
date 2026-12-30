class_name SpellKeys
extends Node
## Everything I can hold, for the wheel (ui/hud/hud_wheel.gd): guns, grenades, spells, knife, always in the same places. Taking a gun draws it. Grenade, spell
## and knife come into the hand, the left mouse uses them once and the gun is back by itself. A tap on the wheel key: the gun I had before.
## The spells' own keys are client/abilities/spell_input.gd.

var ctx: Ctx
var _gun: int = -1                     # the slot in my hands, and the one before
var _before: int = -1
var _wait: String = ""                 # "nade" or "knife": waits for the left mouse
var _busy: bool = false                # and has been used

func setup(c: Ctx) -> void:
	ctx = c
	ctx.spell_keys = self
	name = "SpellKeys"
	ctx.on("welcome", func(_e: Dictionary) -> void: forget())
	ctx.on("phase", func(e: Dictionary) -> void: if str(e.get("now", "")) != "play": forget())

func forget() -> void:
	_gun = -1
	_before = -1
	_wait = ""
	_busy = false

## The spells I carry, in the order of their slots.
static func known(c: Ctx) -> Array[String]:
	var out: Array[String] = []
	for id: Variant in c.me.get("spells", []):
		if str(id) != "":
			out.append(str(id))
	return out

static func key_of(c: Ctx, id: String) -> String:
	var i: int = (c.me.get("spells", []) as Array).find(id)
	return Controls.label(SpellInput.KEYS[i]) if i >= 0 and i < SpellInput.KEYS.size() else ""

## [{kind: gun | nade | spell | knife, i, id, ok}] clockwise from the top. A place that is empty stays where it is, id "".
func items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var guns: Array = ctx.me.get("weapons", [])
	for i: int in maxi(guns.size(), int(ctx.me.get("slots", 2))):
		out.append({"kind": "gun", "i": i, "id": str(guns[i]["id"]) if i < guns.size() else "", "ok": i < guns.size()})
	var n: int = ctx.weapons.slots.grenades if ctx.weapons else 0
	out.append({"kind": "nade", "i": n, "id": "grenade", "ok": n > 0})
	var spells: Array = ctx.me.get("spells", [])
	for i: int in spells.size():
		out.append({"kind": "spell", "i": i, "id": str(spells[i]), "ok": str(spells[i]) != ""})
	out.append({"kind": "knife", "i": 0, "id": str(ctx.me.get("knife", "bowie")), "ok": true})
	return out

func take(it: Dictionary) -> void:
	drop()
	var w: Node = ctx.weapons
	match str(it["kind"]):
		"gun": w.press("slot%d" % (int(it["i"]) + 1))
		"spell": ctx.abilities.input.take_in_hand(it["id"])
		"nade", "knife":
			_wait = str(it["kind"])
			_busy = false
			if _wait == "knife":
				w.press("slot4")
			else:
				w.view.hold_grenade()

func drop() -> void:
	if _wait == "nade" and ctx.weapons and not _busy:
		ctx.weapons.view.put_grenade_back()
	_wait = ""
	if ctx.abilities:
		ctx.abilities.input.in_hand = ""

## False = there is only this one.
func last_gun() -> bool:
	drop()
	if ctx.weapons.knife.out:
		ctx.weapons.press("slot%d" % (_gun + 1))
		return true
	if ctx.weapons.slots.list.size() < 2:
		return false
	var to: int = _before if _before >= 0 and _before < ctx.weapons.slots.list.size() and _before != ctx.weapons.slots.index else (ctx.weapons.slots.index + 1) % ctx.weapons.slots.list.size()
	ctx.weapons.press("slot%d" % (to + 1))
	return true

func _process(_dt: float) -> void:
	if ctx == null or ctx.weapons == null:
		return
	var now: int = ctx.weapons.slots.index
	if now != _gun:
		_before = _gun
		_gun = now
	if _wait == "":
		return
	if not ctx.weapons.enabled() or (_wait == "knife" and not ctx.weapons.knife.out):
		drop()
	elif _wait == "knife" and _busy and not ctx.weapons.knife.view.busy:
		_wait = ""
		ctx.weapons.knife.put_away()

func _input(event: InputEvent) -> void: # before the gun hears of it
	if _wait == "" or ctx == null or event.is_echo() or not ctx.playing() or ctx.menu_open():
		return
	if event.is_action_pressed("fire"):
		_busy = true
		if _wait == "nade":
			_wait = "thrown"
			ctx.weapons.press("grenade")
			get_viewport().set_input_as_handled()
	elif event.is_action_released("fire") and _wait == "thrown":
		_wait = ""
		ctx.weapons.release("grenade")
		get_viewport().set_input_as_handled()
	elif _wait == "nade":
		for a: String in ["ads", "slot1", "slot2", "slot3", "slot4", "next_weapon", "prev_weapon", "reload", "melee", "cast", "cast2", "cast3"]:
			if event.is_action_pressed(a): # something else after all
				drop()
				return
