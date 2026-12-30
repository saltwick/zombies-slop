class_name Stats
extends RefCounted
## Turns a set of effect sources (perk:jug, glow:x, ...) into numbers. Used by sim and client with the same data.
## value = (base + sum of adds) * product of muls. An entry with a tag only counts when that tag is asked for.
## Buffs are effects that come and go: set_buff() / clear_buff() change the same tables without a rebuild, and survive one.
## Whoever asks for a final number uses ask() (or limit() after adding up two Stats): it clamps to the `cap` in data/stats.json.

var sources: Array[String] = []
var hooks: Dictionary = {}    # event -> Array of {source, e: effect, key: unique per effect, gun: weapon id or ""}
var _add: Dictionary = {}     # stat -> [[tag, amount, buff key], ...]
var _mul: Dictionary = {}
const NONE: Array = []
var _cache: Dictionary = {}      # stat -> tags -> [sum, product]
var _buffs: Dictionary = {}   # key -> [effect, stacks]

## gun: these sources belong to this weapon only.
func rebuild(ids: Array[String], gun: String = "") -> void:
	sources = ids.duplicate()
	hooks = {}
	_add = {}
	_mul = {}
	_cache = {}
	var seen: Dictionary = {}
	for src: String in ids:
		var nth: int = int(seen.get(src, 0)) # the same glow-up twice counts and cools down separately
		seen[src] = nth + 1
		var list: Array = Effects.of(src)
		for i: int in list.size():
			var e: Dictionary = list[i]
			if e.has("hook"):
				(hooks.get_or_add(e["hook"], []) as Array).append({"source": src, "e": e, "key": "%s|%s#%d.%d" % [gun, src, nth, i], "gun": gun})
			elif e.has("stat"):
				_put(e, "", 1)
	for key: String in _buffs:
		_put(_buffs[key][0], key, _buffs[key][1])

func _put(e: Dictionary, key: String, stacks: int) -> void:
	if e.has("add"):
		(_add.get_or_add(e["stat"], []) as Array).append([e.get("tag", ""), float(e["add"]) * stacks, key])
	if e.has("mul"):
		(_mul.get_or_add(e["stat"], []) as Array).append([e.get("tag", ""), pow(float(e["mul"]), stacks), key])

## A temporary stat effect {stat, tag, add, mul}. The same key again replaces it.
func set_buff(key: String, e: Dictionary, stacks: int = 1) -> void:
	clear_buff(key)
	_buffs[key] = [e, stacks]
	_put(e, key, stacks)
	_cache = {}

func clear_buff(key: String) -> void:
	if not _buffs.has(key):
		return
	var stat: String = _buffs[key][0]["stat"]
	_buffs.erase(key)
	_cache = {}
	for table: Dictionary in [_add, _mul]:
		var list: Array = table.get(stat, [])
		for i: int in range(list.size() - 1, -1, -1):
			if (list[i] as Array).size() > 2 and list[i][2] == key:
				list.remove_at(i)
		if list.is_empty():
			table.erase(stat)

func clear_buffs() -> void:
	for key: String in _buffs.keys():
		clear_buff(key)

## The temporary effects of a `g` row (sim/buffs.gd rows), for the numbers a client works out itself: speed, fire rate, pierce, reload.
## A buff bound to a gun only counts for that gun. True when something changed.
func sync_buffs(rows: Array, gun: String = "") -> bool:
	var changed: bool = false
	var want: Dictionary = {}
	for b: Dictionary in rows:
		if str(b.get("gun", "")) in ["", gun]:
			want["%s|%s|%s|%s" % [b["id"], b["stat"], b.get("tag", ""), b.get("gun", "")]] = b
	for key: String in _buffs.keys():
		if not want.has(key):
			clear_buff(key)
			changed = true
	for key: String in want:
		var b: Dictionary = want[key]
		var stacks: int = int(b.get("stacks", 1))
		if not _buffs.has(key) or _buffs[key][1] != stacks:
			set_buff(key, b, stacks)
			changed = true
	return changed

func add_of(stat: String, tags: PackedStringArray = []) -> float:
	var sum: float = 0.0
	for a: Array in _add.get(stat, []):
		if a[0] == "" or tags.has(a[0]):
			sum += a[1]
	return sum

func mul_of(stat: String, tags: PackedStringArray = []) -> float:
	var out: float = 1.0
	for a: Array in _mul.get(stat, []):
		if a[0] == "" or tags.has(a[0]):
			out *= a[1]
	return out

func value(stat: String, base: float, tags: PackedStringArray = []) -> float:
	if not _add.has(stat) and not _mul.has(stat):
		return base
	var by_tags: Dictionary = _cache.get_or_add(stat, {})
	var both: Array = by_tags.get(tags, NONE)
	if both.is_empty():
		both = [add_of(stat, tags), mul_of(stat, tags)]
		by_tags[tags.duplicate()] = both
	return (base + both[0]) * both[1]

## The value, clamped the way data/stats.json says.
func ask(stat: String, base: float, tags: PackedStringArray = []) -> float:
	if not _add.has(stat) and not _mul.has(stat):
		return base
	return limit(stat, value(stat, base, tags), base)

## cap = {min, max: numbers; min_x, max_x: times the base; zero: true = exactly 0 is allowed although there is a min}
static func limit(stat: String, v: float, base: float) -> float:
	var cap: Dictionary = Data.row("stats", stat).get("cap", {})
	if cap.is_empty() or (v == 0.0 and cap.get("zero", false)):
		return v
	if cap.has("max_x"):
		v = minf(v, base * float(cap["max_x"]))
	if cap.has("min_x"):
		v = maxf(v, base * float(cap["min_x"]))
	return clampf(v, float(cap.get("min", -INF)), float(cap.get("max", INF)))

## True when some source carries {"stat": name} at all: switches such as "self_revive".
func has(stat: String) -> bool:
	return _add.has(stat) or _mul.has(stat)
