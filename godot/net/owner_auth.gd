extends RefCounted
## Only the public half ships. Sign a game-specific message, never arbitrary bytes from a server.
const PRIVATE := "user://owner.key"
const PUBLIC := "res://data/owner.pub"

static func verifier() -> CryptoKey:
	var key := CryptoKey.new()
	return key if key.load(PUBLIC, true) == OK else null

static func identity() -> CryptoKey:
	if not FileAccess.file_exists(PRIVATE):
		return null
	var key := CryptoKey.new()
	if key.load(PRIVATE) != OK or key.is_public_only():
		return null
	var pub := verifier()
	return key if pub and key.save_to_string(true) == pub.save_to_string(true) else null

static func digest(nonce: PackedByteArray, pid: int, room: String) -> PackedByteArray:
	return ("Dead Silly owner v2/%d/%s/%s" % [pid, room, nonce.hex_encode()]).sha256_buffer()

static func sign(key: CryptoKey, nonce: PackedByteArray, pid: int, room: String) -> PackedByteArray:
	return Crypto.new().sign(HashingContext.HASH_SHA256, digest(nonce, pid, room), key)

static func verify(key: CryptoKey, nonce: PackedByteArray, pid: int, room: String, proof: PackedByteArray) -> bool:
	return key != null and Crypto.new().verify(HashingContext.HASH_SHA256, digest(nonce, pid, room), proof, key)

## Supplied by each endpoint's own authenticated relay socket. Never from a game packet.
static func binding(room: String, seat: int) -> String:
	return "%s/%d" % [room, seat] if room != "" and seat >= 0 else ""

static func feedback(nonce: PackedByteArray, room: String, seat: int) -> PackedByteArray:
	return ("Dead Silly feedback v2/%s/%s" % [binding(room, seat), nonce.hex_encode()]).sha256_buffer()
