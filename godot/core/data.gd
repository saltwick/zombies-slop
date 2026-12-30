extends Node
## Autoload. All designer tables from res://data/*.json, keyed by file name: Data.t("weapons")["pistol"]["dmg"].
## Read only while a game runs. The sim thread reads these too, so nobody may write into the returned dictionaries.

signal reloaded

var tables: Dictionary = {}
var strings: Dictionary = {}

func _init() -> void:
	reload()

func reload() -> void:
	var fresh: Dictionary = {}
	for f: String in DirAccess.get_files_at("res://data"):
		if f.ends_with(".json"):
			fresh[f.get_basename()] = read_json("res://data/" + f)
	var words: Dictionary = {}
	for f: String in DirAccess.get_files_at("res://data/strings"):
		if f.ends_with(".json"):
			words.merge(read_json("res://data/strings/" + f), true)
	_add_copy(fresh, words)
	tables = fresh
	strings = words
	reloaded.emit()

## The copywriter's files lie on top: data/copy/{strings,new_strings}.json replace texts, flavor.json fills the `flavor` of rows.
func _add_copy(fresh: Dictionary, words: Dictionary) -> void:
	words.merge(read_json("res://data/copy/strings.json"), true)
	words.merge(read_json("res://data/copy/new_strings.json"), true)
	var flavor: Dictionary = read_json("res://data/copy/flavor.json")
	for table: String in flavor:
		for id: String in flavor[table]:
			var at: Variant = fresh.get(table, {}).get(id)
			if table == "upgrades":   # schools.<school>.<upgrade> or blip.<upgrade>
				var path: PackedStringArray = id.split(".")
				var ups: Dictionary = fresh.get("schools", {}).get(path[1], {}).get("ups", {}) if path[0] == "schools" else fresh.get("blip", {}).get("tree", {})
				at = ups.get(path[-1])
			if at is Dictionary:
				(at as Dictionary)["flavor"] = flavor[table][id]
			else:
				push_warning("flavor for something unknown: %s %s" % [table, id])

static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("no such table: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("bad json: " + path)
	return {}

## A whole table, {} when it does not exist.
func t(table: String) -> Dictionary:
	return tables.get(table, {})

## One row, {} when it does not exist.
func row(table: String, id: String) -> Dictionary:
	return t(table).get(id, {})

func map(id: String) -> Dictionary:
	return read_json("res://data/maps/%s.json" % id)

## User facing text. A list picks one at random. Placeholders: {name}.
func text(key: String, vars: Dictionary = {}) -> String:
	var v: Variant = strings.get(key, key)
	if v is Array:
		v = (v as Array).pick_random() if not (v as Array).is_empty() else key
	return str(v).format(vars)
