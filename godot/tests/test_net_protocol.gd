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
		["https://red-fox-jumps-high.trycloudflare.com", "wss://red-fox-jumps-high.trycloudflare.com", ""], ["red-fox-jumps-high", "wss://red-fox-jumps-high.trycloudflare.com", ""],
		["  Red fox jumps high ", "wss://red-fox-jumps-high.trycloudflare.com", ""], ["red-fox-jumps.trycloudflare.com", "wss://red-fox-jumps.trycloudflare.com", ""],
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

func test_net_tunnel_name() -> void:
	ok(Tunnel.name_exists('{"Status":0,"Answer":[{"name":"a-b.trycloudflare.com","type":1,"data":"104.16.0.1"}]}'), "name is live")
	ok(not Tunnel.name_exists('{"Status":3,"Authority":[{"type":6}]}'), "no such name")
	ok(not Tunnel.name_exists("<html>blocked</html>"), "junk is no answer")
