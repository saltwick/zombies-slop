extends RefCounted
## The panel needs the outcome of a command even while the clock is stopped.
const TABLES := {
	"give": ["weapons", "w"], "knife": ["knives", "w"], "gloves": ["gloves", "w"],
	"crate": ["crates", "id"], "perk": ["perks", "id"], "unperk": ["perks", "id"],
	"glow": ["glowups", "id"], "spell": ["spells", "id"], "mod": ["mods", "id"],
	"spawn": ["zombies", "ty"], "drop": ["powerups", "kind"], "drink": ["drinks", "id"],
	"status": ["statuses", "id"], "surf": ["surfaces", "kind"], "diff": ["difficulty", "preset"],
}

static func run(sim: Sim, p: SimPlayer, m: Dictionary) -> void:
	var cmd: String = str(m.get("cmd", ""))
	var why := _refused(sim, p, m, cmd)
	var result: String = ""
	if why == "":
		var count: int = sim.zombies.size()
		if sim._dev(p, m):
			result = _outcome(sim, p, m, cmd, count)
		else:
			why = "Unknown command"
	if why == "" and cmd == "status" and m.get("applied", 0) == 0:
		why = "These zombies are immune"
	if why == "" and result == "":
		why = "Could not do that here"
	sim.ev_to(p, "dev_result", {"ok": why == "", "text": result if why == "" else why})

static func _refused(sim: Sim, p: SimPlayer, m: Dictionary, cmd: String) -> String:
	if not sim.may_dev(p):
		return "Owner verification required"
	if sim.G.phase != "play":
		return "Start a test game first"
	if not p.alive() and cmd not in ["heal", "god", "killall", "freeze", "calm", "round", "inspect"]:
		return "Revive yourself first"
	if TABLES.has(cmd):
		var spec: Array = TABLES[cmd]
		if m.has(spec[1]) and Data.row(spec[0], str(m[spec[1]])).is_empty():
			return "Unknown %s" % spec[0]
	if cmd == "round" and sim.hold_rounds:
		return "Finish the boss fight first"
	if cmd == "unperk" and not p.perks.has(m.get("id")):
		return "You do not have this perk"
	if cmd == "bot" and sim.active().size() >= Sim.MAX_PLAYERS:
		return "The game is full"
	if cmd == "story" and int(m.n) < 5 and sim.module("quest").call("fighting"):
		return "Finish the boss fight first"
	if cmd == "tier" and p.weapon().tier >= E.TIERS.size() - 1:
		return "Already at the top tier"
	if cmd == "mod" and not m.has("id") and Progress.mod_pool(p.weapon()).is_empty():
		return "No more mods fit this gun"
	if cmd == "mod" and p.weapon().mods.has(m.get("id")):
		return "Already on this gun"
	if cmd == "status" and sim.zombies.is_empty():
		return "Spawn a zombie first"
	if cmd == "spawn" and sim.zombies.size() >= 250:
		return "Already 250 zombies"
	if cmd == "card":
		for card: String in m.get("l", []):
			if Data.row("cards", card).is_empty():
				return "Unknown card"
	return ""

static func _outcome(sim: Sim, p: SimPlayer, m: Dictionary, cmd: String, count: int) -> String:
	var id: String = str(m.get("id", ""))
	var title: String = ""
	if TABLES.has(cmd):
		var spec: Array = TABLES[cmd]
		var key: String = str(m.get(spec[1], ""))
		title = str(Data.row(spec[0], key).get("name", key))
	match cmd:
		"give", "wash", "tier":
			var w: Dictionary = p.weapon()
			if cmd == "give" and w.id != m.w:
				return ""
			return "Got: %s, %s%s" % [Guns.display_name(w), E.TIERS[w.tier], " (washed)" if w.pap else ""]
		"knife", "gloves": return "Got: " + title if p.get(cmd) == m.w else ""
		"crate": return str(m.get("prize", ""))
		"perk": return "Got all perks" if id == "" else ("Got: " + title if p.perks.has(id) else "")
		"unperk": return "Removed: " + title if not p.perks.has(id) else ""
		"glow": return "Glow-up offer" if id == "" else ("Got: " + title if p.glow[-1].get_slice("@", 0) == id else "")
		"spell":
			if id == "":
				return "Next roll: " + str(m.get("luck", ""))
			var slot: int = p.spells.find(id)
			return "%s on key %d" % [title, slot + 1] if slot == m.get("slot", 0) else ""
		"mod":
			var mods: Array = p.weapon().mods
			return "Got: " + str(Data.row("mods", mods[-1]).name) if not mods.is_empty() and (id == "" or mods.has(id)) else ""
		"spawn":
			var n: int = sim.zombies.size() - count
			return "Spawned %d: %s" % [n, title] if n > 0 else ""
		"dummy", "llama": return "Spawned: " + cmd.capitalize() if sim.zombies.size() > count else ""
		"bot": return "Bot joined"
		"story": return "Quest step %d" % sim.G.quest.step
		"bossmove": return "Next attack: " + str(m.w)
		"slow": return "Speed: %s" % sim.module("dev_tools").get("scale")
		"box": return "Next box: " + str(Guns.def(p.mem.dev_box.w).name)
		"offer": return ("Got: " if p.weapon().id == m.w else "Offered: ") + str(Guns.def(m.w).name)
		"banana": return "%d bananas" % p.bananas
		"jackpot": return "Jackpot on the next pull"
		"rest": return "Spells ready"
		"forget": return "Cleared perks, glow-ups and spells"
		"inspect": return "Inspected %s %d" % [m.kind, m.id]
		"killall": return "Killed %d" % (count - sim.zombies.size())
		"round": return "Round %d" % sim.G.round
		"god": return "God on" if p.god else "God off"
		"unlimited": return "Unlimited ammo on" if p.mem.has("unlimited") else "Unlimited ammo off"
		"calm": return "No spawns" if sim.calm else "Spawns on"
		"freeze": return "Zombies frozen" if sim.module("dev_tools").get("frozen") else "Zombies moving"
		"heal": return "Full health" if p.alive() and p.hp == p.max_hp else ""
		"points": return "%d points" % p.points
		"power": return "Power on" if sim.G.power else ""
		"doors": return "Opened all doors"
		"drop": return "Dropped: " + title if sim.G.drops[-1].kind == m.kind else ""
		"status": return "%s on %d" % [title, m.applied]
		"surf": return "Dropped: " + title if m.get("placed") else title + " reacted with the ground"
		"drink":
			if m.get("now"):
				return "Got: " + title if p.mem.get("drinks", {}).has(id) else ""
			return "Bar changed" if not sim.G.bar.is_empty() else ""
		"card":
			var deck: RefCounted = sim.module("cards").call("deck_for", p)
			if deck == null:
				return ""
			if not m.has("l") or m.l.size() != 1:
				return "Deck ready"
			if m.l[0] == "rent":
				return "Rent pages in the deck" if deck.pile.has("rent") or deck.pages > 0 else ""
			return "Got: " + str(Data.row("cards", m.l[0]).name) if deck.hand[0].c == m.l[0] else ""
		"gum": return "Got: " + str(Data.row("powerups", "gum").name) if sim.module("gum").call("is_gum", p) else ""
		"summon":
			var pals: Array = sim.module("summons").get("pals")
			return "Spawned: " + str(m.what) if not pals.is_empty() and pals[-1].what == m.what else ""
		"diff": return "Using " + str(Data.row("difficulty", sim.difficulty).get("name", sim.difficulty))
		"layout": return "Layout changed" if sim.layout.picks.get(m.group) == m.option else ""
		"learn":
			if m.school == "blip":
				return "Got: " + str(Data.t("blip").tree[m.up].name) if p.stats.sources.has("up:blip." + str(m.up)) else ""
			var names: PackedStringArray = []
			for spell: String in p.spells:
				if spell != "":
					names.append(str(Data.row("spells", spell).name))
			return "Got: " + ", ".join(names)
	return cmd.capitalize() + " applied"
