class_name UpdateInfo
extends RefCounted
## What version.json of a release says and what follows from it. Pure functions, no network, no files. Written by tools/release.sh.

const FORMAT := 1                     # raise when an old game can no longer understand the file: it then points to the download page
const MAX_PATCH := 512 << 20

## Setting -> address of the repository. Accepts "owner/repository" or a whole https address. "" = updates are off.
static func source_of(setting: String) -> String:
	var s: String = setting.strip_edges().trim_suffix("/").trim_suffix(".git")
	if RegEx.create_from_string("^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$").search(s):
		return "https://github.com/" + s
	return s if safe_url(s) else ""

## https only. Plain http just for this machine and only with --update-url (tests).
static func safe_url(url: String, local: bool = false) -> bool:
	if url.contains("@") or url.contains(" "):
		return false
	return RegEx.create_from_string("^https://[^/]+\\.[^/]+").search(url) != null or (local and is_local(url))

static func is_local(url: String) -> bool:
	return RegEx.create_from_string("^http://(127\\.0\\.0\\.1|localhost)(:\\d+)?(/|$)").search(url) != null

static func info_url(source: String) -> String:
	return source + "/releases/latest/download/version.json"

static func patch_url(source: String, info: Dictionary) -> String:
	return "%s/releases/download/v%s/%s" % [source, info["version"], info["file"]]

## Where a person gets the full version. The newest release often holds only a patch, so this names the full one.
static func page_url(source: String, info: Dictionary) -> String:
	return source + ("/releases/tag/v" + str(info["base"]) if info.get("base", "") != "" else "/releases")

## Where a redirect leads. "" when that is no place we may follow.
static func redirect(from: String, headers: PackedStringArray, local: bool = false) -> String:
	for h: String in headers:
		if h.to_lower().begins_with("location:"):
			var to: String = h.substr(9).strip_edges()
			if to.begins_with("/") and not to.begins_with("//"):
				to = from.left(from.find("/", from.find("://") + 3)) + to
			return to if safe_url(to, local) else ""
	return ""

## {} for anything that is not a sound version.json. A later format keeps only what we need to send people to the download page.
static func parse(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var m: Dictionary = json.data
	if not _is_version(m.get("version")) or not (m.get("format") is float) or int(m["format"]) < 1:
		return {}
	var out: Dictionary = {"format": int(m["format"]), "version": m["version"], "base": m["base"] if _is_version(m.get("base")) else "", "base_id": "", "file": "", "size": 0, "sha256": ""}
	if out["format"] > FORMAT:
		return out
	if out["base"] == "" or not _is_hash(m.get("base_id")):
		return {}
	out["base_id"] = (m["base_id"] as String).to_lower()
	if m.get("patch") == null: # the release is a full version
		return out if out["base"] == out["version"] else {}
	if not m["patch"] is Dictionary:
		return {}
	var p: Dictionary = m["patch"]
	if not p.get("file") is String or RegEx.create_from_string("^[A-Za-z0-9][A-Za-z0-9._-]*\\.pck$").search(p["file"]) == null or not _is_hash(p.get("sha256")):
		return {}
	if not p.get("size") is float or int(p["size"]) < 1 or int(p["size"]) > MAX_PATCH:
		return {}
	out.merge({"file": p["file"], "size": int(p["size"]), "sha256": (p["sha256"] as String).to_lower()}, true)
	return out

## "none": nothing newer. "patch": can be loaded over my files. "full": needs a fresh download.
static func decide(info: Dictionary, running: String, base_id: String) -> String:
	if not Bootstrap.newer(info["version"], running):
		return "none"
	return "patch" if info["format"] <= FORMAT and info["base_id"] == base_id and info["file"] != "" else "full"

static func _is_version(v: Variant) -> bool:
	return v is String and RegEx.create_from_string("^\\d{1,6}\\.\\d{1,6}\\.\\d{1,6}$").search(v) != null

static func _is_hash(v: Variant) -> bool:
	return v is String and RegEx.create_from_string("^[0-9a-fA-F]{64}$").search(v) != null
