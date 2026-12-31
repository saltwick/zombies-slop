extends RefCounted
## The lists, search and tests all use these exact messages.
const PALS := ["goose", "bees", "storm", "cutout", "bread"]

static func action(label: String, cmd: String, opts: Dictionary = {}, tip: String = "") -> Dictionary:
	return {"label": label, "tip": tip, "message": opts.merged({"t": "dev", "panel": true, "cmd": cmd})}

static func for_row(page: String, key: String) -> Array:
	var kind := key.get_slice(":", 0)
	var id := key.get_slice(":", 1) if key.contains(":") else key
	match page:
		"weapons": return [action("Get", "give", {"w": id, "tier": Guns.native_tier(id)}, "Get at the native tier")]
		"gear":
			if kind == "crate":
				return [action("Get", "crate", {"id": id}, "Roll this case and get the prize")]
			return [action("Get", "gloves" if kind == "glove" else "knife", {"w": id})]
		"perks": return [action("Get", "perk", {"id": id}), action("Take away", "unperk", {"id": id})]
		"glowups": return [action("Get", "glow", {"id": id})]
		"magic":
			match kind:
				"spell": return [action("Key 1", "spell", {"id": id, "slot": 0}), action("Key 2", "spell", {"id": id, "slot": 1})]
				"school": return [action("Get", "learn", {"school": id}, "Get both spells")]
				"up": return [action("Get", "learn", {"school": "blip", "up": id.get_slice(".", 1)})]
				"blip": return [action("Use", "rest", {}, "Ready Blip and all spells")]
		"ground":
			if kind == "surface":
				return [action("Drop", "surf", {"kind": id}, "Place in front of you")]
			if kind == "status":
				return [action("Use", "status", {"id": id, "nearest": 5, "secs": 6}, "Apply to the five nearest zombies")]
		"mods":
			if kind == "sig":
				return [action("Get", "give", {"w": id, "tier": Guns.EPIC, "pap": true}, "Get the washed gun with this signature")]
			return [action("Get", "mod", {"id": id}, "Fit to your current gun")]
		"zombies": return [action("Spawn 1", "spawn", {"ty": id, "n": 1}), action("Spawn 10", "spawn", {"ty": id, "n": 10})]
		"loot":
			match kind:
				"grenades": return [action("Fill", "grenades", {}, "Fill your grenade pouch")]
				"power":
					var out := [action("Drop", "drop", {"kind": id}, "Drop here")]
					if id == "gum":
						out.append(action("Get", "gum"))
					return out
				"drink": return [action("Get", "drink", {"id": id, "now": true})]
				"card": return [action("Get", "card", {"l": [id], "free": true}, "Deal this card and set up its cost")]
				"pal": return [action("Spawn", "summon", {"what": id})]
		"maps": return [action("Start", "start_test", {"map": id}, "Leave the current game and start a solo test here")]
		"difficulty":
			if kind == "preset":
				return [action("Use", "diff", {"preset": id})]
	return []
