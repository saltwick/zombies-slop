class_name Carousel
extends RefCounted
## The round collider is the deck. Only the centre post can stop a rider or a shot.

var center: Vector3
var radius: float
var speed: float

func _init(row: Dictionary) -> void:
	center = MapCompiler.vec(row["at"]) + Vector3.UP * float(row["h"])
	radius = float(row["r"])
	speed = float(MapLoader.table("res://data/attractions.json")["carousel"]["radians_per_second"])

func over(p: Vector3, margin: float = 0.0) -> bool:
	var x: float = p.x - center.x
	var z: float = p.z - center.z
	return x * x + z * z <= (radius + margin) * (radius + margin)

func holds(p: Vector3, margin: float = 0.0) -> bool:
	return absf(p.y - center.y) < 0.01 and over(p, margin)

func angle(state: Dictionary, now: float) -> float:
	return maxf(0.0, now - float(state.get("power_at", 0.0))) * speed if state.get("power", false) else 0.0

func turn(p: Vector3, radians: float) -> Vector3:
	return center + (p - center).rotated(Vector3.UP, radians)

func tangent(p: Vector3) -> Vector3:
	return Vector3.UP.cross(p - center) * speed
