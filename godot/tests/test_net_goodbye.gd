extends TestCase
## The host leaves in the middle of a game: a guest over the network hears why, at once.

func test_guest_hears_host_left() -> void:
	await tree.process_frame
	App.host({"port": 8447, "seed": 3, "name": "Host"})
	var why: Array[String] = [""]
	var guest := NetClient.new()
	guest.ended.connect(func(w: String) -> void: why[0] = w)
	guest.start_remote("ws://127.0.0.1:8447", {"name": "Guest", "color": 2})
	await _poll(guest, func() -> bool: return guest.in_game or why[0] != "", 10.0)
	ok(guest.in_game, "guest is in (%s)" % why[0])
	App.start()
	await _poll(guest, func() -> bool: return false, 2.0)
	App.leave()
	var t0: int = Time.get_ticks_msec()
	await _poll(guest, func() -> bool: return why[0] != "", 4.0)
	print("      goodbye after %d ms: %s" % [Time.get_ticks_msec() - t0, why[0]])
	eq(why[0], "host_left", "guest hears the host left")

func _poll(guest: NetClient, done: Callable, secs: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - t0 < secs * 1000.0:
		await tree.process_frame
		guest.poll(1.0 / 60.0)
