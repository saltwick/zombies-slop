class_name Trail
extends RefCounted
## The flight recorder. Every line is on disk before the next step runs, so the last line stands even when the game dies without a word. Any thread may write.
## One file per run in user://runs/: `<stamp>_<pid>.open.log` while it runs, `.log` after a clean end, `.crash.log` when nobody said goodbye (the next start finds out).
## Nothing here is ever sent anywhere, and addresses, links and names are not written. How to read one: docs/CRASHES.md.
## No autoload is used in here: tests, tools and worker threads call it at any time. Without open() every call does nothing.

const DIR := "user://runs/"
const KEEP := 30                      # clean runs
const KEEP_CRASHES := 30
const SAME := 3                       # the same error is written this often, then at 10, 100, 1000 ...

static var path: String = ""
static var _file: FileAccess
static var _lock := Mutex.new()
static var _names: Dictionary = {}    # thread id -> name
static var _last: Dictionary = {}     # thread name -> [msec, text], what each one did last
static var _beats: Dictionary = {}    # thread name -> [msec, most ms of silence, already told]
static var _counts: Dictionary = {}   # what happens too often for a line each, told once a second
static var _errors: Dictionary = {}   # text -> times
static var _logger: Logger
static var _private_hosts: PackedStringArray = []

## Engine and diagnostic errors can contain a URL. Redact it before saving a line or a crash breadcrumb.
static func protect_host(hostname: String) -> void:
	if hostname.is_empty():
		return
	_lock.lock()
	if not _private_hosts.has(hostname):
		_private_hosts.append(hostname)
	_lock.unlock()

static func _redact(text: String) -> String:
	for hostname: String in _private_hosts:
		text = text.replacen(hostname, "[private]")
	return text

static func redact(text: String) -> String:
	_lock.lock()
	var safe := _redact(text)
	_lock.unlock()
	return safe

class Ear:
	extends Logger
	## Everything the engine and print() say, with the script lines that led there.
	func _log_message(message: String, error: bool) -> void:
		Trail.write("ERR" if error else "say", message.strip_edges(false, true))

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, kind: int, stacks: Array[ScriptBacktrace]) -> void:
		var what: String = "%s (%s:%d %s)" % [rationale if rationale else code, file, line, function]
		if Trail.again(what):
			return
		for s: ScriptBacktrace in stacks:
			if not s.is_empty():
				what += "\n" + s.format(4, 4)
		Trail.write(["ERROR", "warn", "SCRIPT ERROR", "SHADER ERROR"][clampi(kind, 0, 3)], what)

static func open(dir: String = DIR) -> void:
	if _file:
		return
	DirAccess.make_dir_recursive_absolute(dir)
	path = dir + "%s_%d.open.log" % [Time.get_datetime_string_from_system().replace(":", "-"), OS.get_process_id()]
	var opened := FileAccess.open(path, FileAccess.WRITE)
	if opened == null:
		path = ""
		return
	_lock.lock()
	_file = opened
	_lock.unlock()
	thread("main")
	_logger = Ear.new()
	OS.add_logger(_logger)

## The clean end.
static func close() -> void:
	if _file == null:
		return
	mark("closed")
	OS.remove_logger(_logger)
	_lock.lock()
	_file = null
	_logger = null
	_names.clear()
	_last.clear()
	_counts.clear()
	_errors.clear()
	_beats.clear()
	_lock.unlock()
	DirAccess.rename_absolute(path, path.replace(".open.log", ".log"))
	path = ""

## Call first in every thread.
static func thread(name: String) -> void:
	_lock.lock()
	if _file:
		_names[OS.get_thread_caller_id()] = name
	_lock.unlock()

## A step: written at once. Say what is about to happen, not what is done.
static func mark(text: String) -> void:
	write("*", text)

static func write(kind: String, text: String) -> void:
	_lock.lock()
	if _file:
		text = _redact(text)
		var ms: int = Time.get_ticks_msec()
		var who: String = _names.get(OS.get_thread_caller_id(), "t%d" % OS.get_thread_caller_id())
		if kind == "*":
			_last[who] = [ms, text]
		_file.store_line("%9.3f %-5s %s %s" % [ms / 1000.0, who, kind, text])
		_file.flush() # into the system's hands: survives us
	_lock.unlock()

static func count(what: String) -> void:
	_lock.lock()
	if _file == null:
		_lock.unlock()
		return
	_counts[what] = _counts.get(what, 0) + 1
	_lock.unlock()

static func take_counts() -> String:
	_lock.lock()
	var all: Dictionary = _counts
	_counts = {}
	_lock.unlock()
	var out: PackedStringArray = []
	for k: String in all:
		out.append("%s %d" % [k, all[k]])
	return ", ".join(out)

## True when this error has been written often enough.
static func again(what: String) -> bool:
	_lock.lock()
	if _file == null:
		_lock.unlock()
		return false
	var n: int = _errors.get(what, 0) + 1
	_errors[what] = n
	_lock.unlock()
	if n <= SAME:
		return false
	if n in [10, 100, 1000, 10000, 100000]:
		write("ERROR", "%d times now: %s" % [n, what])
	return true

## "I am alive". Silence for longer than `most` ms is a line of its own, see hung(). most = 0: signs off.
static func beat(name: String, most: int) -> void:
	_lock.lock()
	if _file == null:
		_lock.unlock()
		return
	if most > 0:
		var b: Array = _beats.get(name, [])
		if b.is_empty() or b[2]:
			_beats[name] = [Time.get_ticks_msec(), most, false]
		else:
			b[0] = Time.get_ticks_msec()
			b[1] = most
	else:
		_beats.erase(name)
	_lock.unlock()

## Watchdog thread only: writes down who has stopped, once per stop.
static func hung() -> void:
	var said: PackedStringArray = []
	_lock.lock()
	var now: int = Time.get_ticks_msec()
	for name: String in _beats:
		var b: Array = _beats[name]
		if not b[2] and now - int(b[0]) > int(b[1]):
			b[2] = true
			said.append("%s has not moved for %.1f s" % [name, (now - int(b[0])) / 1000.0])
	_lock.unlock()
	for s: String in said:
		write("HANG", s + ". " + lasts())

## What every thread did last.
static func lasts() -> String:
	_lock.lock()
	var out: PackedStringArray = []
	for who: String in _last:
		out.append("%s: %s (%.1f s ago)" % [who, _last[who][1], (Time.get_ticks_msec() - int(_last[who][0])) / 1000.0])
	_lock.unlock()
	return "" if out.is_empty() else "Last steps: " + "; ".join(out)

## Files of runs that never said goodbye get their real name. Returns the new ones, oldest first. Also throws old runs away.
static func sort_out(dir: String = DIR) -> PackedStringArray:
	var found: PackedStringArray = []
	var clean: PackedStringArray = []
	var bad: PackedStringArray = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".open.log"):
			if dir + f == path or alive(f.get_slice("_", 1).to_int()):
				continue
			var to: String = f.replace(".open.log", ".crash.log")
			if DirAccess.rename_absolute(dir + f, dir + to) == OK: # on Windows this fails while the other copy still runs, which is right
				found.append(dir + to)
				bad.append(to)
		elif f.ends_with(".crash.log"):
			bad.append(f)
		elif f.ends_with(".log"):
			clean.append(f)
	bad.sort()
	clean.sort()
	for i: int in clean.size() - KEEP:
		DirAccess.remove_absolute(dir + clean[i])
	for i: int in bad.size() - KEEP_CRASHES:
		DirAccess.remove_absolute(dir + bad[i])
		found.erase(dir + bad[i])
	return found

static func alive(pid: int) -> bool:
	return pid == OS.get_process_id() or (OS.get_name() == "Linux" and DirAccess.dir_exists_absolute("/proc/%d" % pid))
