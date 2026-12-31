extends TestCase
## The feedback notes (ui/dev/dev_feedback.gd): what a mark points at, what stands near it, and what is written down. The whole way with keys and mouse: tools/feedback_check.sh.

const Feedback := preload("res://ui/dev/dev_feedback.gd")
const Canvas := preload("res://ui/dev/dev_canvas.gd")

func test_a_mark_points_where_the_camera_looked() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1600, 900)
	tree.root.add_child.call_deferred(view)
	await tree.process_frame
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.fov = 77.5
	cam.look_at_from_position(Vector3(3, 2, 5), Vector3(-4, 6, -9))
	cam.make_current()
	for at: Vector2 in [Vector2(0.5, 0.5), Vector2(0.1, 0.2), Vector2(0.93, 0.71)]:
		var want: Vector3 = cam.project_ray_normal(at * Vector2(view.size))
		ok(Feedback.ray_dir(cam.global_transform, cam.fov, 16.0 / 9.0, at).distance_to(want) < 0.01, "ray at %s" % at)
	view.queue_free()

func test_what_a_mark_means() -> void:
	eq(Canvas.point_of({"tool": "arrow", "points": PackedVector2Array([Vector2(0.1, 0.1), Vector2(0.6, 0.4)])}), Vector2(0.6, 0.4), "the tip")
	ok(Canvas.point_of({"tool": "pen", "points": PackedVector2Array([Vector2(0.2, 0.2), Vector2(0.4, 0.8), Vector2(0.6, 0.2)])}).is_equal_approx(Vector2(0.4, 0.5)), "the middle")

func test_rows_near_a_point() -> void:
	var map: Dictionary = {"items": [{"id": "far", "cx": 40, "cz": 40}, {"id": "box0", "cx": 5, "cz": 5}], "decor": [{"kind": "palm", "at": [10.5, 0, 11]}], "props": "none"}
	var near: Array = Feedback.near(map, Vector3(10.6, 1, 11.0))
	eq(near.size(), 2, "two within reach")
	ok(str(near[0]).begins_with("decor: palm") and str(near[1]).begins_with("items: box0"), "closest first: %s" % [near])

func test_note_on_disk() -> void:
	var base: String = OS.get_cache_dir().path_join("dead_silly_feedback_test_%d" % OS.get_process_id())
	var a: String = Feedback._save_in(base)
	var b: String = Feedback._save_in(base)
	ok(a != b, "two in one second do not share a folder")
	ok(Feedback.write_note(a, {"words": "ä \"railing\""}), "written")
	eq(Feedback.read_note(a)["words"], "ä \"railing\"", "read back")
	ok(Feedback.paste_text({"words": "hello"}, a).contains(a), "the text to paste names the folder")
	ok(not Feedback.good_address("") and not Feedback.good_address("file:///x") and Feedback.good_address("http://127.0.0.1/x"), "addresses")
	DirAccess.remove_absolute(a.path_join("note.json"))
	for d: String in [a, b, base]:
		DirAccess.remove_absolute(d)

const Relay := preload("res://net/feedback_relay.gd")
const Store := preload("res://ui/dev/feedback_store.gd")

func test_feedback_address() -> void:
	eq(Feedback.normalise(" my-computer:8398/ "), "http://my-computer:8398/api/note", "bare address")
	eq(Feedback.normalise("https://example.org/api/note"), "https://example.org/api/note", "no double suffix")
	eq(Feedback.normalise("file:///x"), "", "only HTTP")

func test_friend_picture_bounds() -> void:
	var img := Image.create(1600, 900, false, Image.FORMAT_RGB8)
	var bytes := img.save_jpg_to_buffer()
	ok(Store.bounded(bytes), "normal picture")
	ok(not Store.bounded(img.save_png_to_buffer()), "JPEG only")
	ok(not Store.bounded(bytes.slice(0, 40)), "incomplete")
	ok(not Store.bounded(Image.create(1601, 1, false, Image.FORMAT_RGB8).save_jpg_to_buffer()), "width checked before decoding")
	var packet: Dictionary = Relay.metadata({"words": "ok"})
	packet.merge({"id": "a".repeat(32), "data": PackedByteArray([1]), "size": 1, "at": 0})
	ok(Relay.valid_piece(packet), "piece shape")
	for bad: Dictionary in [{"size": Relay.MAX_BYTES + 1}, {"at": -1}, {"id": "../bad"}, {"words": "x".repeat(1501)}, {"map": []}, {"data": "JPEG"}]:
		ok(not Relay.valid_piece(packet.merged(bad, true)), "invalid fields dropped")

func test_feedback_route() -> void:
	var room := Room.new()
	room.setup({"map": "classic", "seed": 4})
	for peer: int in [1, 2, 3]:
		room.handle(peer, {"t": "join", "name": "Player%d" % peer})
	room.packets.clear()
	var listen := {"t": "feedback", "a": "listen", "on": true}
	room.handle(1, listen)
	eq(room.packets.size(), 0, "host without proof cannot collect")
	room.sim.players[room.pid_of[2]].verified = true
	room.handle(2, listen)
	eq(room.packets.size(), 2, "owner advertises to the other two")
	room.packets.clear()
	var piece: Dictionary = Relay.metadata({"words": "[b]text"})
	piece.merge({"t": "feedback", "a": "piece", "id": "a".repeat(32), "at": 0, "size": 1,
		"data": PackedByteArray([1]), "name": "Salt", "path": "../bad", "pid": 2})
	room.handle(3, piece)
	room.handle(3, piece)
	eq(room.packets.size(), 1, "one note per ten seconds")
	eq(room.packets[0][0], PackedInt32Array([2]), "private to guest owner")
	var forwarded := Protocol.decode_server(room.packets[0][1])
	eq(forwarded["name"], "Player3", "sender from connection")
	ok(not forwarded.has("path"), "no paths")
	room.dispose()

func test_feedback_receipt_survives_restart() -> void:
	var base: String = OS.get_cache_dir().path_join("dead_silly_receipt_%d" % OS.get_process_id())
	var old: Variant = Args.all.get("feedback_dir")
	Args.all["feedback_dir"] = base
	var n := {"id": "b".repeat(32), "from": "Guest", "words": "[b]literal", "sent": false}
	var image := Image.create(64, 48, false, Image.FORMAT_RGB8)
	var jpeg := image.save_jpg_to_buffer()
	var first: Dictionary = Store.receive(n, jpeg)
	ok(not first.is_empty(), "received on disk")
	eq(Store.receive(n, jpeg), {"duplicate": true}, "lost receipt cannot create another copy")
	eq(Store.unsent().size(), 1, "only one upload remains")
	var local: Dictionary = Store.save({"dir": [0, 1, 0], "sent": false}, image, null)
	ok(not Store.picture(local).is_empty(), "a camera direction is not a path")
	local["sent"] = true
	ok(Store.update(local), "delivery persists")
	eq(Feedback.read_note(local["path"])["dir"], [0.0, 1.0, 0.0], "keep camera direction")
	eq(Store.unsent().size(), 1, "do not send again")
	for saved: Dictionary in Feedback.notes():
		var dir: String = saved["path"]
		for file: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(file))
		DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(base)
	if old == null:
		Args.all.erase("feedback_dir")
	else:
		Args.all["feedback_dir"] = old
