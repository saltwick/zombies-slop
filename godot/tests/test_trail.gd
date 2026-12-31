extends TestCase
## Every test gets a disposable directory. Never sort, open or delete a player's reports.
var dir := "user://trail-test-%d-%d/" % [OS.get_process_id(), Time.get_ticks_usec()]

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(dir)

func _put(name: String, contents: String = "") -> String:
	var f := FileAccess.open(dir + name, FileAccess.WRITE)
	f.store_string(contents)
	f.close()
	return dir + name

func _clean() -> void:
	for name: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + name)
	DirAccess.remove_absolute(dir)

func test_rename_and_noop() -> void:
	if not Trail.path.is_empty():
		# An explicit --record test run owns its logger for the whole process.
		ok(Trail.path.begins_with("user://test-runs/"), "isolated recording")
		_clean()
		return
	Trail.open(dir)
	var path := Trail.path
	Trail.count("old")
	Trail.mark("before")
	const Address := preload("res://net/online_address.gd")
	var relay_site := Address.parse("private-zone.example.org:10000/relay")
	Trail.mark("error while connecting to " + relay_site)
	ok(not Trail.lasts().contains("private-zone.example.org"), "crash summary hides the endpoint")
	ok(not FileAccess.get_file_as_string(path).contains("private-zone.example.org"), "run file hides the endpoint")
	Trail.beat("main", 100)
	Trail.close()
	var clean := path.replace(".open.log", ".log")
	eq(DirAccess.get_files_at(dir), PackedStringArray([clean.get_file()]), "renamed")
	ok(FileAccess.get_file_as_string(clean).ends_with("* closed\n"), "goodbye")
	Trail.thread("ghost")
	Trail.mark("after")
	Trail.write("test", "after")
	Trail.count("lost")
	Trail.beat("ghost", 1)
	Trail.hung()
	Trail.close()
	eq(Trail.path, "", "no file")
	eq(Trail.lasts(), "", "no stale marks")
	eq(Trail.take_counts(), "", "no stale counts")
	ok(not Trail.again("after") and Trail._errors.is_empty() and Trail._names.is_empty() and Trail._beats.is_empty(), "nothing kept")
	_clean()

func test_dead_and_live() -> void:
	var dead := _put("2026-02-01_99999999.open.log", "interrupted")
	var live := _put("2026-02-02_%d.open.log" % OS.get_process_id())
	var crash := dead.replace(".open.log", ".crash.log")
	eq(Trail.sort_out(dir), PackedStringArray([crash]), "dead found")
	eq(FileAccess.get_file_as_string(crash), "interrupted", "contents kept")
	ok(FileAccess.file_exists(live), "current process untouched")
	eq(Trail.sort_out(dir), PackedStringArray(), "not reported twice")
	_clean()

func test_retention() -> void:
	for i: int in 35:
		_put("%02d_99999999.log" % i)
		_put("%02d_99999999.open.log" % i)
	var found := Trail.sort_out(dir)
	eq(found.size(), 30, "only existing reports returned")
	eq(DirAccess.get_files_at(dir).size(), 60, "two sets of thirty")
	for i: int in 35:
		for suffix: String in [".log", ".crash.log"]:
			eq(FileAccess.file_exists(dir + "%02d_99999999" % i + suffix), i >= 5, "newest thirty " + suffix)
	_clean()

func test_note() -> void:
	var crash := _put("a.crash.log", "   2.000 main  CRASH last step\n")
	var hang := _put("b.crash.log", "   8.012 watch HANG main\n")
	var kill := _put("c.crash.log", "   5.000 main  say CRASH HANG\n")
	ok(BlackBox.should_report([crash], [], false), "crash")
	ok(BlackBox.should_report([kill, hang], [], false), "hang")
	ok(not BlackBox.should_report([crash, kill], [], false), "only newest and only real lines")
	ok(BlackBox.should_report([kill], [], true), "release has no handler")
	ok(not BlackBox.should_report([], [], true), "clean")
	for flag: String in ["--scenario=restart_soak", "--server", "--test"]:
		ok(not BlackBox.should_report([crash], [flag], true), "quiet " + flag)
	_clean()

func test_throttling_and_watchdog() -> void:
	if not Trail.path.is_empty():
		_clean()
		return
	Trail.open(dir)
	for i: int in 105:
		Trail._logger._log_error("example", "file", 1, "same", "", false, 0, [])
	Trail.beat("worker", 1)
	OS.delay_msec(4)
	Trail.hung()
	Trail.hung()
	var lines := FileAccess.get_file_as_string(Trail.path)
	eq(lines.count("same"), 5, "three plus ten and a hundred")
	eq(lines.count("10 times now"), 1, "ten")
	eq(lines.count("100 times now"), 1, "hundred")
	eq(lines.count(" HANG "), 1, "once per stop")
	Trail.close()
	_clean()

func _writer(n: int) -> void:
	Trail.thread("test%d" % n)
	for i: int in 250:
		Trail.mark("%d/%d" % [n, i])
		Trail.count("sent")

func test_concurrent() -> void:
	if not Trail.path.is_empty():
		_clean()
		return
	Trail.open(dir)
	var workers: Array[Thread] = []
	for n: int in 8:
		var t := Thread.new()
		workers.append(t)
		eq(t.start(_writer.bind(n)), OK, "start")
	for t: Thread in workers:
		t.wait_to_finish()
	var lines := FileAccess.get_file_as_string(Trail.path).split("\n", false)
	var seen := {}
	for line: String in lines:
		seen[line.strip_edges().split(" ", false, 1)[1]] = true
	eq(lines.size(), 2000, "all written")
	for n: int in 8:
		for i: int in 250:
			ok(seen.has("test%d * %d/%d" % [n, n, i]), "line %d/%d" % [n, i])
	eq(Trail.take_counts(), "sent 2000", "all counted")
	Trail.close()
	_clean()

func test_recorder_cost() -> void:
	if not Trail.path.is_empty():
		_clean()
		return
	Trail.open(dir)
	var start := Time.get_ticks_usec()
	for i: int in 3000:
		Trail.mark("load step")
	var marked := Time.get_ticks_usec()
	for i: int in 500:
		BlackBox._since = 1.0
		BlackBox._frames = 60
		BlackBox._pulse()
	var done := Time.get_ticks_usec()
	Trail.close()
	print("  recorder us/call: mark %.2f, pulse %.2f" % [(marked - start) / 3000.0, (done - marked) / 500.0])
	_clean()
