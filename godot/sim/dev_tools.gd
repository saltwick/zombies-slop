extends SimModule
## Dev commands that no feature module has. Registered last, so a module that grows its own handler wins.
## Only reachable with developer access (Sim.message checks it). Commands: give learn spell unperk forget power doors
## freeze slow killall offer box diff layout inspect story. Glow-ups and the bench have their own modules.

var scale: float = 1.0
var frozen: bool = false
var _stash: Array[SimModule] = []     # the real tickers while I drive them myself

func dispose() -> void:
	_stash.clear() # Includes this module if a room closes during freeze or slow motion.

func reset(_phase: String) -> void:
	_drive(false)
	scale = 1.0
	frozen = false

# ---- time ----
## Slow motion and freezing need to stand between the sim and its tickers: I become the only one and call the rest.
func _drive(on: bool) -> void:
	if on == not _stash.is_empty() or sim == null:
		return
	if on:
		_stash.assign(sim.tickers)
		sim.tickers.clear()
		sim.tickers.append(self)
	else:
		sim.tickers.assign(_stash)
		_stash.clear()

func tick(dt: float) -> void:
	_rig_box()
	if _stash.is_empty():
		return
	var d: float = dt * scale
	sim.now -= dt - d
	sim.dt = d
	var brains: SimModule = sim.module("zombies")
	for m: SimModule in _stash:
		if m == self or (frozen and (m == brains or m is BossModule)):
			continue
		m.tick(d)
		if sim.G["phase"] != "play":
			break

func world_state(g: Dictionary) -> void:
	if frozen or scale != 1.0 or sim.calm:
		g["dev"] = {"freeze": frozen, "slow": scale, "calm": sim.calm}

func player_row(p: SimPlayer, row: Dictionary) -> void:
	if p.god:
		row["god"] = true
	if p.mem.has("unlimited"):
		row["unlimited"] = true

# ---- commands ----
func dev(p: SimPlayer, m: Dictionary) -> bool:
	match str(m.get("cmd", "")):
		"give": _give(p, m)
		"learn": _learn(p, str(m.get("school", "")), str(m.get("up", "")))
		"spell":
			for q: SimPlayer in (sim.players.values() if m.get("all", false) else [p]):
				_spell(q, m)
		"story": _story(p, int(m.get("n", 1)))
		"unperk": _unperk(p, str(m.get("id", "")))
		"unlimited":
			if m.get("on", not p.mem.has("unlimited")):
				p.mem["unlimited"] = true
				sim.ev_to(p, "ammo", {"pid": p.id, "slot": "all"})
			else:
				p.mem.erase("unlimited")
			dev(p, {"cmd": "rest"})
		"heal":
			if p.dead:
				p.dead = false
				sim.module("players").call("respawn_spot", p, p.id)
				sim.touch_standing()
				sim.ev("respawn", {"pid": p.id, "pos": p.pos})
			elif p.down:
				sim.get_up(p, p)
			p.hp = p.max_hp
		"crate":
			var crate: Dictionary = Data.row("crates", str(m.get("id", "")))
			if not crate.is_empty():
				var item: Array = sim.module("crates").call("draw", p, crate)
				if item[0] == "gun":
					_give(p, {"w": item[1], "tier": item[2]})
					m["prize"] = "Got: " + Guns.display_name(p.weapon())
				else:
					p.set(item[0], item[1])
					sim.refresh_stats(p)
					var table: String = "knives" if item[0] == "knife" else "gloves"
					m["prize"] = "Got: " + str(Data.row(table, item[1]).name)
		"rest":
			p.mem.erase("magic")
			sim.ev_to(p, "cd", {"pid": p.id, "reset": true})
		"forget":
			p.glow.clear()
			p.perks.clear()
			p.schools.clear()
			Loadout.clear(p)
			p.mem.erase("dev_fx")
			p.mem.erase("glow")
			p.mem.erase("magic") # spell cooldowns
			p.mem.erase("quests") # a quest of a glow-up I no longer have would go on counting
			p.counts = {}
			for key: String in p.buffs.keys():
				Buffs.drop(sim, p, key)
			sim.refresh_stats(p)
		"power":
			if not bool(sim.G.get("power", false)):
				sim.G["power"] = true
				sim.ev("poweron", {"by": p.id})
		"doors":
			for id: String in sim.grid.doors:
				if not (sim.G["doors"] as Dictionary).get(id, false):
					sim.G["doors"][id] = true
					sim.grid.set_open(id)
					sim.ev("door", {"id": id, "by": p.id})
			sim.nav.refresh()
		"freeze":
			frozen = m.get("on", not frozen) == true
			_drive(frozen or scale != 1.0)
		"slow":
			scale = clampf(float(m.get("v", 1.0)), 0.05, 2.0)
			_drive(frozen or scale != 1.0)
		"calm": # nothing spawns and the round does not end, until turned off or the next game
			sim.calm = m.get("on", not sim.calm) == true
		"killall":
			for z: Zom in sim.zombies.values().duplicate():
				sim.kill(z, p, Hit.make(z, p, z.hp, [], "dev"))
		"offer": _offer(p, m)
		"box": p.mem["dev_box"] = {"w": str(m.get("w", "")), "tier": int(m.get("tier", -1))}
		"diff": _difficulty(m)
		"layout": _layout(p, str(m.get("group", "")), str(m.get("option", "")))
		"inspect": _inspect(p, str(m.get("kind", "zombie")), int(m.get("id", -1)))
		_:
			return false
	return true

func _give(p: SimPlayer, m: Dictionary) -> void:
	var id: String = str(m.get("w", ""))
	if Guns.def(id).is_empty():
		return
	sim.give_weapon(p, id, int(m.get("tier", -1)))
	for i: int in p.weapons.size():
		var w: Dictionary = p.weapons[i]
		if w["id"] != id:
			continue
		w["tier"] = maxi(int(m.get("tier", -1)), Guns.native_tier(id))
		var first_wash: bool = not w.pap and m.get("pap", false) == true
		w["pap"] = m.get("pap", false) == true
		if id == "cards" and first_wash and sim.module("cards"):
			sim.module("cards").deck_for(p).washed()
		w["el"] = str(m.get("el", ""))
		var mods: Array = []
		for mod: Variant in m.get("mods", []):
			if Data.t("mods").has(str(mod)):
				mods.append(str(mod))
		w["mods"] = mods
		w["sig"] = w["pap"] and int(w["tier"]) >= E.TIERS.find("epic")
		p.cur = i
	sim.refresh_stats(p)

## school "blip" and an upgrade of it: they live in my own list. Any other school: both its spells, or only `up` into the first empty slot (or the first one).
func _learn(p: SimPlayer, school: String, up: String) -> void:
	if school == "blip":
		if (Data.row("blip", "tree") as Dictionary).has(up):
			_own(p, "up:blip." + up)
		sim.refresh_stats(p)
		return
	var spells: Array = Data.row("schools", school).get("spells", [])
	if up == "":
		for i: int in spells.size():
			Loadout.put(sim, p, spells[i], i)
	elif Data.t("spells").has(up):
		Loadout.put(sim, p, up, maxi(0, p.spells.find("")) if not p.spells.has(up) else -1)

## {id, slot?, with?, luck?}: any spell on any key, `with` = names of the rows under "with" in data/spells.json, what its glow-ups do.
func _spell(p: SimPlayer, m: Dictionary) -> void:
	var id: String = str(m.get("id", ""))
	if id != "" and Data.row("spells", id).is_empty():
		return
	if id != "" or m.has("slot"):
		Loadout.put(sim, p, id, int(m.get("slot", 0)))
	if m.has("luck"): # what Toon Trouble rolls next: anvil, mallet, fizzle
		p.mem["luck_next"] = str(m["luck"])
	for what: Variant in m.get("with", []):
		_own(p, "trick:%s.%s" % [id, what])
	sim.refresh_stats(p)

func _own(p: SimPlayer, source: String) -> void:
	var list: Array = p.mem.get_or_add("dev_fx", [])
	if not list.has(source):
		list.append(source)

func effect_sources(p: SimPlayer) -> Array[String]:
	var out: Array[String] = []
	out.assign(p.mem.get("dev_fx", []))
	return out

## sim/perks.gd gives with "perk"; taking one away is mine.
func _unperk(p: SimPlayer, id: String) -> void:
	p.perks.erase(id)
	sim.refresh_stats(p)

func _offer(p: SimPlayer, m: Dictionary) -> void:
	var offers: SimModule = sim.module("offers")
	if offers != null and not Guns.def(str(m.get("w", ""))).is_empty():
		offers.call("offer", p, str(m["w"]), 60.0, int(m.get("tier", -1)))

## The story module's "quest" command, by another name: sim/quests.gd (glow-up quests) answers "quest" first.
func _story(p: SimPlayer, n: int) -> void:
	var quest: SimModule = sim.module("quest")
	if quest != null:
		quest.dev(p, {"cmd": "quest", "n": n})

## The next mystery box roll of this player shows what was asked for.
func _rig_box() -> void:
	var box: SimModule = sim.module("box")
	if box == null:
		return
	for p: SimPlayer in sim.players.values():
		if not p.mem.has("dev_box"):
			continue
		for b: Dictionary in box.call("boxes"):
			var hidden: Dictionary = box.get("_hidden")
			if b.get("state") == "roll" and int(b.get("by", -1)) == p.id and hidden.has(b["at"]):
				var want: Dictionary = p.mem["dev_box"]
				if not Guns.def(want["w"]).is_empty():
					hidden[b["at"]]["weapon"] = want["w"]
					hidden[b["at"]]["tier"] = maxi(int(want["tier"]), Guns.native_tier(want["w"]))
					hidden[b["at"]]["moves"] = false
				p.mem.erase("dev_box")
				break

func _difficulty(m: Dictionary) -> void:
	var preset: String = str(m.get("preset", ""))
	if preset != "" and Data.t("difficulty").has(preset):
		sim.difficulty = preset
		sim.G["difficulty"] = preset
		sim.load_difficulty()
	var knobs: Dictionary = m.get("set", {}) if m.get("set") is Dictionary else {}
	for path: Variant in knobs:
		sim.diff.set_knob(str(path), knobs[path])
	sim.invalidate_curves()
	var shop: SimModule = sim.module("shop")
	if shop != null and shop.has_method("_reprice"):
		shop.call("_reprice")

## A different option of one variant group: the run starts again on the same seed with every other pick kept.
func _layout(p: SimPlayer, group: String, option: String) -> void:
	if sim.layout == null or sim.layout.picks.get(group) == option or Layout.option(sim.layout.map, group, option).is_empty():
		return
	var picks: Dictionary = sim.layout.picks.duplicate(true)
	picks[group] = option
	if not Layout.valid(sim.layout.map, picks):
		sim.toast(p, "dev_layout_clash")
		return
	sim.layout_picks = picks
	sim.game_seed = sim.layout.seed
	sim.start()

# ---- inspect ----
## A frozen copy of every field, as plain data the client can show.
func _inspect(p: SimPlayer, kind: String, id: int) -> void:
	var what: Object = sim.players.get(id) if kind == "player" else sim.zombies.get(id)
	if what == null:
		sim.ev_to(p, "devinfo", {"kind": kind, "id": id, "gone": true, "fields": {}})
		return
	sim.ev_to(p, "devinfo", {"kind": kind, "id": id, "at": sim.now, "fields": fields(what)})

static func fields(what: Object) -> Dictionary:
	var out: Dictionary = {}
	for prop: Dictionary in what.get_property_list():
		if prop.name != "token" and int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out[str(prop["name"])] = plain(what.get(prop["name"]), 0)
	return out

static func plain(v: Variant, depth: int) -> Variant:
	if v is Object:
		if not is_instance_valid(v):
			return "<freed>"
		if v is SimPlayer:
			return "player %d %s" % [v.id, v.name]
		if v is Zom:
			return "zombie %d %s" % [v.id, v.ty]
		if v is Stats:
			return "sources: " + ", ".join(v.sources)
		var script: Script = v.get_script()
		return "<%s>" % (script.resource_path.get_file() if script else v.get_class())
	if v is Callable or v is Signal or v is RID:
		return "<%s>" % type_string(typeof(v))
	if depth >= 3 and (v is Array or v is Dictionary):
		return "... %d" % v.size()
	if v is Array:
		return (v as Array).slice(0, 40).map(func(e: Variant) -> Variant: return plain(e, depth + 1))
	if v is Dictionary:
		var out: Dictionary = {}
		for k: Variant in v:
			out[str(k)] = plain(v[k], depth + 1)
		return out
	return v
