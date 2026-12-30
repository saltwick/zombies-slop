extends Node
## Test runner, see tools/test.sh. Exit code = 1 when anything failed.
## Several copies can share the work: --claims=DIR makes each one claim a test by creating a folder there. Slowest tests (by last run) go first.

const TIMES := "res://.shots/test_times.json"

## Script errors do not stop GDScript, they only abort the function. Count them, or a test that crashed would look green.
class ErrorCount extends Logger:
	var lines: PackedStringArray = []
	var lock := Mutex.new()
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT:
			lock.lock()
			lines.append("script error %s:%d %s: %s" % [file, line, function, rationale if rationale != "" else code])
			lock.unlock()

func _ready() -> void:
	var words: PackedStringArray = []
	var claims: String = ""
	var skip: String = ""        # --skip=word: leave out tests with it in the file or method name
	for a: String in OS.get_cmdline_user_args():
		if a == "--record":
			continue
		if a.begins_with("--claims="):
			claims = a.trim_prefix("--claims=")
		elif a.begins_with("--skip="):
			skip = a.trim_prefix("--skip=")
		else:
			words.append(a)
	var filter: String = " ".join(words)
	var errors := ErrorCount.new()
	OS.add_logger(errors)
	var ran: int = 0
	var failed: int = 0
	var jobs: Array[Array] = []  # [file, method], or [file, ""] for a file that does not load
	for f: String in DirAccess.get_files_at("res://tests"):
		if not f.begins_with("test_") or not f.ends_with(".gd") or f == "test_case.gd":
			continue
		var script := load("res://tests/" + f) as GDScript
		if script == null or not script.can_instantiate():
			jobs.append([f, ""])
			continue
		for m: Dictionary in script.get_script_method_list():
			var full: String = f + " " + str(m["name"])
			if str(m["name"]).begins_with("test_") and (filter == "" or full.contains(filter)) and (skip == "" or not full.contains(skip)):
				jobs.append([f, m["name"]])
	var times: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TIMES)) if FileAccess.file_exists(TIMES) else {}
	if claims != "":
		jobs.sort_custom(func(a: Array, b: Array) -> bool: return float(times.get(a[0] + " " + a[1], 500.0)) > float(times.get(b[0] + " " + b[1], 500.0)))
	for job: Array in jobs:
		var file: String = job[0]
		var method: String = job[1]
		if claims != "" and DirAccess.make_dir_absolute(claims.path_join(file + "-" + method)) != OK:
			continue
		if method == "":
			print("BROKEN ", file)
			failed += 1
			continue
		var t: TestCase = (load("res://tests/" + file) as GDScript).new()
		t.tree = get_tree()
		var t0: int = Time.get_ticks_msec()
		errors.lines.clear()
		await t.call(method)
		t.fails.append_array(errors.lines)
		ran += 1
		var ms: int = Time.get_ticks_msec() - t0
		if t.fails.is_empty():
			print("ok    %s %s (%d ms)" % [file, method, ms])
		else:
			failed += 1
			print("FAIL  %s %s (%d ms)" % [file, method, ms])
			for line: String in t.fails.slice(0, 12):
				print("        ", line)
	print("%d tests, %d failed" % [ran, failed])
	App.request_quit(1 if failed > 0 else 0)
