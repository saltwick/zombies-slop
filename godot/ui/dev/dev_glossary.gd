extends RefCounted
## Unit and meaning of a field, for hover texts. data/stats.json is the source; the rows below only cover
## table fields that are not stats (and map a field to its stat where one exists).

const AS_STAT := {"rpm": "fire_rate", "dmg": "damage", "head": "head_mult", "mag": "mag_size", "reload": "reload_time", "range_m": "melee_range"}
const FIELDS := {
	"dmg": "damage: hp per bullet or swing, at the gun's native tier", "head": "x: headshot factor", "rpm": "shots per minute", "mag": "bullets per magazine",
	"reserve": "bullets carried outside the magazine", "reload": "s: time to reload", "range": "m: how far it reaches", "pierce": "zombies one bullet goes through",
	"pellets": "projectiles per shot", "spread": "radians of random error", "hip": "spread without the scope", "recoil": "kick per shot", "box": "weight in the mystery box, 0 = never",
	"native": "tier the base damage is balanced for; it never drops below", "mods": "mod slots", "auto": "keeps firing while held", "kind": "how the trigger works", "class": "weapon family, used by glow-ups",
	"burst_dps": "hp/s: all pellets hitting the body, no reload", "sustained_dps": "hp/s: all pellets hitting the body, reloads counted",
	"cooldown": "s between swings", "radius": "m", "height": "m", "speed": "m/s", "reach": "m: how close before it swings", "rate": "s between its attacks",
	"hp": "x of the round's zombie health", "cost": "points", "mana": "mana per cast", "cd": "s before it can be cast again", "secs": "s", "ttl": "s it lasts",
	"k": "share of the round's zombie health", "stack": "how many times you can take it", "weight": "relative chance inside its group", "dur": "s",
	"max": "s: longest it can last", "bit": "bit in the snapshot", "every": "s between ticks", "per_player": "patches per player", "avoid": "extra path cost for zombies",
	"priority": "which voice wins when all are busy", "distance": "m heard from", "volume": "dB", "cooldown_ms": "ms before it may play again", "max_voices": "most at once",
}

static func tip(field: String) -> String:
	var stat: Dictionary = Data.row("stats", str(AS_STAT.get(field, field)))
	var out: String = field
	if FIELDS.has(field):
		out += "\n" + str(FIELDS[field])
	if not stat.is_empty():
		out += "\nstat %s (%s): %s" % [AS_STAT.get(field, field), stat.get("unit", ""), stat.get("desc", "")]
	return out

## One effect of a source as a readable line.
static func effect_text(e: Dictionary) -> String:
	if e.has("stat"):
		var unit: String = str(Data.row("stats", e["stat"]).get("unit", ""))
		var change: String = "x %s" % num(e["mul"]) if e.has("mul") else "%s%s %s" % ["+" if float(e.get("add", 0)) >= 0 else "", num(e.get("add", 0)), "" if unit == "x" else unit]
		return "%s %s%s" % [e["stat"], change.strip_edges(), "  [only %s]" % e["tag"] if e.has("tag") else ""]
	var parts: PackedStringArray = []
	for k: String in e:
		if k not in ["hook", "do"]:
			parts.append("%s %s" % [k, num(e[k]) if e[k] is float or e[k] is int else str(e[k])])
	return "on %s: %s (%s)" % [e.get("hook", "?"), e.get("do", "?"), ", ".join(parts)]

static func effect_tip(e: Dictionary) -> String:
	if e.has("stat"):
		var row: Dictionary = Data.row("stats", e["stat"])
		return "%s (%s): %s" % [e["stat"], row.get("unit", "?"), row.get("desc", "not in data/stats.json")]
	return "Hook: when '%s' happens, run action '%s' (docs/CONTENT.md)." % [e.get("hook"), e.get("do")]

static func num(v: Variant) -> String:
	var f: float = float(v)
	if absf(f - roundf(f)) < 0.0005:
		return str(int(roundf(f)))
	return str(snappedf(f, 0.001 if absf(f) < 1.0 else 0.01))
