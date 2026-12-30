class_name WeaponKind
extends RefCounted
## What pulling the trigger means for one `kind` of weapon in weapons.json. To add one: client/weapons/kinds/<kind>.gd, extend this, done.
## frame() runs while the gun is in the hands and free to act; idle() on every other frame; tick() always.

var w: Weapons
var ctx

func setup(weapons: Weapons) -> void:
	w = weapons
	ctx = weapons.ctx

## Default: load when dry, otherwise pull the trigger.
func frame(_dt: float, s: WeaponSlot) -> void:
	if s.mag <= 0 and s.reserve > 0:
		w.start_reload()
	elif w.wants_shot(s):
		if s.mag > 0:
			fire(s)
		else:
			w.dry_click()

func fire(_s: WeaponSlot, _count: int = 1) -> void:
	w.dry_click()

func idle() -> void:
	pass

func tick(_dt: float) -> void:
	pass

## A new game or a new gun: forget half finished business.
func reset() -> void:
	pass

func uses_ads() -> bool:
	return true

## True = R is handled here (a thrown gun, a called back lid).
func reload(_s: WeaponSlot) -> bool:
	return false

func reloads() -> bool:
	return true

## True = V hits with this weapon itself, the knife stays away (same rules and message as a slash).
func bashes() -> bool:
	return false

## True while this weapon blocks hits (slower walking, no sprint).
func blocking() -> bool:
	return false

## Extra motion on top of the usual animation, after everything else. `v` is the Viewmodel.
func pose(_v: Viewmodel, _dt: float) -> void:
	pass
