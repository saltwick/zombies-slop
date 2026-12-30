class_name KeepSmooth
extends RefCounted
## Decides when the picture has to get cheaper and when it may get better again. Settings does what `level` says:
## the first levels only lower the render scale, every level after those takes the quality one preset down.

const SCALES := [1.0, 0.85, 0.72, 0.6]
const WINDOW := 2.5         # seconds of one measurement
const SLOW := 40.0          # below this it gets cheaper
const FINE := 56.0          # above this for `calm` seconds it gets better
const CALM := 10.0
const CALM_MAX := 320.0
const STALL := 0.5          # one frame this long is loading, not slowness

var level: int = 0
var fps: float = 60.0
var calm: float = CALM      # doubles every time a step up turns out to be too much
var _last: int = 0
var _span: float = 0.0
var _frames: int = 0
var _wait: int = 2          # measurements to skip after a change
var _good: float = 0.0
var _bad: int = 0           # two slow measurements in a row count, one is an explosion
var _since_up: float = INF

func scale() -> float:
	return SCALES[mini(level, SCALES.size() - 1)]

## The player chose something: what they chose, in full.
func restart() -> void:
	level = 0
	calm = CALM
	_since_up = INF
	_settle()
	pause()

func pause() -> void:
	_last = 0
	_span = 0.0
	_frames = 0

func _settle() -> void:
	_wait = 2
	_good = 0.0
	_bad = 0

## Every frame. usec = clock, most = frames the screen or the limit allows, levels = how low it may go. True when level changed.
func frame(usec: int, most: float, levels: int) -> bool:
	var dt: float = (usec - _last) / 1000000.0
	var first: bool = _last == 0
	_last = usec
	if first:
		return false
	if dt > STALL:
		_span = 0.0
		_frames = 0
		return false
	_span += dt
	_frames += 1
	if _span < WINDOW:
		return false
	fps = _frames / _span
	var secs: float = _span
	_span = 0.0
	_frames = 0
	_since_up += secs
	if _wait > 0:
		_wait -= 1
		return false
	if fps < minf(SLOW, most * 0.8):
		_good = 0.0
		_bad += 1
		if _bad < 2 or level >= levels:
			return false
		if _since_up < 30.0:
			calm = minf(calm * 2.0, CALM_MAX)
		level += 1
		_settle()
		return true
	_bad = 0
	_good = _good + secs if fps > minf(FINE, most * 0.93) else 0.0
	if level == 0 or _good < calm:
		return false
	level -= 1
	_since_up = 0.0
	_settle()
	return true
