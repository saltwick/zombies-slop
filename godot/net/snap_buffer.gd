class_name SnapBuffer
extends RefCounted
## The last snapshots and the shared clock. Says between which two we draw right now.
## Drawn time = server time - delay. The delay follows the connection: about 65 ms when steady, up to 250 ms when packets come in clumps.

const MIN_DELAY := 0.065
const MAX_DELAY := 0.25
const MAX_AHEAD := 0.1                # keep moving this long when nothing new arrives
const KEEP := 16

var delay: float = 0.1
var a: Dictionary = {}                # {ts, z, p}
var b: Dictionary = {}
var k: float = 0.0                    # 0 = a, 1 = b, a little over 1 = guessed ahead
var serial: int = 0                   # changes whenever a or b does

var _list: Array[Dictionary] = []
var _offset: float = INF              # server clock minus ours; the fastest packet is the honest one
var _jitter: float = 0.0
var _last_b: float = -1.0
var _frame: float = 0.016

func clear() -> void:
	_list.clear()
	_offset = INF
	_jitter = 0.0
	_last_b = -1.0
	a = {}
	b = {}
	serial += 1

func push(s: Dictionary, now: float) -> void:
	var ts: float = s["ts"]
	if not _list.is_empty():
		var last: float = _list[-1]["ts"]
		if ts < last - 2.0:
			clear()
		elif ts <= last:
			return
	var o: float = ts - now
	if _offset == INF or absf(o - _offset) > 1.5:
		_offset = o
	elif o > _offset:
		_offset = o
	else:
		_jitter = maxf(_jitter, _offset - o - _frame) # a hiccup of my own frame is not the network's fault
		_offset += (o - _offset) * 0.01
	_list.append(s)
	if _list.size() > KEEP:
		_list.pop_front()

## The server's clock stood still for a while: find it again with the next packet, keep what is drawn.
func resync() -> void:
	_offset = INF
	_jitter = 0.0

## Length of the last frame, told before the packets of this one are pushed.
func note_frame(dt: float) -> void:
	_frame = maxf(dt, _frame * 0.8)

## Server time as it is now, for effects that must line up.
func server_now(now: float) -> float:
	return now + _offset if _offset != INF else 0.0

## Call once per frame. False = nothing to draw yet.
func sample(now: float, dt: float) -> bool:
	if _list.is_empty():
		return false
	_jitter = maxf(0.0, _jitter - maxf(0.01, _jitter * 0.5) * dt)
	delay = move_toward(delay, clampf(0.055 + _jitter * 1.2, MIN_DELAY, MAX_DELAY), dt * 0.08)
	var rt: float = now + _offset - delay
	var i: int = _list.size() - 1
	while i > 0 and _list[i]["ts"] > rt:
		i -= 1
	if i == _list.size() - 1 and i > 0: # late: run on past the newest one for a moment
		i -= 1
	a = _list[i]
	b = _list[mini(i + 1, _list.size() - 1)]
	var span: float = b["ts"] - a["ts"]
	k = 1.0 if span <= 0.0 else clampf((rt - a["ts"]) / span, 0.0, 1.0 + MAX_AHEAD / span)
	if i > 1:
		_list = _list.slice(i - 1)
	if b["ts"] != _last_b:
		_last_b = b["ts"]
		serial += 1
	return true
