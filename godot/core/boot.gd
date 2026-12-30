extends Node
## Autoload `Bootstrap`, always the first one. Puts a downloaded patch over the original files before any other script of the game is read.
## A patch cannot replace this file, because it is already running when the patch is opened: keep it small, use no other script of the game here, and change it only
## together with a new full version (tools/release.sh checks that). Everything else about updates is in core/updater.gd. See docs/UPDATES.md.
##
## The safety catch: `starting` is written before a patch is opened and removed once the menu stands (arrived()). When the next start still finds it, the patched
## game died on the way, so that patch is marked bad and the original game starts.

const NAME := "^patch-\\d+\\.\\d+\\.\\d+\\.pck$"

var dir: String = "user://updates/"   # tests use another one
var base_version: String = ""         # the full version on disk
var base_id: String = ""              # fingerprint of its pck, "" when there is none (run from source)
var version: String = ""              # what is running: the full version or the patch
var patched: bool = false
var failed: String = ""               # version of the patch that did not reach the menu
var allowed: bool = false             # do updates belong in this kind of start?

var _mark: FileAccess                 # stays open until the menu stands, so that a second copy on Windows sees that we are alive

func _init() -> void:
	base_version = str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	version = base_version
	allowed = OS.has_feature("template") and wanted(OS.get_cmdline_user_args(), DisplayServer.get_name() == "headless")
	if allowed:
		base_id = fingerprint(OS.get_executable_path().get_basename() + ".pck")
		load_patch()

## Servers, bots, tests and scenarios run the files they were given. --update-auto wants updates there too, --no-update never.
static func wanted(args: PackedStringArray, headless: bool) -> bool:
	var keys: PackedStringArray = []
	for a: String in args:
		keys.append(a.trim_prefix("--").get_slice("=", 0))
	if keys.has("no-update"):
		return false
	return keys.has("update-auto") or not (headless or keys.has("server") or keys.has("scenario") or keys.has("bots"))

## True when a is a later version than b. "0.1.10" is later than "0.1.9". Anything that is no version is never later.
static func newer(a: String, b: String) -> bool:
	var x: PackedStringArray = a.split(".")
	var y: PackedStringArray = b.split(".")
	if x.size() != 3 or y.size() != 3:
		return false
	for part: String in x:
		if not part.is_valid_int():
			return false
	for i: int in 3:
		if x[i].to_int() != y[i].to_int():
			return x[i].to_int() > y[i].to_int()
	return false

## Tells one full version from another even when both carry the same number: SHA-256 of the pck's table of contents (every path, place, size and MD5).
static func fingerprint(pck: String) -> String:
	var f := FileAccess.open(pck, FileAccess.READ)
	if f == null or f.get_length() < 40 or f.get_buffer(4).get_string_from_ascii() != "GDPC":
		return ""
	f.seek(32)
	var at: int = f.get_64()
	var size: int = f.get_length() - at
	if at < 40 or size < 4 or size > 64 << 20:
		return ""
	f.seek(at)
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(f.get_buffer(size))
	return h.finish().hex_encode()

func load_patch() -> void:
	var s: Dictionary = read_state()
	if s.is_empty() or not newer(s["version"], base_version) or s["base_id"] != base_id:
		return # none, or made for another full version
	if s["bad"]:
		failed = s["version"]
		return
	var path: String = dir + s["file"]
	if not intact(path, s["size"], s["sha256"]):
		print("[boot] the patch %s is damaged or gone, starting without it" % s["version"])
		return
	var mark: String = dir + "starting"
	var alone: bool = true
	if FileAccess.file_exists(mark):
		if not _somebody_starts(mark):
			print("[boot] patch %s did not reach the menu last time, starting the original %s" % [s["version"], base_version])
			_give_up(s)
			return
		alone = false # a second copy, started in the same moment: the first one keeps the mark
	if alone:
		_mark = FileAccess.open(mark, FileAccess.WRITE)
		if _mark == null:
			return # without the safety catch no patch
		_mark.store_string(str(OS.get_process_id()))
		_mark.flush()
	if not ProjectSettings.load_resource_pack(path):
		print("[boot] the patch %s cannot be opened" % s["version"])
		_give_up(s)
		return
	patched = true
	version = s["version"]
	ProjectSettings.set_setting("application/config/version", version) # project settings are read before any patch
	print("[boot] patch %s over %s" % [version, base_version])

## The menu stands: this patch is good.
func arrived() -> void:
	if _mark:
		_mark.close()
		_mark = null
		DirAccess.remove_absolute(dir + "starting")

func _give_up(s: Dictionary) -> void:
	failed = s["version"]
	s["bad"] = true
	if write_state(s): # otherwise the mark stays and says the same next time
		if _mark:
			_mark.close()
			_mark = null
		DirAccess.remove_absolute(dir + "starting")

## Is the copy that wrote the mark still on its way? Windows: a file somebody has open for writing cannot be deleted. Linux: ask for the process.
func _somebody_starts(mark: String) -> bool:
	if OS.get_name() == "Windows":
		return DirAccess.remove_absolute(mark) != OK
	var proc := DirAccess.open("/proc/" + FileAccess.get_file_as_string(mark).strip_edges())
	return proc != null and proc.read_link("exe") == OS.get_executable_path()

static func intact(path: String, size: int, sha256: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() != size:
		return false
	f.close()
	return FileAccess.get_sha256(path) == sha256

## {version, file, size, sha256, base_id, bad} of the patch that is in place, {} when there is none or the note makes no sense.
func read_state() -> Dictionary:
	var path: String = dir + "state.json"
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new() # parse_string would shout about a broken file
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	var s: Dictionary = json.data
	for k: String in ["version", "file", "sha256", "base_id"]:
		if not s.get(k) is String:
			return {}
	if not s.get("size") is float or RegEx.create_from_string(NAME).search(s["file"]) == null:
		return {}
	return {"version": s["version"], "file": s["file"], "size": int(s["size"]), "sha256": s["sha256"], "base_id": s["base_id"], "bad": s.get("bad") == true}

func write_state(s: Dictionary) -> bool:
	var path: String = dir + "state.json"
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null or not f.store_string(JSON.stringify(s, "\t")):
		return false
	f.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK
