class_name SimHost
extends RefCounted
## Runs one Room in its own thread: game ticks at 20 Hz, messages as soon as they arrive (within 2 ms), so a hit is confirmed without waiting for a tick.
## Everything crosses the border through two mutex guarded lists. Nothing else is shared.

const TICK := 0.05
const NAP_USEC := 2000

var code: String = ""
var _thread := Thread.new()
var _mutex := Mutex.new()
var _inbox: Array = []                # [peer, message]
var _outbox: Array = []               # Room.packets
var _stop: bool = false
var _info: Dictionary = {}            # last published numbers, see stats()
var _ring := PackedFloat32Array()

var _scripts: Array[GDScript] # pin the cache while this worker can instantiate modules

func start(opts: Dictionary) -> void:
	Layout.rule_table()
	MapRows.bodies()
	SlideBuild.table()
	Trail.mark("start a sim thread")
	_scripts = SimModules.all()
	code = str(opts.get("code", ""))
	_info = {"avg": 0.0, "p99": 0.0, "max": 0.0, "late": 0, "ticks": 0, "people": 0, "phase": "lobby", "round": 0, "zombies": 0, "empty_ms": 0}
	_thread.start(_run.bind(opts.duplicate(true)), Thread.PRIORITY_HIGH)

## Blocks until the thread is done, a few ms at most.
func stop() -> void:
	Trail.mark("stop the sim thread")
	_mutex.lock()
	_stop = true
	_mutex.unlock()
	if _thread.is_started():
		_thread.wait_to_finish()

func running() -> bool:
	return _thread.is_alive()

func push(peer: int, m: Dictionary) -> bool:
	_mutex.lock()
	if _inbox.size() >= 2048 and peer != GameServer.LOCAL and m.t not in ["@gone", "@relay"]:
		_mutex.unlock()
		return false
	_inbox.append([peer, m]) # LocalLink owns a deep copy, WsServer hands over its decoded packet
	_mutex.unlock()
	return true

func take() -> Array:
	_mutex.lock()
	var out: Array = _outbox
	_outbox = []
	_mutex.unlock()
	return out

## Tick times in ms over the last 10 s, for the debug overlay: avg p99 max, late = ticks started over 25 ms behind plan.
func stats() -> Dictionary:
	_mutex.lock()
	var out: Dictionary = _info.duplicate()
	_mutex.unlock()
	return out

func _run(opts: Dictionary) -> void:
	var me: String = "sim" + code
	Trail.thread(me)
	Trail.mark("set up the room")
	var room := Room.new()
	room.setup(opts, _scripts)
	var due: int = Time.get_ticks_usec()
	var last: int = due
	var late: int = 0
	var ticks: int = 0
	while true:
		_mutex.lock()
		var stop_now: bool = _stop
		var mail: Array = _inbox
		_inbox = []
		_mutex.unlock()
		if stop_now:
			break
		Trail.beat(me, 3000)
		for row: Array in mail:
			room.handle(row[0], row[1])
		var now: int = Time.get_ticks_usec()
		if now >= due:
			late += 1 if now - due > 25000 else 0
			if not room.paused:
				room.tick(clampf((now - last) / 1000000.0, 0.001, 0.1))
			last = now
			due += int(TICK * 1000000.0)
			if due < now - 200000: # fell far behind (loading, a suspended laptop): do not race to catch up
				due = now + int(TICK * 1000000.0)
			_note(Time.get_ticks_usec() - now)
			ticks += 1
			_publish(room, ticks, late)
		if not room.packets.is_empty():
			_mutex.lock()
			if _outbox.size() + room.packets.size() <= 8192:
				_outbox.append_array(room.packets)
			else:
				# The main thread stalled. Preserve departures and let the next state resync.
				for row: Array in room.packets:
					if row[0] is String and _outbox.size() < 8448:
						_outbox.append(row)
			_mutex.unlock()
			room.packets = []
		OS.delay_usec(NAP_USEC)
	Trail.mark("dispose the room")
	room.dispose()
	Trail.mark("room is gone")
	Trail.beat(me, 0)

func _note(usec: int) -> void:
	if _ring.size() >= 200:
		_ring.remove_at(0)
	_ring.append(usec / 1000.0)

func _publish(room: Room, ticks: int, late: int) -> void:
	var fresh: Dictionary = _info.duplicate()
	if ticks % 10 == 0:
		var sorted: PackedFloat32Array = _ring.duplicate()
		sorted.sort()
		var sum: float = 0.0
		for v: float in sorted:
			sum += v
		fresh["avg"] = sum / sorted.size()
		fresh["p99"] = sorted[int(sorted.size() * 0.99) - 1 if sorted.size() > 100 else -1]
		fresh["max"] = sorted[-1]
	fresh["late"] = late
	fresh["ticks"] = ticks
	fresh["people"] = room.humans()
	fresh["phase"] = room.sim.G.get("phase", "lobby")
	fresh["round"] = int(room.sim.G.get("round", 0))
	fresh["zombies"] = room.sim.zombies.size()
	fresh["errors"] = room.sim.errors
	fresh["empty_ms"] = Time.get_ticks_msec() - room.empty_since if room.humans() == 0 else 0
	_mutex.lock()
	_info = fresh
	_mutex.unlock()
