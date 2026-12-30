extends Node
## Autoload `BlackBox`. Opens the flight recorder (core/trail.gd) and once a second writes how the game is doing. docs/CRASHES.md

var crashed: PackedStringArray = []   # reports of earlier runs that this start found
var _watch := Thread.new()
var _stop := Semaphore.new()
var show_report := false
var _since: float = 0.0
var _worst: float = 0.0
var _frames: int = 0

func _init() -> void:
	# Args loads after us. Do not rotate a player's reports on a test or script check.
	var testing := false
	for arg: String in OS.get_cmdline_args():
		if arg.get_base_dir().get_file() == "tests" and arg.ends_with(".tscn"):
			testing = true
	var args := OS.get_cmdline_user_args()
	if testing and not args.has("--record"):
		return
	var dir := "user://test-runs/" if testing else Trail.DIR
	Trail.open(dir)
	if Trail.path.is_empty():
		return
	crashed = Trail.sort_out(dir)
	if not testing and DisplayServer.get_name() != "headless":
		show_report = should_report(crashed, args, not OS.is_debug_build())

## A developer stopping a scenario or killing a window is common. Only trust a
## recorder line in debug builds. Release builds lack the engine crash handler.
static func should_report(files: PackedStringArray, args: PackedStringArray, release: bool) -> bool:
	if files.is_empty():
		return false
	for arg: String in args:
		if arg.trim_prefix("--").get_slice("=", 0) in ["scenario", "server", "test"]:
			return false
	if release:
		return true
	var file := FileAccess.open(files[-1], FileAccess.READ)
	while file and not file.eof_reached():
		var parts := file.get_line().strip_edges().split(" ", false)
		if parts.size() >= 3 and parts[0].is_valid_float() and parts[2] in ["CRASH", "HANG"]:
			return true
	return false

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = -200
	if Trail.path.is_empty():
		set_process(false)
		return
	_head()
	_watch.start(_guard, Thread.PRIORITY_LOW)

func _head() -> void:
	var v: Dictionary = Engine.get_version_info()
	Trail.write("run", "version %s, protocol %d, Godot %s, %s" % [ProjectSettings.get_setting("application/config/version", "?"), Protocol.VERSION, v["string"], "debug" if OS.is_debug_build() else "release"])
	Trail.write("run", "%s %s, %s, %d threads, %d MB memory" % [OS.get_distribution_name(), OS.get_version(), OS.get_processor_name(), OS.get_processor_count(), int(OS.get_memory_info().get("physical", 0)) >> 20])
	Trail.write("run", "%s, driver %s, %s, screen %s" % [RenderingServer.get_video_adapter_name(), " ".join(OS.get_video_adapter_driver_info()), DisplayServer.get_name(), DisplayServer.screen_get_size()])
	var opts: PackedStringArray = []
	for a: String in OS.get_cmdline_user_args(): # no addresses, no names
		opts.append(a.get_slice("=", 0) if a.contains("join") or a.contains("name") or a.contains("url") else a)
	Trail.write("run", "options: " + " ".join(opts))
	for f: String in crashed:
		Trail.write("run", "an earlier run ended without a goodbye: " + f)

func _process(dt: float) -> void:
	var ms: float = dt * 1000.0
	_worst = maxf(_worst, ms)
	_frames += 1
	_since += dt
	Trail.beat("main", 4000 if App.state == "game" else 20000) # loading may take its time
	if _since >= 1.0:
		_pulse()

## Release builds do not count their own memory. There: what the whole computer has left.
func _memory() -> String:
	var own: int = int(Performance.get_monitor(Performance.MEMORY_STATIC)) >> 20
	# "available" is the commit limit on Windows, "free" leaves out the reusable cache on Linux
	return "%d MB" % own if own > 0 else "%d MB free" % (int(OS.get_memory_info().get("free" if OS.has_feature("windows") else "available", 0)) >> 20)

func _pulse() -> void:
	var m: Callable = Performance.get_monitor
	var line: String = "%s %d fps, worst %.0f ms, %s, video %d MB, nodes %d (%d loose), objects %d, resources %d, draws %d" % [App.state, roundi(_frames / _since), _worst,
		_memory(), int(m.call(Performance.RENDER_VIDEO_MEM_USED)) >> 20, m.call(Performance.OBJECT_NODE_COUNT), m.call(Performance.OBJECT_ORPHAN_NODE_COUNT),
		m.call(Performance.OBJECT_COUNT), m.call(Performance.OBJECT_RESOURCE_COUNT), m.call(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	if App.server:
		var t: Dictionary = App.server.stats()
		line += " | sim %s round %s, %s zombies, avg %.1f max %.1f ms, late %s, errors %s" % [t.get("phase", "?"), t.get("round", 0), t.get("zombies", 0), t.get("avg", 0.0), t.get("max", 0.0), t.get("late", 0), t.get("errors", 0)]
	if App._loading:
		line += " | load %d frames, %d queued" % [App._loading.frames, App._loading.inbox.size()]
	if App._retired:
		line += " | waiting for cancelled load"
	if App.ctx and is_instance_valid(App.ctx.player):
		line += " | me %s" % (App.ctx.player.pos as Vector3).snappedf(0.1)
	var seen: String = Trail.take_counts()
	Trail.write("=", line + (" | " + seen if seen else ""))
	_since = 0.0
	_worst = 0.0
	_frames = 0

func _guard() -> void:
	Trail.thread("watch")
	while not _stop.try_wait():
		OS.delay_msec(250)
		Trail.hung()

func _notification(what: int) -> void:
	if what == NOTIFICATION_CRASH: # on the thread that died, before the engine tries its own report, which may die as well
		Trail.write("CRASH", Trail.lasts())
		for s: ScriptBacktrace in Engine.capture_script_backtraces():
			if not s.is_empty():
				Trail.write("CRASH", "\n" + s.format(4, 4))

func _exit_tree() -> void:
	_stop.post()
	if _watch.is_started():
		_watch.wait_to_finish()
	Trail.close()

