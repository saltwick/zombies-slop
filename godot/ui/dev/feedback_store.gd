extends RefCounted
## Called serially by the outbox worker. Incoming filenames are never taken from a packet.
const Feedback := preload("res://ui/dev/dev_feedback.gd")
const Relay := preload("res://net/feedback_relay.gd")
const MAX_SIDE := 1600
const MAX_FRIENDS := 500

static func save(n: Dictionary, shot: Image, marked: Image) -> Dictionary:
	n["words"] = Trail.redact(str(n.get("words", "")))
	var dir: String = Feedback._save_in(Feedback.folder())
	if shot.save_png(dir.path_join("shot.png")) != OK:
		return {}
	if marked != null and marked.save_png(dir.path_join("shot_marked.png")) != OK:
		return {}
	n["id"] = Crypto.new().generate_random_bytes(16).hex_encode()
	return n.merged({"path": dir}) if Feedback.write_note(dir, n) else {}

static func unsent() -> Array:
	var out: Array = []
	for n: Dictionary in Feedback.notes():
		if n.get("sent", false):
			continue
		if not Relay.valid_id(n.get("id")):
			n["id"] = Crypto.new().generate_random_bytes(16).hex_encode()
			if not update(n):
				continue
		out.push_front(n)
	return out

static func update(n: Dictionary) -> bool:
	var clean: Dictionary = n.duplicate()
	clean.erase("path")
	return Feedback.write_note(n["path"], clean)

static func _jpeg(img: Image) -> PackedByteArray:
	img.convert(Image.FORMAT_RGB8)
	var side: int = maxi(img.get_width(), img.get_height())
	if side > MAX_SIDE:
		img.resize(maxi(1, img.get_width() * MAX_SIDE / side), maxi(1, img.get_height() * MAX_SIDE / side))
	for quality: float in [0.84, 0.68, 0.48, 0.28]:
		var jpg: PackedByteArray = img.save_jpg_to_buffer(quality)
		if jpg.size() <= Relay.MAX_BYTES:
			return jpg
	img.resize(maxi(1, img.get_width() / 2), maxi(1, img.get_height() / 2))
	return img.save_jpg_to_buffer(0.5)

static func picture(n: Dictionary) -> PackedByteArray:
	for file: String in ["shot_marked.png", "shot.png"]:
		var path: String = n["path"].path_join(file)
		if FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			if img:
				return _jpeg(img)
	return PackedByteArray()

## Only the baseline JPEG produced by the game. Check the frame before letting a decoder allocate pixels.
static func bounded(jpg: PackedByteArray) -> bool:
	if jpg.size() < 16 or jpg.size() > Relay.MAX_BYTES or jpg[0] != 255 or jpg[1] != 216:
		return false
	var pos: int = 2
	var frame: bool = false
	while pos + 4 < jpg.size() and jpg[pos] == 255:
		var marker: int = jpg[pos + 1]
		var length: int = jpg[pos + 2] * 256 + jpg[pos + 3]
		if length < 2 or pos + 2 + length > jpg.size():
			return false
		if marker == 0xc0:
			if frame or length != 17 or jpg[pos + 4] != 8 or jpg[pos + 9] != 3:
				return false
			for i: int in [pos + 5, pos + 7]:
				var side: int = jpg[i] * 256 + jpg[i + 1]
				if side < 1 or side > MAX_SIDE:
					return false
			frame = true
		elif marker == 0xda:
			return frame and jpg[-2] == 255 and jpg[-1] == 217
		elif marker not in [0xe0, 0xdb, 0xc4, 0xdd]:
			return false
		pos += 2 + length
	return false

static func receive(n: Dictionary, data: PackedByteArray) -> Dictionary:
	var count: int = 0
	for old: Dictionary in Feedback.notes():
		if old.has("from"):
			count += 1
			if old.get("id") == n["id"]:
				return {"duplicate": true}
	if count >= MAX_FRIENDS or not bounded(data):
		return {}
	var img := Image.new()
	if img.load_jpg_from_buffer(data) != OK:
		return {}
	var clean: PackedByteArray = _jpeg(img)
	if clean.is_empty() or clean.size() > Relay.MAX_BYTES:
		return {}
	var dir: String = Feedback._save_in(Feedback.folder())
	var f := FileAccess.open(dir.path_join("shot.jpg"), FileAccess.WRITE)
	if f == null or not f.store_buffer(clean):
		return {}
	f.close()
	return n.merged({"path": dir}) if Feedback.write_note(dir, n) else {}

static func body(n: Dictionary, url: String) -> PackedByteArray:
	var dir: String = n["path"]
	var post := {"words": n.get("words", ""), "map": n.get("map", ""), "room": n.get("room_name", "")}
	if url.ends_with(Feedback.NOTE_DOOR):
		var copy: Dictionary = n.duplicate()
		copy.erase("path")
		post["note"] = copy
		for file: String in ["shot", "shot_marked"]:
			var path: String = dir.path_join(file)
			if FileAccess.file_exists(path + ".jpg"):
				post[file] = Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(path + ".jpg"))
			elif FileAccess.file_exists(path + ".png"):
				var img := Image.load_from_file(path + ".png")
				if img:
					img.convert(Image.FORMAT_RGB8)
					post[file] = Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.9))
	elif n.has("from"):
		return PackedByteArray() # legacy webhooks cannot represent who sent this
	return JSON.stringify(post).to_utf8_buffer()

## Public relay format. Explicit fields only, one downscaled picture, never the local note's path.
static func report(n: Dictionary, player: String) -> PackedByteArray:
	if n.has("from") or not Relay.valid_id(n.get("id")):
		return PackedByteArray()
	var jpg := picture(n)
	if not bounded(jpg):
		return PackedByteArray()
	var facts := {"id":n.id, "words":str(n.get("words", "")).left(Relay.MAX_WORDS),
		"platform":OS.get_name(), "version":str(ProjectSettings.get_setting("application/config/version"))}
	for k: String in ["time", "where", "map", "room_name", "room", "round", "quality", "look", "screen", "fps", "eye", "dir", "fov", "zombies"]:
		if n.has(k):
			facts[k] = n[k]
	return JSON.stringify({"name":Trail.redact(player).left(32), "note":facts, "shot":Marshalls.raw_to_base64(jpg)}).to_utf8_buffer()
