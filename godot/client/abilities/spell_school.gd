class_name SpellSchool
extends Node3D
## Base of one school's looks: what its spells do on screen, for me and for everybody else. abilities.gd calls these.

var ab: SpellCasting
var ctx

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	ready_up()

func ready_up() -> void:
	pass

## A cast starts: mine at the press, others' when the sim says so.
func begin(_s: SpellShow) -> void:
	pass

## The sim confirmed my cast. e = its `cast` event.
func confirmed(_s: SpellShow, _e: Dictionary) -> void:
	pass

## The sim refused my cast: take it off the screen.
func refused(s: SpellShow, _why: String) -> void:
	s.over = true

## A `spell` event about it: land, tell, at, end ... s is null when I joined later than the cast.
func heard(_s: SpellShow, _e: Dictionary) -> void:
	pass

## I pressed the button of a spell that is still running. True = it dealt with it.
func again(_s: SpellShow) -> bool:
	return false

func tick(_dt: float) -> void:
	pass

func reset() -> void:
	pass

static func smooth(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)

## Fast out, a bit too far, back. 0..1 -> 0..1
static func pop(k: float) -> float:
	k = clampf(k, 0.0, 1.0) - 1.0
	return 1.0 + 2.7 * k * k * k + 1.7 * k * k

static func damp(rate: float, dt: float) -> float:
	return 1.0 - exp(-rate * dt)

## Seconds a big blast takes to its edge: the sim runs outward too, so what the ring touches is what it hits.
static func wave_secs(r: float) -> float:
	return maxf(0.2, r / float(Data.t("abilities").get("wave", 40.0)) / 0.8)
