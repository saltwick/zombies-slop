class_name MapLoader
extends RefCounted
## Finds and reads map files. No autoloads in here, so command line tools can use it too.

const DIR := "res://data/maps/"

static func ids() -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(DIR):
		if f.ends_with(".json"):
			out.append(f.get_basename())
	return out

## By id, or by path for maps that are not in the game (tests).
static func read(id: String) -> Dictionary:
	if id.ends_with(".json"):
		return table(id)
	return table(DIR + id + ".json")

static func table(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("no such file: " + path)
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if v is Dictionary:
		return v
	push_error("bad json: " + path)
	return {}
