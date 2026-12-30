class_name WeaponSlots
extends RefCounted
## My guns, kept in step with my row from the server. The server decides what I own and which one a new gun replaces; I decide which one I hold.

signal switched                    # another gun is in the hands now
signal refilled(slot: WeaponSlot)

var list: Array[WeaponSlot] = []
var index: int = 0
var grenades: int = 2
var extra: int = 0                 # more grenades from glow-ups
var _server_index: int = -1

func active() -> WeaponSlot:
	return list[index] if index >= 0 and index < list.size() else null

func reset() -> void:
	list.clear()
	index = 0
	_server_index = -1
	grenades = int(Data.row("combat", "grenade").get("start", 2))

## Everything that changes my numbers, as effect sources. The row carries them ready made.
static func sources_of(me: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if me.has("fx"):
		out.assign(me["fx"])
		return out
	for p: Variant in me.get("perks", []):
		out.append("perk:" + str(p))
	if str(me.get("gloves", "plain")) != "plain":
		out.append("glove:" + str(me["gloves"]))
	return out

## Returns true when the gun in the hands is another one than before.
func sync(me: Dictionary, down: bool) -> bool:
	var old: WeaponSlot = active()
	var src: Array[String] = sources_of(me)
	var fresh: Array[WeaponSlot] = []
	var mine := Stats.new()
	mine.rebuild(src)
	extra = roundi(mine.value("grenades", 0.0))
	for row: Dictionary in me.get("weapons", []):
		var s: WeaponSlot = _find(str(row["id"]), bool(row.get("pap", false))) # by id: slots shift when a gun breaks
		if s != null:
			s.refresh(row, src, me.get("buffs", []))
		else:
			s = WeaponSlot.make(row, src, me.get("buffs", []))
		fresh.append(s)
	list = fresh
	var cur: int = int(me.get("cur", 0))
	if down:
		index = Rules.hand_slot(me.get("weapons", []))
	elif _server_index != cur or active() == null:
		index = clampi(cur, 0, maxi(0, list.size() - 1))
	_server_index = cur
	if active() != old:
		switched.emit()
		return true
	return false

func _find(id: String, pap: bool) -> WeaponSlot:
	for s: WeaponSlot in list:
		if s.id == id and s.pap == pap:
			return s
	return null

func select(i: int) -> bool:
	if i < 0 or i >= list.size() or i == index:
		return false
	index = i
	switched.emit()
	return true

func hand_index() -> int:
	for i: int in list.size():
		if Rules.is_handgun(list[i].id):
			return i
	return 0

## slot = "all" or a number.
func on_ammo(slot: Variant) -> void:
	for i: int in list.size():
		if (slot is String and slot == "all") or (not slot is String and int(slot) == i):
			list[i].fill()
			refilled.emit(list[i])
	if slot is String and slot == "all":
		grenades = maxi(grenades, int(Data.row("combat", "grenade").get("max", 4)) + extra)

func on_round(n: int) -> void:
	if n > 1:
		var g: Dictionary = Data.row("combat", "grenade")
		grenades = mini(int(g.get("max", 4)) + extra, grenades + int(g.get("perRound", g.get("per_round", 2))) + extra)
