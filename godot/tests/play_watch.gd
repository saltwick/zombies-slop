class_name PlayWatch
extends Node
## The autopilot's notebook: script errors, slow frames, time per round, deaths, money, stuck moments, dead buttons, floating zombies, pictures.
## Written as .shots/<dir>/log.txt while it goes and as a summary at the end.

class Ear extends Logger:
	var lock := Mutex.new()
	var heard: Dictionary[String, int] = {}
	var fresh: PackedStringArray = []
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, traces: Array[ScriptBacktrace]) -> void:
		var at: String = "%s:%d %s" % [file, line, function]
		for t: ScriptBacktrace in traces:
			if t.get_frame_count() > 0:
				at = "%s:%d %s" % [t.get_frame_file(0), t.get_frame_line(0), t.get_frame_function(0)]
				break
		var key: String = "%s | %s | %s" % [["ERROR", "WARNING", "SCRIPT", "SHADER"][clampi(type, 0, 3)], rationale if rationale != "" else code, at]
		lock.lock()
		if not heard.has(key):
			fresh.append(key)
		heard[key] = heard.get(key, 0) + 1
		lock.unlock()

const SLOW := 1.0 / 60.0

var ctx: Ctx
var dir: String = ""
var every: float = 4.0
var ear := Ear.new()
var counts: Dictionary[String, int] = {}
var notes: Dictionary[String, int] = {}
var rounds: Array[String] = []
var mute: int = 40                    # frames not to count: pictures, building the game, my own thinking
var doing: String = ""                # what the pilot is up to, for the notes
var _file: FileAccess
var _last: int = 0
var _pic_t: float = 0.0
var _n: int = 0
var _frames: PackedFloat32Array = []
var _slow: Array[String] = []
var _bad_frames: int = 0
var _awful: int = 0
var _event: String = ""
var _event_at: float = -9.0
var _round: int = 0
var _round_at: float = 0.0
var _round_kills: int = 0
var _float_t: float = 0.0
var _off: Dictionary[int, int] = {}
var _was_down: bool = false
var _hp_low: float = INF
var _threads: Array[int] = []
var _most: int = 0

func begin(name_: String) -> void:
	dir = ProjectSettings.globalize_path("res://.shots/" + name_)
	DirAccess.make_dir_recursive_absolute(dir)
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	_file = FileAccess.open(dir.path_join("log.txt"), FileAccess.WRITE)
	OS.add_logger(ear)

func watch(c: Ctx) -> void:
	ctx = c
	mute = 40
	_round = 0
	_was_down = false
	c.on("event", func(e: Dictionary) -> void:
		var k: String = str(e.get("k", ""))
		counts[k] = counts.get(k, 0) + 1
		if k != "pts" and k != "zhit" and k != "fire":
			_event = k
			_event_at = c.time)
	c.on("dmg", func(e: Dictionary) -> void:
		if int(e.get("pid", -1)) == c.my_id:
			log_line("hurt %d by %s" % [int(e.get("amt", 0)), e.get("ty", e.get("why", "?"))])
			picture("hurt", 6.0))
	c.on("toast", func(e: Dictionary) -> void: log_line("toast %s" % [e.get("key", e)]))

func log_line(s: String) -> void:
	var t: float = ctx.time if ctx else 0.0
	var line: String = "%7.1f r%d %s" % [t, int(ctx.G.get("round", 0)) if ctx else 0, s]
	print("[play] ", line)
	if _file:
		_file.store_line(line)
		_file.flush()

## Something wrong. The first few of a kind are written with a picture.
func bad(kind: String, text: String, pic: bool = true) -> void:
	notes[kind] = notes.get(kind, 0) + 1
	if notes[kind] <= 6:
		log_line("BAD %s: %s" % [kind, text])
		if pic:
			picture("bad_" + kind)

var _pic_last: Dictionary[String, float] = {}

func picture(tag: String, gap: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var now: float = Time.get_ticks_msec() * 0.001
	if gap > 0.0 and now - _pic_last.get(tag, -99.0) < gap:
		return
	_pic_last[tag] = now
	_pic_t = 0.0
	mute = maxi(mute, 4)
	_n += 1
	var file: String = dir.path_join("%03d_r%d_%s.jpg" % [_n, int(ctx.G.get("round", 0)) if ctx else 0, tag])
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	mute = maxi(mute, 3)
	_threads.append(WorkerThreadPool.add_task(func() -> void: img.save_jpg(file, 0.9)))

## Several pictures in a row, for things that only show in motion.
func burst(tag: String, n: int = 8, gap: float = 0.05) -> void:
	for i: int in n:
		picture("%s_%d" % [tag, i])
		await get_tree().create_timer(gap).timeout

func _process(dt: float) -> void:
	var now: int = Time.get_ticks_usec()
	var ms: float = (now - _last) * 0.001
	_last = now
	for s: String in _new_errors():
		log_line("!! " + s)
	if ctx == null:
		return
	if mute > 0:
		mute -= 1
	elif ctx.playing():
		_frames.append(ms)
		if ms > SLOW * 1000.0:
			_bad_frames += 1
			_awful += int(ms > 50.0)
			_slow.append("%.0f ms at %.1f s, %d zombies, %s%s" % [ms, ctx.time, ctx.zombies.size(), doing, ", after %s" % _event if ctx.time - _event_at < 0.12 else ""])
	_pic_t += dt
	if every > 0.0 and _pic_t > every:
		picture("t")
	_most = maxi(_most, ctx.zombies.size())
	_state()
	_float_t += dt
	if _float_t > 0.5:
		_float_t = 0.0
		_feet()

func _new_errors() -> PackedStringArray:
	ear.lock.lock()
	var out: PackedStringArray = ear.fresh.duplicate()
	ear.fresh.clear()
	ear.lock.unlock()
	return out

func _state() -> void:
	var r: int = int(ctx.G.get("round", 0))
	if r != _round:
		if _round > 0:
			_end_round()
		_round = r
		_round_at = ctx.time
		_round_kills = int(ctx.me.get("kills", 0))
		log_line("ROUND %d, %d points, %s" % [r, int(ctx.me.get("points", 0)), App.debug_line()])
		picture("round")
	var is_down: bool = bool(ctx.me.get("down", false))
	if is_down != _was_down:
		_was_down = is_down
		log_line("I AM DOWN" if is_down else "up again")
		counts["my_downs"] = counts.get("my_downs", 0) + int(is_down)
		picture("down" if is_down else "up")

func _end_round() -> void:
	rounds.append("round %d: %.0f s, %d kills, %d points" % [_round, ctx.time - _round_at, int(ctx.me.get("kills", 0)) - _round_kills, int(ctx.me.get("points", 0))])

## Feet on the floor? Climbers, risers and the thrown are left out.
func _feet() -> void:
	for z: ZView in ctx.zombies.values():
		if z.state != E.ZS.CHASE and z.state != E.ZS.ATTACK or ctx.time - z.born < 2.0:
			continue
		var f: float = ctx.grid.floor_at(z.pos + Vector3.UP * 0.2)
		var off: float = z.pos.y - f
		if ctx.grid.node_at(z.pos + Vector3.UP * 0.3) < 0 and ctx.grid.blocked(z.pos, 0.05, z.height * 0.8):
			_strike(z, "zombie_in_wall", "%s %d at %s" % [z.type, z.id, z.pos])
		elif absf(off) > 0.4:
			_strike(z, "zombie_off_floor", "%s %d at %s is %.2f m off the floor, state %d act %d speed %.1f" % [z.type, z.id, z.pos, off, z.state, z.act, z.speed])
		else:
			_off.erase(z.id)

func _strike(z: ZView, kind: String, text: String) -> void: # twice in a row, so a step down a ledge does not count
	_off[z.id] = _off.get(z.id, 0) + 1
	if _off[z.id] == 2:
		bad(kind, text, false)

func finish() -> void:
	if ctx and _round > 0:
		_end_round()
	for t: int in _threads:
		WorkerThreadPool.wait_for_task_completion(t)
	_threads.clear()
	log_line("==== SUMMARY")
	for r: String in rounds:
		log_line(r)
	if not _frames.is_empty():
		var s: PackedFloat32Array = _frames.duplicate()
		s.sort()
		var sum: float = 0.0
		for v: float in s:
			sum += v
		log_line("frames %d, mean %.2f ms (%.0f fps), median %.2f, p99 %.2f, worst %.1f, over 16.7 ms: %d, over 50 ms: %d, most zombies %d" % [s.size(), sum / s.size(), 1000.0 * s.size() / sum, s[s.size() / 2], s[int(s.size() * 0.99)], s[-1], _bad_frames, _awful, _most])
		_slow.sort_custom(func(a: String, b: String) -> bool: return a.to_float() > b.to_float())
		for t: String in _slow.slice(0, 12):
			log_line("  slow " + t)
	log_line("counts %s" % [counts])
	log_line("notes %s" % [notes])
	for k: String in ear.heard:
		log_line("heard %dx %s" % [ear.heard[k], k])

func _exit_tree() -> void:
	for id: int in _threads: # a task nobody waited for makes the engine abort when it closes
		WorkerThreadPool.wait_for_task_completion(id)
	_threads.clear()
	OS.remove_logger(ear)
