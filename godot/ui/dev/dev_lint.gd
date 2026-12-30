extends RefCounted
## Content checks: missing names, texts, icons, models and sounds, unknown stats and actions, broken references.

## Tables whose rows are things a player meets: they need a name, a description and an icon.
const NAMED: Array[String] = ["weapons", "knives", "gloves", "crates", "perks", "glowups", "mods", "signatures", "schools", "spells", "powerups", "zombies", "statuses", "surfaces", "tiers", "cards", "reactions", "drinks"]

static var _missing: Dictionary = {}

static func _add(out: Array, severity: String, check: String, where: String, what: String) -> void:
	out.append({"severity": severity, "check": check, "where": where, "what": what})

static func run() -> Array:
	var out: Array = []
	var actions: Dictionary = {}
	for m: Dictionary in (load("res://sim/actions.gd") as GDScript).get_script_method_list():
		actions[m["name"]] = true
	for table: String in NAMED:
		if Data.t(table).is_empty():
			_add(out, "error", "table", table, "missing or empty table")
		for id: String in Data.t(table):
			if Data.t(table)[id] is Dictionary:
				_row(out, "%s %s" % [table, id], Data.t(table)[id], actions)
	var schools: Dictionary = Data.t("schools")
	for s: String in schools:
		for u: String in schools[s].get("ups", {}):
			_row(out, "up %s.%s" % [s, u], schools[s]["ups"][u], actions)
		for sp: String in schools[s].get("spells", []):
			if not Data.t("spells").has(sp):
				_add(out, "error", "reference", "schools " + s, "unknown spell " + sp)
	for u: String in Data.t("blip").get("tree", {}):
		_row(out, "up blip." + u, Data.t("blip")["tree"][u], actions)
	for table: String in ["house_rules"]:
		for id: String in Data.t(table):
			if Data.t(table)[id] is Dictionary:
				_effects(out, "%s %s" % [table, id], Data.t(table)[id], actions)
	_weapons(out)
	_sounds(out)
	_assets(out)
	_maps(out)
	for key: String in missing_keys():
		_add(out, "error", "text", key, "string key used in " + ", ".join(missing_keys()[key]) + " is in no data/strings file")
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["severity"] + a["check"] + a["where"] < b["severity"] + b["check"] + b["where"])
	return out

static func _row(out: Array, where: String, r: Dictionary, actions: Dictionary) -> void:
	for f: String in ["name", "desc", "icon"]:
		if str(r.get(f, "")) == "":
			_add(out, "warn" if where.begins_with("reactions") or where.begins_with("cards") else "error", f, where, "no " + f)
	var icon: String = str(r.get("icon", ""))
	if icon != "" and not UiIcon.has(icon):
		_add(out, "warn", "icon", where, "no assets/icons/%s.svg, a stand-in shows" % icon)
	for f: String in ["name", "desc", "base", "twist", "flavor"]:
		var text: String = str(r.get(f, ""))
		if text.contains("\u2014") or text.contains("\u2013"):
			_add(out, "error", "text", where, "long dash in " + f)
	if r.has("desc") and UiData.fill(r).contains("{"):
		_add(out, "error", "text", where, "placeholder in desc that the row cannot fill: " + UiData.fill(r))
	_effects(out, where, r, actions)

static func _effects(out: Array, where: String, r: Dictionary, actions: Dictionary) -> void:
	for e: Variant in r.get("effects", []):
		if not e is Dictionary:
			_add(out, "error", "effect", where, "an effect is not an object")
		elif e.has("stat") and not e.has("hook"):
			if not Data.t("stats").has(e["stat"]):
				_add(out, "error", "stat", where, "stat '%s' is not in data/stats.json" % e["stat"])
			if e.has("add") == e.has("mul"):
				_add(out, "error", "stat", where, "needs exactly one of add and mul")
		elif e.has("hook"):
			var action: String = str(e.get("do", ""))
			if not actions.has(action):
				_add(out, "warn", "action", where, "action '%s' is not in sim/actions.gd yet" % action)
			if action == "status" and not Data.t("statuses").has(str(e.get("id", ""))):
				_add(out, "error", "reference", where, "unknown status " + str(e.get("id", "")))
			if action == "surface" and not Data.t("surfaces").has(str(e.get("kind", ""))):
				_add(out, "error", "reference", where, "unknown surface " + str(e.get("kind", "")))
		else:
			_add(out, "error", "effect", where, "neither stat nor hook")

static func _weapons(out: Array) -> void:
	var arms: Dictionary = Data.t("assets").get("arms", {})
	for id: String in Data.t("weapons"):
		var d: Dictionary = Data.row("weapons", id)
		var where: String = "weapons " + id
		if not E.WEAPONS.has(id):
			_add(out, "error", "order", where, "not in E.WEAPONS, it cannot go over the wire")
		if not Data.t("signatures").has(id):
			_add(out, "error", "reference", where, "no signature")
		if not d.get("pap_name"):
			_add(out, "warn", "name", where, "no pap_name")
		var sfx: String = str(d.get("sfx", ""))
		if sfx != "" and not Data.t("sounds").has(sfx):
			_add(out, "error", "sound", where, "sfx '%s' is not in data/sounds.json" % sfx)
		if not GunModels.has_model(id):
			_add(out, "warn", "model", where, "no assets/models/arms/%s.glb" % id)
	for table: String in ["knives", "gloves"]:
		for id: String in Data.t(table):
			if Data.t(table)[id] is Dictionary and not arms.has(id):
				_add(out, "warn", "model", "%s %s" % [table, id], "no model listed in data/assets.json")
	for id: String in Data.t("zombies"):
		var chars: Dictionary = Data.t("assets").get("chars", {})
		if Data.t("zombies")[id] is Dictionary and not (chars.has("zombie_" + id) or chars.has(id) or chars.has(id + "1")): # the boss: one model per stage
			_add(out, "warn", "model", "zombies " + id, "no model listed in data/assets.json")

static func _sounds(out: Array) -> void:
	for id: String in Data.t("sounds"):
		var r: Variant = Data.t("sounds")[id]
		if not r is Dictionary:
			continue
		if (r.get("files", []) as Array).is_empty() and not Data.t("sounds").has(str(r.get("alias", ""))):
			_add(out, "error", "sound", "sounds " + id, "no files")
		for f: String in r.get("files", []):
			if not ResourceLoader.exists(f):
				_add(out, "error", "sound", "sounds " + id, "missing file " + f)

static func _assets(out: Array) -> void:
	for group: String in Data.t("assets"):
		var list: Variant = Data.t("assets")[group]
		if list is Dictionary:
			for id: String in list:
				if not ResourceLoader.exists(str(list[id])):
					_add(out, "error", "model", "assets %s.%s" % [group, id], "missing file " + str(list[id]))

static func _maps(out: Array) -> void:
	for m: String in MapLoader.ids():
		for it: Dictionary in Data.map(m).get("items", []):
			for ref: Array in [["weapon", "weapons"], ["perk", "perks"], ["school", "schools"], ["crate", "crates"]]:
				if it.has(ref[0]) and not Data.t(ref[1]).has(str(it[ref[0]])):
					_add(out, "error", "reference", "map %s %s" % [m, it.get("id", "?")], "unknown %s '%s'" % [ref[0], it[ref[0]]])

## Keys the code asks Data.text for with a fixed string, that no strings file has. {key: [files]}. Read once per run of the game.
static func missing_keys() -> Dictionary:
	if not _missing.is_empty():
		return _missing
	var re := RegEx.create_from_string("(?:Data\\.text|toast_all)\\(\\s*\"([A-Za-z0-9_.]+)\"\\s*[,)]|\\.toast\\(\\s*[a-z_]+,\\s*\"([a-z0-9_.]+)\"\\s*[,)]")
	for path: String in scripts("res://"):
		var text: String = FileAccess.get_file_as_string(path)
		for hit: RegExMatch in re.search_all(text):
			var key: String = hit.get_string(1) if hit.get_string(1) != "" else hit.get_string(2)
			if not Data.strings.has(key):
				var list: Array = _missing.get_or_add(key, [])
				if not list.has(path.get_file()):
					list.append(path.get_file())
	return _missing

static func scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		if d not in ["tests", "tools", "assets", ".godot", ".shots", "docs", "mock"]:
			out.append_array(scripts(dir.path_join(d)))
	return out
