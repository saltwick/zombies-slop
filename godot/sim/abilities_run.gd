class_name SpellRun
extends RefCounted
## A spell that takes time: a shot in the air, a wall being painted, somebody running. sim/abilities.gd keeps the list and calls tick() until it says false.

var m: Abilities
var c: SpellCast
var busy: bool = false        # the caster can cast nothing else meanwhile
var born: float

func _init(m_: Abilities, c_: SpellCast) -> void:
	m = m_
	c = c_
	born = m.sim.now

func tick(_dt: float) -> bool: return false          # 20 Hz. False = over
func press(_msg: Dictionary) -> bool: return false   # the caster pressed the same spell again. True = that was meant for this one
func hold(_msg: Dictionary) -> void: pass            # still aiming or working
func release(_msg: Dictionary) -> void: pass         # let go
func stop(_why: String) -> void: pass                # the caster went down, left or was moved. It is off the list already
func guard(_amount: float, _from: Vector3, _tags: PackedStringArray) -> bool: return false   # true = this blow does nothing to the caster
func catch_up(_p: SimPlayer) -> void: pass           # somebody joined: what they have to know that comes only once
func row(_out: Dictionary) -> void: pass             # what everybody should know, into the caster's player row
