extends TestCase

const Auth := preload("res://net/owner_auth.gd")

func _join(r: Room, peer: int, token: String = "") -> Dictionary:
	r.packets.clear()
	if peer != GameServer.LOCAL:
		r.handle(peer, {"t":"@relay", "room":"test-instance", "seat":peer})
	r.handle(peer, {"t": "join", "token": token})
	for packet: Array in r.packets:
		if packet[0] is PackedInt32Array:
			var m := Protocol.decode_server(packet[1])
			if m.t == "welcome":
				return m
	return {}

func test_connection_proof() -> void:
	var key := Crypto.new().generate_rsa(2048)
	var wrong := Crypto.new().generate_rsa(2048)
	var r := Room.new()
	r.setup({"code": "TEST", "map": "classic", "seed": 7})
	var pub := CryptoKey.new()
	eq(pub.load_from_string(key.save_to_string(true), true), OK, "throwaway public key")
	r.public_key = pub
	var host := _join(r, 1)
	var guest := _join(r, 2)
	var a: SimPlayer = r.sim.players[host.id]
	var b: SimPlayer = r.sim.players[guest.id]
	var give := {"t": "dev", "cmd": "give", "w": "ak"}
	r.handle(1, {"t": "owner", "proof": Auth.sign(wrong, host.nonce, host.id, "local")})
	r.handle(1, {"t": "start"})
	for peer: int in [1, 2]:
		r.handle(peer, give)
		var p: SimPlayer = r.sim.players[r.pid_of[peer]]
		ok(not r.sim.may_dev(p) and p.weapon().id != "ak", "no proof or wrong key, peer %d" % peer)
	var binding := Auth.binding("test-instance", 2)
	var proof := Auth.sign(key, guest.nonce, guest.id, binding)
	var signed := Crypto.new().sign(HashingContext.HASH_SHA256, Auth.feedback(guest.nonce, "test-instance", 2), key)
	ok(not Crypto.new().verify(HashingContext.HASH_SHA256, Auth.feedback(guest.nonce, "other-instance", 2), signed, pub), "feedback cannot cross rooms")
	ok(not Crypto.new().verify(HashingContext.HASH_SHA256, Auth.feedback(guest.nonce, "test-instance", 3), signed, pub), "feedback cannot cross seats")
	ok(not Auth.verify(pub, guest.nonce, guest.id, Auth.binding("other-instance", 2), proof), "forwarded room refused")
	ok(not Auth.verify(pub, guest.nonce, guest.id, Auth.binding("test-instance", 3), proof), "forwarded seat refused")
	ok(not Auth.verify(pub, guest.nonce, host.id, binding, proof), "bound to this player")
	ok(not Auth.verify(pub, guest.nonce, guest.id, "ELSE", proof), "bound to this room")
	r.handle(2, {"t": "owner", "proof": proof})
	r.handle(2, give)
	eq(b.weapon().id, "ak", "owner as guest gets the gun")
	r.handle(2, {"t": "dev", "cmd": "round", "n": 3})
	ok(r.sim.may_dev(b) and not r.sim.may_dev(a), "only the owner across rounds")
	r.handle(2, {"t": "@gone"})
	var next := _join(r, 3, guest.token)
	ok(next.id == guest.id and next.nonce != guest.nonce and not r.sim.may_dev(b), "rejoin needs fresh proof")
	r.handle(3, {"t": "owner", "proof": proof})
	ok(not r.sim.may_dev(b), "old answer refused")
	r.handle(3, {"t": "@gone"})
	next = _join(r, 4, guest.token)
	r.handle(4, {"t": "owner", "proof": Auth.sign(key, next.nonce, next.id, Auth.binding("test-instance", 4))})
	ok(r.sim.may_dev(b), "owner can prove it again")
	r.sim.reset("lobby")
	r.handle(1, {"t": "host", "id": b.id})
	eq(r.sim.module("players").get("host_id"), b.id, "new leader")
	ok(r.sim.may_dev(b) and not r.sim.may_dev(a), "ownership survives change of leader")
	r.dispose()

func test_lan_no_owner_challenge() -> void:
	var room := Room.new()
	room.setup({"map":"classic", "seed":7})
	var host := _join(room, GameServer.LOCAL)
	room.handle(2, {"t":"join"})
	ok(host.has("nonce") and not room._challenge.has(2), "only the local host can prove ownership on LAN")
	room.dispose()


func test_owner_cannot_cross_relay_addresses() -> void:
	const Relay := preload("res://net/relay_link.gd")
	var official := Relay.new()
	var foreign := Relay.new()
	official._url = "wss://relay.example.org"
	foreign._url = "wss://other.example.org"
	# The foreign relay supplies every other field verbatim.
	official.room = "314c62b7-cd3b-49ff-a64a-0d014cb78c43"
	foreign.room = official.room
	var nonce := Crypto.new().generate_random_bytes(32)
	var key := Crypto.new().generate_rsa(2048)
	var pub := CryptoKey.new()
	eq(pub.load_from_string(key.save_to_string(true), true), OK, "temporary verifier")
	var answer := Auth.sign(key, nonce, 3, Auth.binding(foreign.context(), 2))
	ok(Auth.verify(pub, nonce, 3, Auth.binding(foreign.context(), 2), answer), "right address")
	ok(not Auth.verify(pub, nonce, 3, Auth.binding(official.context(), 2), answer), "other relay refused")
	var feedback := Crypto.new().sign(HashingContext.HASH_SHA256, Auth.feedback(nonce, foreign.context(), 2), key)
	ok(not Crypto.new().verify(HashingContext.HASH_SHA256, Auth.feedback(nonce, official.context(), 2), feedback, pub), "feedback proof is scoped to the relay")
