extends TestCase

func test_net_roundtrip() -> void:
	var m := {"t": "s", "ts": 1.25, "z": PackedByteArray([1, 2, 3]), "p": [[1, Vector3(1, 2, 3)]]}
	eq(Protocol.decode_server(Protocol.encode(m)), m, "small message")
	var big := {"t": "g", "list": range(5000)}
	var bytes: PackedByteArray = Protocol.encode(big)
	eq(bytes[0], 1, "big ones are packed")
	ok(bytes.size() < var_to_bytes(big).size() / 3, "and smaller")
	eq(Protocol.decode_server(bytes), big, "big message")
	eq(Protocol.decode_client(bytes), {}, "a client may not send that much")

func test_net_no_objects() -> void:
	eq(Protocol.decode_client(Protocol.encode({"t": "x", "o": RefCounted.new()})), {}, "objects are refused")
	eq(Protocol.decode_client(Protocol.encode({"t": "x", "v": [[[[[[[1]]]]]]]})), {}, "too deep")
	eq(Protocol.decode_client(Protocol.encode({"t": "x", "v": INF})), {}, "infinite")

func test_net_addresses() -> void:
	for row: Array in [
		["1.2.3.4", "ws://1.2.3.4:8190", ""], ["host.lan:9000", "ws://host.lan:9000", ""], ["ws://a.b:1/", "ws://a.b:1", ""],
		["play.example.org:8190/bcdf", "ws://play.example.org:8190", "BCDF"], ["localhost", "ws://localhost:8190", ""], ["[::1]:8190", "ws://[::1]:8190", ""],
	]:
		eq(Protocol.parse_address(row[0]), {"url": row[1], "code": row[2]}, row[0])
	for bad: String in ["", "ftp://x", "a b", "host:abc", "user@host"]:
		eq(Protocol.parse_address(bad), {}, "refuses " + bad)

func test_net_clock_and_guessing() -> void:
	var s := SnapBuffer.new()
	var now: float = 100.0
	var worst: float = 0.0
	for f: int in 240: # 60 fps, packets every 50 ms
		now += 1.0 / 60.0
		s.note_frame(1.0 / 60.0)
		if f % 3 == 0:
			s.push({"ts": now - 50.0, "z": PackedByteArray(), "p": []}, now)
		if s.sample(now, 1.0 / 60.0) and f > 120:
			worst = maxf(worst, s.k)
	ok(worst <= 1.001, "steady packets never need guessing: %f" % worst)
	near(s.delay, 0.065, 0.005, "small buffer when steady")
	now += 0.4
	s.sample(now, 0.016)
	ok(s.k > 1.0 and s.k <= 1.0 + 0.1 / 0.05 + 0.001, "keeps moving for a moment when packets stop: %f" % s.k)

func test_net_jitter() -> void:
	for rtt: float in [0.1, 0.15]:
		var s := SnapBuffer.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 6351
		var sent := 0.0
		var due := rtt / 2
		var peak := 0.0
		var worst := 0.0
		for f: int in 7200:
			var now := f / 120.0
			s.note_frame(1.0 / 120)
			if now >= due:
				s.push({"ts":sent, "z":PackedByteArray(), "p":[]}, now)
				sent += 0.05
				due = sent + rtt / 2 + rng.randf_range(-0.02, 0.02)
			if s.sample(now, 1.0 / 120) and f > 240:
				peak = maxf(peak, s.k)
				worst = maxf(worst, s.delay)
		ok(peak < 3.0 and worst < 0.125, "RTT %.0f ms with jitter, no stalls, peak k %.2f buffer %.3f" % [1000*rtt, peak, worst])

func test_net_game_envelopes() -> void:
	for m: Dictionary in [{"t":"g","phase":"other"}, {"t":"g","phase":"play","players":3}, {"t":"s","ts":NAN}, {"t":"welcome","id":"x"}, {"t":"e","k":"chat","m":[]}, {"t":"feedback","a":4}]:
		ok(not Protocol.server_shape(m), "missing or invalid fields")
	var huge := PackedByteArray([1, 0, 0, 0, 0, 0, 0, 0, 0])
	huge.encode_u32(1, Protocol.MAX_SERVER + 1)
	eq(Protocol.decode_server(huge), {}, "oversized plain length")

func test_invite_input() -> void:
	const Relay := preload("res://net/relay_link.gd")
	eq(Relay.clean("  k7mp - 3r8x  "), "K7MP3R8X", "pasted invite")
	for s: String in ["K7MP3R8", "I7MP3R8X", "07MP3R8X", "K7MP3R8X.org"]:
		eq(Relay.clean(s), "", "invalid code " + s)
	var old: Variant = Args.all.get("relay")
	Args.all["relay"] = "ws://127.0.0.1:8405"
	eq(Relay.endpoint(), Args.all["relay"], "local test override")
	for url: String in ["ws://127.0.0.1:0", "ws://127.0.0.1:65536", "ws://127.0.0.1.example.org:8405", "wss://example.org"]:
		Args.all["relay"] = url
		eq(Relay.endpoint(), "", "reject external override")
	if old == null:
		Args.all.erase("relay")
	else:
		Args.all["relay"] = old


func test_invite_address() -> void:
	const Relay := preload("res://net/relay_link.gd")
	const Address := preload("res://net/online_address.gd")
	for url: String in ["ws://game.example.org", "http://game.example.org", "https://game.example.org", "localhost", "game.local", "game.localhost", "127.0.0.1", "[::1]", "2130706433", "127.1", "game.example.org/a/b", "game.example.org/..", "game.example.org/?x", "u@game.example.org", "game.example.org:0", "game.example.org:65536", "game.example.org/" + "a".repeat(200)]:
		eq(Address.parse(url), "", "reject an unsafe address")
	var url := Address.parse("Play.Example.org:10000/relay")
	eq(url, "wss://play.example.org:10000/relay", "canonical origin and mount")
	var line := Address.copy_line(url, "K7MP-3R8X")
	eq(Relay.invitation(line), {"code":"K7MP3R8X", "url":url}, "one-line invite")
	ok(line.begins_with(Address.MARK) and not line.to_lower().contains("example") and not line.contains("K7MP"), "nobody reads the address off an invite")
	ok(line != Address.copy_line(url, "K7MP-3R8X"), "and it looks different every time")
	eq(Relay.invitation("come in: " + line + " \n"), {"code":"K7MP3R8X", "url":url}, "words around it")
	for bad: String in [line.left(-3), line.left(30), line.left(20) + ("A" if line[20] != "A" else "B") + line.substr(21), Address.MARK, Address.MARK + "A".repeat(40)]:
		eq(Relay.invitation(bad), {}, "a damaged invite")
	eq(Relay.invitation(Address.copy_line("wss://127.0.0.1", "K7MP-3R8X")), {}, "an unsafe address stays one inside an invite")
	eq(Relay.invitation("play.example.org:10000/relay/K7MP-3R8X"), {"code":"K7MP3R8X", "url":url}, "typed by hand")
	eq(Address.parse("wss://play.example.org:443/"), "wss://play.example.org", "default port")
