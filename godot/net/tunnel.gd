class_name Tunnel
extends Node
## Makes a hosted game reachable for friends without router settings: runs `cloudflared` as a quick tunnel and reads the public address from its log.
## The invite is the words of that address: "some-random-words-here" -> wss://some-random-words-here.trycloudflare.com.

signal changed

const PID_FILE := "user://tunnel.pid"
const START_MS := 40000
const SLOW_MS := 30000                # after this we say that it will take a while
const LIVE_MS := 2700000              # so long the public name may take. Usually seconds, but Cloudflare needed 4 to 16 minutes in December 2026,
                                      # and a new tunnel starts that wait again (github.com/cloudflare/cloudflared/issues/1835)
const ASK_EVERY := 2.0
const ASK_SLOWLY := 10.0
## Asked over https, not through the system: that would remember "no such name" for a minute and keep us from noticing.
const ASK := "https://cloudflare-dns.com/dns-query?type=A&name="

var state: String = "off"             # off, starting, waiting (invite is known, works soon), on, failed, missing
var host_name: String = ""            # x-y-z.trycloudflare.com
var invite: String = ""               # x-y-z
var link: String = ""                 # https://...
var _proc: Dictionary = {}
var _log: String = ""
var _t0: int = 0
var _registered: bool = false
var _ask: HTTPRequest = null          # not null: tunnel stands, waiting for its name to exist
var _ask_t: float = 0.0
var _heard: bool = false              # somebody answered at all

static func find() -> String:
	var name: String = "cloudflared.exe" if OS.get_name() == "Windows" else "cloudflared"
	var dirs: PackedStringArray = OS.get_environment("PATH").split(";" if OS.get_name() == "Windows" else ":", false)
	dirs.append(OS.get_executable_path().get_base_dir()) # shipped next to the game
	dirs.append(OS.get_environment("HOME").path_join(".local/bin"))
	dirs.append("/usr/local/bin")
	dirs.append("/opt/homebrew/bin")
	for d: String in dirs:
		if FileAccess.file_exists(d.path_join(name)):
			return d.path_join(name)
	return ""

static func available() -> bool:
	return find() != ""

func start(port: int) -> void:
	stop()
	_kill_leftover()
	var exe: String = find()
	if exe == "":
		_set_state("missing")
		return
	# an empty config: a personal one in ~/.cloudflared would send visitors to somebody's other sites
	var cfg: String = ProjectSettings.globalize_path("user://tunnel-empty.yml")
	var f := FileAccess.open(cfg, FileAccess.WRITE)
	if f:
		f.store_string("no-autoupdate: true\n")
		f.close()
	_proc = OS.execute_with_pipe(exe, ["tunnel", "--config", cfg, "--no-autoupdate", "--url", "http://127.0.0.1:%d" % port], false)
	if _proc.is_empty():
		_set_state("failed")
		return
	var pf := FileAccess.open(PID_FILE, FileAccess.WRITE)
	if pf:
		pf.store_string("%d %d" % [_proc["pid"], port])
	_t0 = Time.get_ticks_msec()
	_set_state("starting")

func _process(dt: float) -> void:
	if _proc.is_empty():
		return
	_drain("stderr")
	_drain("stdio")
	if _ask:
		_wait_for_name(dt)
	elif state == "starting":
		_scan()
		if _ask == null and Time.get_ticks_msec() - _t0 > START_MS:
			push_warning("tunnel: no address after %d s" % (START_MS / 1000))
			stop()
			_set_state("failed")
	if not _proc.is_empty() and not OS.is_process_running(_proc["pid"]):
		_proc = {}
		_forget_pid()
		_set_state("failed")

func _drain(which: String) -> void:
	var pipe: FileAccess = _proc.get(which)
	if pipe == null:
		return
	var chunk: PackedByteArray = pipe.get_buffer(4096)
	if state == "starting" and not chunk.is_empty(): # later lines only have to leave the pipe, or cloudflared blocks
		_log += chunk.get_string_from_utf8()

func _scan() -> void:
	if host_name == "":
		var re := RegEx.create_from_string("https://([a-z0-9]+(?:-[a-z0-9]+)+)\\.trycloudflare\\.com")
		var hit: RegExMatch = re.search(_log)
		if hit:
			invite = hit.get_string(1)
			host_name = invite + ".trycloudflare.com"
			link = "https://" + host_name
	if _log.contains("Registered tunnel connection"):
		_registered = true
	if host_name != "" and _registered:
		_log = ""
		_t0 = Time.get_ticks_msec()
		_ask_t = 1.0
		_ask = HTTPRequest.new()
		_ask.timeout = 5.0
		_ask.request_completed.connect(_on_answer)
		add_child(_ask)

## A registered tunnel is no use to friends until its name is in the DNS.
func _wait_for_name(dt: float) -> void:
	_ask_t -= dt
	if _ask_t <= 0.0 and _ask.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_ask_t = ASK_EVERY if state == "starting" else ASK_SLOWLY
		_ask.request(ASK + host_name, ["accept: application/dns-json"])
	var ms: int = Time.get_ticks_msec() - _t0
	if ms > SLOW_MS and not _heard: # the question itself is blocked here, friends may well get through
		_go_live()
	elif ms > SLOW_MS and state == "starting":
		_set_state("waiting")
	elif ms > LIVE_MS:
		push_warning("tunnel: Cloudflare never published the address")
		stop()
		_set_state("failed")

func _on_answer(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	_heard = true
	if name_exists(body.get_string_from_utf8()):
		_go_live()

static func name_exists(answer: String) -> bool:
	var j := JSON.new() # parse_string would log an error for a blocked page
	var d: Variant = j.data if j.parse(answer) == OK else null
	return d is Dictionary and int(d.get("Status", -1)) == 0 and d.get("Answer") is Array and not (d["Answer"] as Array).is_empty()

func _go_live() -> void:
	_drop_ask()
	print("[tunnel] invite: ", invite)
	_set_state("on")

func _drop_ask() -> void:
	if _ask:
		_ask.queue_free()
		_ask = null

func stop() -> void:
	if not _proc.is_empty():
		OS.kill(_proc["pid"])
		_proc = {}
		_forget_pid()
	host_name = ""
	invite = ""
	link = ""
	_log = ""
	_registered = false
	_heard = false
	_drop_ask()
	if state != "off":
		_set_state("off")

func _set_state(s: String) -> void:
	state = s
	changed.emit()

func _forget_pid() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PID_FILE))

## After a crash the old tunnel would live on. Only ever touches the process we started: same number AND our own command line.
func _kill_leftover() -> void:
	if not FileAccess.file_exists(PID_FILE):
		return
	var parts: PackedStringArray = FileAccess.get_file_as_string(PID_FILE).split(" ")
	_forget_pid()
	if parts.size() == 2 and parts[0].is_valid_int() and FileAccess.file_exists("/proc/%s/cmdline" % parts[0]):
		var f := FileAccess.open("/proc/%s/cmdline" % parts[0], FileAccess.READ)
		var raw: PackedByteArray = f.get_buffer(4096) if f else PackedByteArray()
		for i: int in raw.size():
			if raw[i] == 0:
				raw[i] = 32
		var line: String = raw.get_string_from_ascii()
		if line.contains("cloudflared") and line.contains("tunnel-empty.yml") and line.contains(":%s" % parts[1]):
			OS.kill(int(parts[0]))

func _exit_tree() -> void:
	stop()
