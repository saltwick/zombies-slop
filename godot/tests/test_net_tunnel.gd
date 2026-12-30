extends TestCase
## Goes out to the internet, so it only runs when asked for by name: tools/test.sh tunnel. Cloudflare may take many minutes to publish the address.

func test_tunnel_end_to_end() -> void:
	if not " ".join(OS.get_cmdline_user_args()).contains("tunnel"):
		return
	await tree.process_frame
	if not Tunnel.available():
		print("cloudflared is not installed, nothing tested")
		return
	App.host({"port": 8441, "tunnel": true, "seed": 3, "name": "Host"})
	var t0: int = Time.get_ticks_msec()
	while App.lobby.get("tunnel", "") != "on" and Time.get_ticks_msec() - t0 < 1210000 and (App.tunnel == null or App.tunnel.state != "failed"):
		await tree.process_frame
	eq(App.lobby.get("tunnel"), "on", "tunnel is up")
	if App.lobby.get("tunnel") != "on": # nothing to join, the reason is in the log
		App.leave()
		return
	print("tunnel up after %d ms, invite has %d words" % [Time.get_ticks_msec() - t0, str(App.lobby.get("invite", "")).split("-").size()])
	var pid: int = App.tunnel._proc.get("pid", 0)
	var to: Dictionary = Protocol.parse_address(App.lobby["invite"])
	var why: Array[String] = [""]
	var guest := NetClient.new()
	guest.ended.connect(func(w: String) -> void: why[0] = w)
	t0 = Time.get_ticks_msec()
	guest.start_remote(to["url"], {"name": "Guest", "color": 2})
	while not guest.in_game and why[0] == "" and Time.get_ticks_msec() - t0 < 30000:
		await tree.process_frame
		guest.poll(1.0 / 60.0)
	ok(guest.in_game, "guest joins through the invite words (%s)" % why[0])
	print("guest in after %d ms" % (Time.get_ticks_msec() - t0))
	App.start()
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000: # building the world blocks this process, which plays host and guest
		await tree.process_frame
		guest.poll(1.0 / 60.0)
	t0 = Time.get_ticks_msec()
	var snaps: int = 0
	var last: int = 0
	while Time.get_ticks_msec() - t0 < 6000:
		await tree.process_frame
		guest.poll(1.0 / 60.0)
		if guest.snaps.sample(guest.now(), 1.0 / 60.0) and guest.snaps.serial != last:
			last = guest.snaps.serial
			snaps += 1
	ok(snaps > 80, "%d snapshot steps in 6 s" % snaps)
	print("ping %d ms, buffer %d ms, %d steps" % [guest.ping, guest.snaps.delay * 1000.0, snaps])
	t0 = Time.get_ticks_msec()
	var ears := Thread.new() # a real guest listens while the host leaves, that blocks for half a second
	ears.start(func() -> void:
		while why[0] == "" and Time.get_ticks_msec() - t0 < 8000:
			guest.poll(1.0 / 60.0)
			OS.delay_msec(8))
	App.leave()
	while ears.is_alive():
		await tree.process_frame
	ears.wait_to_finish()
	print("goodbye after %d ms" % (Time.get_ticks_msec() - t0))
	eq(why[0], "host_left", "guest hears the host left")
	ok(not OS.is_process_running(pid), "cloudflared is gone")
