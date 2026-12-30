extends TestCase
## The updater without a build: versions, version.json, addresses, the download against a web server on this machine, and the safety catch at the start.
## Whole builds with a pretend GitHub: tools/update_check.sh.

const BootFile := preload("res://core/boot.gd")
const UpdaterFile := preload("res://core/updater.gd")
const ID := "abababababababababababababababababababababababababababababababab"

func _good(more: Dictionary = {}) -> Dictionary:
	return {"format": 1, "version": "0.1.2", "base": "0.1.0", "base_id": ID, "protocol": 1, "patch": {"file": "DeadSilly-0.1.2.pck", "size": 5, "sha256": "hello".sha256_text()}}.merged(more, true)

func test_versions() -> void:
	for v: Array in [["0.1.1", "0.1.0", true], ["0.1.10", "0.1.9", true], ["1.0.0", "0.9.9", true], ["0.1.0", "0.1.0", false], ["0.1.9", "0.1.10", false], ["", "0.1.0", false], ["newest", "0.1.0", false], ["0.2", "0.1.0", false], ["0.x.0", "0.0.0", false]]:
		eq(BootFile.newer(v[0], v[1]), v[2], "%s after %s" % [v[0], v[1]])

func test_where_updates_belong() -> void:
	ok(BootFile.wanted([], false), "a normal start")
	ok(BootFile.wanted(["--quick", "--dev"], false), "a start with options")
	for a: Array in [[[], true], [["--server"], false], [["--scenario=x"], false], [["--bots=4"], false], [["--no-update"], false], [["--no-update", "--update-auto"], true]]:
		ok(not BootFile.wanted(a[0], a[1]), "not for %s" % [a])
	ok(BootFile.wanted(["--server", "--update-auto"], true), "a server that wants them")
	eq(Bootstrap.allowed, false, "not from source, so not in tests")
	eq(Updater.state, "off", "and the updater sleeps")

func test_the_setting() -> void:
	eq(UpdateInfo.source_of("someone/some-game"), "https://github.com/someone/some-game", "owner/repository")
	eq(UpdateInfo.source_of(" https://github.com/someone/some-game/ "), "https://github.com/someone/some-game", "the whole address")
	for bad: String in ["", "someone", "http://github.com/a/b", "https://me@github.com/a/b", "file:///etc", "a/b/c"]:
		eq(UpdateInfo.source_of(bad), "", "'%s' is off" % bad)
	ok(Data.t("updates").get("github") is String, "data/updates.json has the setting")
	var set_now: String = Data.t("updates")["github"]
	ok(set_now == "" or UpdateInfo.source_of(set_now) != "", "and it is empty or makes sense")

func test_version_file() -> void:
	var info: Dictionary = UpdateInfo.parse(JSON.stringify(_good()))
	eq(info.get("size"), 5, "size")
	eq(UpdateInfo.patch_url("https://github.com/a/b", info), "https://github.com/a/b/releases/download/v0.1.2/DeadSilly-0.1.2.pck", "patch address")
	eq(UpdateInfo.page_url("https://github.com/a/b", info), "https://github.com/a/b/releases/tag/v0.1.0", "the page with the full version")
	eq(UpdateInfo.decide(info, "0.1.0", ID), "patch", "from the full version")
	eq(UpdateInfo.decide(info, "0.1.1", ID), "patch", "from an older patch")
	eq(UpdateInfo.decide(info, "0.1.2", ID), "none", "the same")
	eq(UpdateInfo.decide(info, "0.1.3", ID), "none", "never back")
	eq(UpdateInfo.decide(info, "0.1.0", "00"), "full", "another full version")
	eq(UpdateInfo.decide(UpdateInfo.parse(JSON.stringify(_good({"format": 2}))), "0.1.0", ID), "full", "a later format")
	var whole: Dictionary = UpdateInfo.parse(JSON.stringify(_good({"base": "0.1.2", "patch": null})))
	eq(UpdateInfo.decide(whole, "0.1.0", "00"), "full", "a new full version")
	for bad: Variant in ["", "<html>", "[]", "7", _good({"version": 3}), _good({"version": "0.1"}), _good({"format": "1"}), _good({"base_id": "x"}), _good({"patch": null}), _good({"patch": []}), _good({"patch": {}}),
			_good({"patch": {"file": "../x.pck", "size": 5, "sha256": ID}}), _good({"patch": {"file": "x.exe", "size": 5, "sha256": ID}}), _good({"patch": {"file": "x.pck", "size": -5, "sha256": ID}}), _good({"patch": {"file": "x.pck", "size": 5, "sha256": "short"}})]:
		eq(UpdateInfo.parse(bad if bad is String else JSON.stringify(bad)), {}, "refuses %s" % [bad])

func test_redirects_stay_on_https() -> void:
	var from: String = "https://github.com/a/b"
	eq(UpdateInfo.redirect(from, ["X: 1", "location: https://objects.example.com/x?y=z"]), "https://objects.example.com/x?y=z", "to another https host")
	eq(UpdateInfo.redirect(from, ["Location: /c/d"]), "https://github.com/c/d", "on the same host")
	for bad: String in ["http://example.com/x", "//example.com/x", "ftp://example.com", "http://127.0.0.1/x"]:
		eq(UpdateInfo.redirect(from, ["Location: " + bad]), "", bad)
	eq(UpdateInfo.redirect(from, []), "", "to nowhere")
	ok(UpdateInfo.safe_url("http://127.0.0.1:80/x", true) and not UpdateInfo.safe_url("http://127.0.0.1.example.com/x", true) and not UpdateInfo.safe_url("http://example.com/x", true), "plain http only on this machine")

func test_restart_options() -> void:
	eq(UpdaterFile.restart_args(["--headless"], ["--dev", "--join=1.2.3.4", "--quick", "--quality=low"]), PackedStringArray(["--headless", "--", "--dev", "--quality=low"]), "back to the menu, options kept")
	eq(UpdaterFile.restart_args([], ["--host"]), PackedStringArray(), "nothing left to say")

# ---- the start ----
func _boot(name: String) -> Node:
	var b: Node = BootFile.new()
	b.dir = "user://test_updates_%s_%d/" % [name, OS.get_process_id()]
	DirAccess.make_dir_recursive_absolute(b.dir)
	b.base_version = "0.1.0"
	b.version = "0.1.0"
	b.base_id = ID
	b.allowed = true
	return b

func _pack(b: Node, version: String) -> void:
	var file: String = "patch-%s.pck" % version
	var path: String = "res://tests/only_in_%s_%d.txt" % [version, OS.get_process_id()]
	var f := FileAccess.open(b.dir + "x.txt", FileAccess.WRITE)
	f.store_string("from the patch")
	f.close()
	var p := PCKPacker.new()
	p.pck_start(b.dir + file)
	p.add_file(path, b.dir + "x.txt")
	p.flush()
	b.write_state({"version": version, "file": file, "size": FileAccess.get_file_as_bytes(b.dir + file).size(), "sha256": FileAccess.get_sha256(b.dir + file), "base_id": ID, "bad": false})

func _again(b: Node) -> Node:
	var c: Node = _boot("x")
	DirAccess.remove_absolute(c.dir)
	c.dir = b.dir
	b.free()
	c.load_patch()
	return c

func _done(b: Node) -> void:
	for f: String in DirAccess.get_files_at(b.dir):
		DirAccess.remove_absolute(b.dir + f)
	DirAccess.remove_absolute(b.dir)
	b.free()
	ProjectSettings.set_setting("application/config/version", Bootstrap.version)

func test_safety_catch() -> void:
	var b: Node = _boot("catch")
	b.load_patch()
	ok(not b.patched and b.failed == "", "nothing there, nothing happens")
	_pack(b, "0.1.1")
	b = _again(b)
	eq(b.version, "0.1.1", "a good patch is loaded")
	eq(FileAccess.get_file_as_string("res://tests/only_in_0.1.1_%d.txt" % OS.get_process_id()), "from the patch", "and its files are there")
	ok(FileAccess.file_exists(b.dir + "starting"), "the mark is set while it starts")
	b.arrived()
	ok(not FileAccess.file_exists(b.dir + "starting"), "and gone when the menu stands")
	b = _again(b)
	ok(b.patched, "the next start uses it again")
	var f := FileAccess.open(b.dir + "starting", FileAccess.WRITE) # as if that start had died: nobody has this process id
	f.store_string("999999999")
	f.close()
	b = _again(b)
	ok(not b.patched and b.failed == "0.1.1" and b.version == "0.1.0", "a start that never arrived: back to the original")
	b = _again(b)
	ok(not b.patched and b.failed == "0.1.1", "and it stays there")
	_pack(b, "0.1.2")
	b = _again(b)
	eq(b.version, "0.1.2", "a later patch gets its chance")
	b.arrived()
	_done(b)

func test_patches_that_do_not_fit() -> void:
	var b: Node = _boot("fit")
	_pack(b, "0.1.1")
	var good: Dictionary = b.read_state()
	for bad: Dictionary in [{"base_id": "00"}, {"version": "0.0.9"}, {"version": "0.1.0"}, {"size": 3}, {"sha256": ID}, {"file": "patch-9.9.9.pck"}, {"file": "../patch-0.1.1.pck"}, {"file": 4}]:
		b.write_state(good.merged(bad, true))
		b = _again(b)
		ok(not b.patched and b.failed == "" and not FileAccess.file_exists(b.dir + "starting"), "not loaded with %s" % [bad])
	FileAccess.open(b.dir + "state.json", FileAccess.WRITE).store_string("{\"version\": ")
	b = _again(b)
	ok(not b.patched, "a broken note")
	_done(b)

# ---- the download ----
func _updater(name: String, web: TinyWeb) -> Node:
	var u: Node = UpdaterFile.new()
	u.boot = _boot(name)
	u.source = web.start() + "/a/b"
	u.local = true
	u.stall_secs = 1.0
	u.retry_secs = 0.02
	tree.root.add_child(web)
	tree.root.add_child(u)
	u.set_process(false)
	var hops: String = "/a/b/releases/download/v0.1.2/"
	web.pages["/a/b/releases/latest/download/version.json"] = {"code": 302, "headers": ["Location: " + hops + "version.json"]}
	web.pages[hops + "version.json"] = {"code": 302, "headers": ["Location: http://127.0.0.1:%d/store/version.json" % web.port]}
	web.pages[hops + "DeadSilly-0.1.2.pck"] = {"code": 302, "headers": ["Location: http://127.0.0.1:%d/store/patch?sig=1" % web.port]}
	web.pages["/store/version.json"] = {"body": JSON.stringify(_good())}
	web.pages["/store/patch?sig=1"] = {"body": "hello"}
	return u

func _ends(u: Node, most: float = 8.0) -> String:
	var end: int = Time.get_ticks_msec() + int(most * 1000.0)
	while u.state in ["idle", "checking", "loading"] and Time.get_ticks_msec() < end:
		await tree.process_frame
	return u.state

func _close(u: Node, web: TinyWeb) -> void:
	_done(u.boot)
	u.free()
	web.free()

func test_download() -> void:
	await tree.process_frame
	var web := TinyWeb.new()
	var u: Node = _updater("load", web)
	eq(u.state, "idle", "waits for the menu")
	u.check()
	eq(await _ends(u), "ready", "through both redirects")
	eq(FileAccess.get_file_as_string(u.boot.dir + "patch-0.1.2.pck"), "hello", "the file is there")
	eq(u.boot.read_state().get("version"), "0.1.2", "and noted for the next start")
	eq(DirAccess.get_files_at(u.boot.dir).size(), 2, "nothing else")
	eq(web.asked.size(), 5, "five requests")
	for a: String in web.asked:
		ok(a.contains("User-Agent: DeadSilly-Updater\r\n") and not a.to_lower().contains("godot"), "says only what it is: " + a)
	_close(u, web)

func test_download_troubles() -> void:
	await tree.process_frame
	var web := TinyWeb.new()
	var u: Node = _updater("trouble", web)
	var big: PackedByteArray = "hello".repeat(40000).to_utf8_buffer()
	var words: Dictionary = _good({"patch": {"file": "DeadSilly-0.1.2.pck", "size": big.size(), "sha256": "hello".repeat(40000).sha256_text()}})
	web.pages["/store/version.json"] = {"body": JSON.stringify(words)}
	for c: Array in [[{"body": big, "cut": 90000}, "broken"], [{"body": big, "cut": 90000, "hold": true}, "broken"], [{"code": 404}, "broken"], [{"body": "hellO".repeat(40000)}, "damaged"], [{"body": "hello"}, "damaged"], [{"body": big + big}, "broken"]]:
		web.pages["/store/patch?sig=1"] = c[0]
		u.state = "idle"
		u.check()
		eq(await _ends(u, 12.0), "failed", "fails with %s" % [c[0].keys()])
		eq(u.why, c[1], "says why")
		eq(DirAccess.get_files_at(u.boot.dir).size(), 0, "keeps nothing")
	web.pages["/store/patch?sig=1"] = {"body": big, "slow": 8000}
	u.install()
	eq(await _ends(u), "ready", "try again, slowly this time")
	near(u.progress, 1.0, 0.01, "progress reached the end")
	_close(u, web)

func test_no_sense_no_update() -> void:
	await tree.process_frame
	var web := TinyWeb.new()
	var u: Node = _updater("sense", web)
	for body: String in ["", "<html>", "{}", JSON.stringify(_good()).left(-4)]:
		web.pages["/store/version.json"] = {"body": body}
		u.state = "idle"
		u.check()
		eq(await _ends(u), "unreachable", "'%s'" % body.left(12))
	web.pages["/store/version.json"] = {"body": JSON.stringify(_good({"base_id": ID.replace("a", "c")}))}
	u.check()
	eq(await _ends(u), "full", "made for another full version")
	web.pages["/a/b/releases/latest/download/version.json"] = {"code": 302, "headers": ["Location: http://192.0.2.1/x"]}
	u.check()
	eq(await _ends(u), "unreachable", "sent away from this machine and from https")
	web.pages["/a/b/releases/latest/download/version.json"] = {"code": 302, "headers": ["Location: /a/b/releases/latest/download/version.json"]}
	u.check()
	eq(await _ends(u), "unreachable", "round in circles")
	_close(u, web)

func test_a_patch_that_failed_is_not_forced_on_anybody() -> void:
	await tree.process_frame
	var web := TinyWeb.new()
	var u: Node = _updater("refused", web)
	u.check()
	await _ends(u)
	var s: Dictionary = u.boot.read_state()
	u.boot.write_state(s.merged({"bad": true}, true))
	u.boot.failed = "0.1.2"
	u.state = "idle"
	u.check()
	eq(await _ends(u), "refused", "waits for the player")
	var asked: int = web.asked.size()
	u.install()
	eq(await _ends(u), "ready", "try it again")
	eq(web.asked.size(), asked, "without another download")
	eq(u.boot.read_state()["bad"], false, "the patch gets its chance")
	web.pages.clear()
	u.boot.write_state(s.merged({"bad": true}, true))
	u.state = "idle"
	u.check()
	eq(await _ends(u), "refused", "also when nobody answers")
	u.install()
	eq(u.state, "ready", "from the file that is here")
	_close(u, web)

func test_only_own_files_are_tidied() -> void:
	await tree.process_frame
	var web := TinyWeb.new()
	var u: Node = _updater("tidy", web)
	for f: String in ["patch-0.1.1.pck", "patch-0.1.2.pck", "patch-x.pck", "my patch-0.1.1.pck", "notes.txt", "patch-0.1.1.pck.77.part"]:
		FileAccess.open(u.boot.dir + f, FileAccess.WRITE).store_string("x")
	u.boot.write_state({"version": "0.1.2", "file": "patch-0.1.2.pck", "size": 1, "sha256": ID, "base_id": ID, "bad": false})
	u._tidy()
	eq(Array(DirAccess.get_files_at(u.boot.dir)), ["my patch-0.1.1.pck", "notes.txt", "patch-0.1.1.pck.77.part", "patch-0.1.2.pck", "patch-x.pck", "state.json"], "one old patch gone")
	_close(u, web)

# ---- what the player sees ----
class Stub extends Node:
	signal changed
	var state := "off"
	var latest := {"version": "0.1.2"}
	var progress := 0.4
	var why := ""
	var asked := false
	var later := false
	var boot := {"version": "0.1.0"}
	var calls: PackedStringArray = []
	func restart() -> void: calls.append("restart")
	func install() -> void: calls.append("install")
	func open_page() -> void: calls.append("page")
	func check(_hand: bool) -> void: calls.append("check")
	func put_away() -> void:
		later = true
		changed.emit()

func _words(n: Node) -> String:
	var out: String = ""
	for c: Node in n.find_children("*", "", true, false):
		if c is Label or c is Button:
			out += str(c.get("text")) + "|"
	return out

func test_the_note() -> void:
	await tree.process_frame
	var s := Stub.new()
	tree.root.add_child(s)
	var n := UpdateNote.make(s)
	tree.root.add_child(n)
	for st: String in ["off", "idle", "checking", "current", "unreachable"]:
		s.state = st
		s.changed.emit()
		eq(n.find_children("*", "SketchPanel", true, false).size(), 0, "says nothing when " + st)
	var seen: Array[String] = []
	for v: Array in [["loading", ""], ["ready", ""], ["failed", "broken"], ["failed", "damaged"], ["failed", "disk"], ["full", ""], ["refused", ""]]:
		s.state = v[0]
		s.why = v[1]
		s.changed.emit()
		var text: String = _words(n)
		ok(text.contains("0.1.2") and not text.contains("update_") and not text.contains("{") and not text in seen, "%s %s: %s" % [v[0], v[1], text])
		seen.append(text)
	for v: Array in [["ready", "restart"], ["full", "page"], ["failed", "install"], ["refused", "install"]]:
		s.state = v[0]
		s.changed.emit()
		(n.find_children("*", "StickerButton", true, false)[0] as StickerButton).pressed.emit()
		eq(s.calls[-1], v[1], v[0])
	s.put_away()
	eq(n.find_children("*", "SketchPanel", true, false).size(), 0, "later puts it away")
	s.later = false
	s.asked = true
	s.state = "current"
	s.changed.emit()
	ok(_words(n).contains(Data.text("update_current", {"now": "0.1.0"})), "an answer for somebody who asked")
	n.free()
	s.free()

func test_wrong_version_says_who_is_old() -> void:
	await tree.process_frame
	var s := GameServer.new()
	tree.root.add_child(s)
	s.serve_public({"map": "classic", "difficulty": "normal", "seed": 5})
	ok(s.listen(8437, true), "port opens")
	var why: Array[String] = []
	var c := NetClient.new()
	c.ended.connect(func(w: String) -> void: why.append(w))
	c.start_remote("ws://127.0.0.1:8437", {"name": "Old"})
	c._join["v"] = Protocol.VERSION - 1
	var end: int = Time.get_ticks_msec() + 5000
	while why.is_empty() and Time.get_ticks_msec() < end:
		await tree.process_frame
		c.poll(0.016)
	eq(why, ["version"] as Array[String], "turned away")
	eq(c.their_version, Protocol.VERSION, "and told what the host speaks")
	s.shutdown()
	s.free()
	var app := MockApp.new()
	app.last_why = "version"
	var m := MainMenu.new()
	m.app = app
	tree.root.add_child(m)
	for v: Array in [[Protocol.VERSION + 1, "join_fail_version_mine"], [Protocol.VERSION, "join_fail_version_theirs"], [0, "join_fail_version"]]:
		app.host_protocol = v[0]
		m.fail("x")
		eq(m._error_text.text, Data.text(v[1]), "host speaks %d" % v[0])
	m.free()
	app.free()
