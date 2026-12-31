extends RefCounted
## Private to this installation. Never put the endpoint in lobby state, feedback or diagnostic settings.
const FILE := "user://online-address"
static var _saved := ""
static var _loaded := false

static func parse(raw: String) -> String:
	if raw.length() > 180:
		return ""
	var s := raw.strip_edges().trim_prefix("wss://").trim_suffix("/")
	var pattern := "^([a-zA-Z0-9.-]{3,125})(?::([1-9][0-9]{0,4}))?(/[a-zA-Z0-9_-]{1,40})?$"
	var match_ := RegEx.create_from_string(pattern).search(s)
	if match_ == null:
		return ""
	var host := match_.get_string(1).to_lower()
	var labels := host.split(".")
	if labels.size() < 2 or labels[-1] in ["local", "localhost", "internal", "lan", "home", "arpa", "onion"]:
		return ""
	if not RegEx.create_from_string("^[a-z]{2,24}$").search(labels[-1]):
		return ""
	for label: String in labels:
		if label.is_empty() or label.length() > 63 or label.begins_with("-") or label.ends_with("-") or label.begins_with("xn--"):
			return ""
	var port := match_.get_string(2)
	if int(port) > 65535:
		return ""
	Trail.protect_host(host)
	return "wss://" + host + (":" + port if port != "" and port != "443" else "") + match_.get_string(3)

static func endpoint() -> String:
	if Args.has("relay"):
		var override: String = Args.text("relay")
		var port := int(override.get_slice(":", 2).get_slice("/", 0))
		if RegEx.create_from_string("^ws://127[.]0[.]0[.]1:[0-9]{1,5}(/relay)?$").search(override) and port > 0 and port <= 65535:
			return override
		return ""
	if not _loaded:
		_loaded = true
		if FileAccess.file_exists(FILE):
			_saved = parse(FileAccess.get_file_as_string(FILE))
		else:
			_saved = parse(str(Data.t("online").get("url", "")))
	return _saved

static func remember(url: String) -> bool:
	if Args.has("relay") or (url != "" and parse(url) != url):
		return false
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(url)
	f.close()
	_saved = url
	_loaded = true
	return true

static func note_url() -> String:
	var url := endpoint()
	return url.replace("wss://", "https://").replace("ws://", "http://") + "/note" if url != "" else ""

## What Copy puts on the clipboard: address and code in one word, so nobody reads the server's name by accident.
## This only hides it from a glance. Whoever has the game can turn it back, and has to: it is how the game finds the server.
const MARK := "DEADSILLY-"

static func copy_line(url: String, code: String) -> String:
	if not url.begins_with("wss://"):
		return code
	var salt := Crypto.new().generate_random_bytes(2)
	var plain := (url.trim_prefix("wss://") + "/" + code.replace("-", "")).to_utf8_buffer()
	var out := salt + _mix(plain, salt) + _sum(plain)
	return MARK + Marshalls.raw_to_base64(out).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")

## The address and code inside an invite, "" when it is damaged. Words around it do no harm.
static func open_line(raw: String) -> String:
	var found := RegEx.create_from_string("(?i:DEADSILLY-)([A-Za-z0-9_-]{16,300})").search(raw)
	if found == null:
		return ""
	var s := found.get_string(1).replace("-", "+").replace("_", "/")
	if s.length() % 4 == 1:
		return ""
	var b := Marshalls.base64_to_raw(s + "=".repeat((4 - s.length() % 4) % 4))
	if b.size() < 12:
		return ""
	var plain := _mix(b.slice(2, -4), b.slice(0, 2))
	return plain.get_string_from_ascii() if _sum(plain) == b.slice(-4) else ""

static func _mix(bytes: PackedByteArray, salt: PackedByteArray) -> PackedByteArray:
	var out := bytes.duplicate()
	var pad := PackedByteArray()
	for i: int in out.size():
		if i % 32 == 0:
			pad = (MARK + salt.hex_encode() + str(i)).sha256_buffer()
		out[i] ^= pad[i % 32]
	return out

static func _sum(plain: PackedByteArray) -> PackedByteArray:
	return (MARK + plain.hex_encode()).sha256_buffer().slice(0, 4)
