class_name GunSpring
extends RefCounted
## Damped spring for three axes, solved exactly, so recoil looks the same at 40 and at 400 fps.

var x: Vector3 = Vector3.ZERO      # offset from rest
var v: Vector3 = Vector3.ZERO      # per second
var hz: float = 6.0                # how fast it swings back
var damp: float = 0.6              # 1 = no overshoot, lower = wobblier

func _init(hz_: float = 6.0, damp_: float = 0.6) -> void:
	hz = hz_
	damp = damp_

func push(impulse: Vector3) -> void:
	v += impulse

func reset() -> void:
	x = Vector3.ZERO
	v = Vector3.ZERO

func step(dt: float) -> Vector3:
	var w: float = TAU * hz
	var z: float = clampf(damp, 0.05, 0.999)
	var wd: float = w * sqrt(1.0 - z * z)
	var e: float = exp(-z * w * dt)
	var c: float = cos(wd * dt)
	var s: float = sin(wd * dt)
	var b: Vector3 = (v + x * z * w) / wd
	var nx: Vector3 = (x * c + b * s) * e
	v = (b * wd * c - x * wd * s) * e - nx * z * w
	x = nx
	return x

## The impulse that makes a resting spring peak at `peak`.
func impulse_for(peak: Vector3) -> Vector3:
	var w: float = TAU * hz
	var z: float = clampf(damp, 0.05, 0.999)
	var k: float = sqrt(1.0 - z * z)
	return peak * w * exp(z / k * atan2(k, z))
