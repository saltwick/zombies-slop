extends Node
## Autoload `Updater`. Looks for a newer version once the menu stands, fetches the patch in the background, checks it and puts it in place for the next start.
## Nothing here waits for the network: without an answer the game simply goes on. core/boot.gd loads the patch, ui/screens/update_note.gd shows `state`.
## Flags: --no-update, --update-auto (also for servers and headless; restarts without asking), --update-url=ADDRESS (test source, may be http on this machine).

signal changed

const HEADERS: PackedStringArray = ["User-Agent: DeadSilly-Updater", "Accept: */*"] # nothing about the player or the machine
const ANSWER_SECS := 10.0             # for version.json
const HOPS := 5
const TRIES := 3
const OLD_SECS := 86400               # leftovers of a broken download

## off · idle · checking · current (nothing newer) · unreachable · loading · ready (restart to use it) · failed (see `why`)
## full (needs a fresh download) · refused (that patch did not start last time)
var state: String = "off"
var latest: Dictionary = {}           # see UpdateInfo.parse
var progress: float = 0.0             # of the download, 0..1
var why: String = ""                  # broken (line went dead), damaged (wrong size or checksum), disk
var asked: bool = false               # the player wants an answer, also when there is no news
var later: bool = false               # the player put the note away

var source: String = ""
var local: bool = false               # http on this machine is fine (tests)
var auto: bool = false
var stall_secs: float = 20.0          # a download without a single byte for this long is dead
var retry_secs: float = 2.0
var boot: Node                        # tests bring their own
var _up_secs: float = 0.0
var _arrived: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if boot == null:
		boot = Bootstrap
		auto = Args.has("update-auto")
		local = Args.has("update-url")
		source = Args.text("update-url").trim_suffix("/") if local else UpdateInfo.source_of(str(Data.t("updates").get("github", "")))
	if boot.allowed and boot.base_id != "" and UpdateInfo.safe_url(source, local):
		state = "idle"
		_tidy()
	set_process(boot.allowed or OS.has_feature("template"))

func _process(dt: float) -> void:
	if not _arrived:
		if not _menu_stands():
			return
		_up_secs += minf(dt, 0.1) # one long frame is no proof
		if _up_secs < 1.0:
			return
		_arrived = true
		boot.arrived()
		print("[update] %s is up%s" % [boot.version, "" if state != "off" else ", updates are off"])
	if state == "idle" and App.state == "menu":
		check()
	elif auto and state == "ready" and App.state == "menu":
		restart()
	set_process(state in ["idle", "checking", "loading"] or auto)

## The menu with its buttons, or whatever the launch options asked for instead of it.
func _menu_stands() -> bool:
	if App.server and App.server.public_rooms:
		return true
	if App.ui == null:
		return false
	if App.state != "menu":
		return true
	var page: Variant = App.ui.get("base")
	return page is UiScreen and (page as UiScreen).first != null

func _exit_tree() -> void:
	if boot and boot.allowed and not _arrived and _menu_stands(): # somebody was quick to leave, that is no crash
		boot.arrived()

# ---- what the UI calls ----
## Asks the source. by_hand: the player waits for an answer, so say it even when there is nothing.
func check(by_hand: bool = false) -> void:
	asked = asked or by_hand
	if by_hand:
		later = false
	if state in ["off", "checking", "loading", "ready"]:
		changed.emit()
		return
	_go("checking")
	var got: Dictionary = await _fetch(UpdateInfo.info_url(source), "", 65536, ANSWER_SECS)
	latest = UpdateInfo.parse((got["body"] as PackedByteArray).get_string_from_utf8()) if got["ok"] else {}
	if latest.is_empty():
		print("[update] no answer: ", got["why"] if not got["ok"] else "version.json makes no sense")
		if boot.failed != "":
			latest = {"version": boot.failed}
			_go("refused")
		else:
			_go("unreachable")
		return
	var what: String = UpdateInfo.decide(latest, boot.version, boot.base_id)
	print("[update] running %s, newest %s: %s" % [boot.version, latest["version"], what])
	if what == "none":
		_go("current")
	elif what == "full":
		_go("full")
	elif latest["version"] == boot.failed:
		_go("refused")
	else:
		install()

## Fetches `latest` and puts it in place. Also "try again" after a failure, and "try it anyway" for a patch that did not start.
func install() -> void:
	if state in ["off", "loading", "ready"]:
		return
	later = false
	if state == "refused" and not latest.has("file"): # refused while the source was out of reach: the file is still here
		_retry_old()
		return
	progress = 0.0
	_go("loading")
	var name: String = "patch-%s.pck" % latest["version"]
	var part: String = "%s%s.%d.part" % [boot.dir, name, OS.get_process_id()]
	DirAccess.make_dir_recursive_absolute(boot.dir)
	why = "" if await _intact(boot.dir + name) else "broken" # a second copy of the game may have fetched it already
	for i: int in TRIES:
		if why == "" or why == "disk" or (why == "damaged" and i > 1): # wrong twice in a row: the release itself is wrong
			break
		if i > 0:
			await get_tree().create_timer(retry_secs * i).timeout
		why = await _download(part, name)
	if FileAccess.file_exists(part):
		DirAccess.remove_absolute(part)
	if why == "" and not boot.write_state({"version": latest["version"], "file": name, "size": latest["size"], "sha256": latest["sha256"], "base_id": boot.base_id, "bad": false}):
		why = "disk"
	if why != "":
		print("[update] %s did not work: %s" % [latest["version"], why])
	else:
		print("[update] %s is ready, it loads at the next start" % latest["version"])
	set_process(auto)
	_go("ready" if why == "" else "failed")

## Leaves the game and comes back with the patch. Only from the menu: nobody is thrown out of a match or a lobby.
func restart() -> void:
	if state != "ready" or App.state != "menu":
		return
	print("[update] restarting")
	var engine: PackedStringArray = OS.get_cmdline_args() # without the options the engine understood itself, so those that matter are added
	if DisplayServer.get_name() == "headless":
		engine.append("--headless")
	else:
		engine.append_array(["--rendering-method", RenderingServer.get_current_rendering_method(), "--rendering-driver", RenderingServer.get_current_rendering_driver_name()])
	OS.set_restart_on_exit(true, restart_args(engine, OS.get_cmdline_user_args()))
	App.request_quit()

func open_page() -> void:
	OS.shell_open(UpdateInfo.page_url(source, latest))

func put_away() -> void:
	later = true
	asked = false
	changed.emit()

## The same launch options, without those that would jump straight into a game again.
static func restart_args(engine: PackedStringArray, user: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = engine.duplicate()
	var own: PackedStringArray = []
	for a: String in user:
		if not a.trim_prefix("--").get_slice("=", 0) in ["quick", "host", "join", "tunnel"]:
			own.append(a)
	if not own.is_empty():
		out.append("--")
		out.append_array(own)
	return out

# ---- inside ----
func _go(s: String) -> void:
	state = s
	changed.emit()

func _retry_old() -> void:
	var s: Dictionary = boot.read_state()
	s["bad"] = false
	why = "" if s.has("file") and boot.write_state(s) else "disk"
	_go("ready" if why == "" else "failed")

## "" when the patch lies in place, checked. Otherwise what went wrong.
func _download(part: String, name: String) -> String:
	var got: Dictionary = await _fetch(UpdateInfo.patch_url(source, latest), part, latest["size"], 0.0)
	if not got["ok"]:
		print("[update] download: ", got["why"])
		return "disk" if got["disk"] else "broken"
	if not await _intact(part):
		print("[update] download: wrong size or checksum")
		return "damaged"
	for i: int in 10: # virus scanners like to hold a new file for a moment
		if DirAccess.rename_absolute(part, boot.dir + name) == OK or await _intact(boot.dir + name):
			return ""
		await get_tree().create_timer(0.3).timeout
	return "disk"

## Size and SHA-256 as promised? In a thread, a big patch takes a moment.
func _intact(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var good: Array[bool] = [false]
	var size: int = latest["size"]
	var sha: String = latest["sha256"]
	var job: int = WorkerThreadPool.add_task(func() -> void: good[0] = boot.intact(path, size, sha))
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	return good[0]

## GET with every redirect looked at: no step may leave https. Into `file` when given, else into the body. secs = most time for the whole answer, 0 = as long as bytes keep coming.
func _fetch(url: String, file: String, limit: int, secs: float) -> Dictionary:
	var out: Dictionary = {"ok": false, "body": PackedByteArray(), "why": "", "disk": false}
	for hop: int in HOPS:
		var req := HTTPRequest.new()
		req.use_threads = false # with a thread Godot reads blocking, and giving up on a silent server would freeze the game with it
		req.download_chunk_size = 1 << 20 # at most this much a frame
		req.accept_gzip = false
		req.max_redirects = 0
		req.body_size_limit = limit
		req.download_file = file
		add_child(req)
		var done: Array = []
		req.request_completed.connect(func(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void: done.append_array([result, code, headers, body]))
		if req.request(url, HEADERS) != OK:
			req.queue_free()
			out["why"] = "cannot ask"
			return out
		var began: int = Time.get_ticks_msec()
		var moved: int = began
		var bytes: int = 0
		while done.is_empty():
			await get_tree().process_frame
			var now: int = Time.get_ticks_msec()
			if req.get_downloaded_bytes() != bytes:
				bytes = req.get_downloaded_bytes()
				moved = now
				if file != "":
					progress = clampf(float(bytes) / limit, 0.0, 1.0)
			if now - moved > stall_secs * 1000.0 or (secs > 0.0 and now - began > secs * 1000.0):
				req.cancel_request()
				req.queue_free()
				out["why"] = "no answer in time"
				return out
		req.queue_free()
		var result: int = done[0]
		if done[1] in [301, 302, 303, 307, 308]:
			url = UpdateInfo.redirect(url, done[2], local)
			if url == "":
				out["why"] = "sent somewhere unsafe"
				return out
			continue
		out["ok"] = result == HTTPRequest.RESULT_SUCCESS and done[1] == 200
		out["body"] = done[3]
		out["disk"] = result in [HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN, HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR]
		out["why"] = "" if out["ok"] else "result %d, answer %d" % [result, done[1]]
		return out
	out["why"] = "sent around in circles"
	return out

## Removes patches that are no longer used and old leftovers. Only files the updater named itself.
func _tidy() -> void:
	if not DirAccess.dir_exists_absolute(boot.dir):
		return
	var keep: String = boot.read_state().get("file", "")
	var ours := RegEx.create_from_string("^patch-\\d+\\.\\d+\\.\\d+\\.pck(\\.\\d+\\.part)?$")
	for f: String in DirAccess.get_files_at(boot.dir):
		if f == keep or ours.search(f) == null:
			continue
		if f.ends_with(".part") and Time.get_unix_time_from_system() - FileAccess.get_modified_time(boot.dir + f) < OLD_SECS:
			continue # another copy may be fetching it right now
		DirAccess.remove_absolute(boot.dir + f)
