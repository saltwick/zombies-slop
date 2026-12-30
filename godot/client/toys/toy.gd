class_name Toy
extends Node3D
## Base of one special weapon's looks. toys.gd makes it, calls tick() every frame and reset() when a game or phase starts over.

var toys: Toys
var ctx

func setup(t: Toys) -> void:
	toys = t
	ctx = t.ctx
	ready_up()

func ready_up() -> void:
	pass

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

static func set_all(list: Array[MeshInstance3D], key: StringName, value: Variant) -> void:
	for m: MeshInstance3D in list:
		m.set_instance_shader_parameter(key, value)
