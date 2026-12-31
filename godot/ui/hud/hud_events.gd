class_name HudEvents
extends RefCounted
## Turns server events into feed lines, banners, captions and toasts. All words from data/strings (keys ev_*).

const STREAK := {3: 0, 4: 1, 5: 2, 10: 3, 20: 4, 35: 5} # own kills within 4 s
const CHAIN := [5, 10, 20, 35]                          # kills less than CHAIN_GAP apart: a line in the feed
const CHAIN_GAP := 1.6
var hud: Hud
var ctx: Ctx
var _kills: Array[float] = []
var _tier: int = -1
var _chain: int = 0
var _chain_at: float = -9.0
var _help_at: float = -9.0
var _stage: int = 0
var _told: Dictionary = {}
var _tell_gap: float = 0.0

func _init(h: Hud) -> void:
	hud = h
	ctx = h.ctx
	var map: Dictionary = {
		"chat": _chat, "zdie": _zdie, "down": _down, "revived": _revived, "died": _line.bind("ev_died", "skull"), "respawn": _respawn, "door": _by.bind("ev_door", "door"),
		"poweron": _power, "buy": _buy, "powerup": _powerup, "round": _round, "roundend": _round_end, "quest": _quest, "rune": _by.bind("ev_rune", "quest"),
		"duck": _by.bind("ev_duck", "coins"), "goose": _by.bind("ev_goose", "goose"), "toilet": _by.bind("ev_toilet", "wet"), "toast": _toast, "chair": _chair, "join": _join.bind("ev_join"), "leave": _join.bind("ev_leave"),
		"slam": _slam, "gunbreak": _gunbreak, "llama": _llama, "boss": _boss, "win": _win, "phase": _phase, "unbox": _unbox, "case_shared": _shared, "react": _react, "learn": _learn, "slot": _slot, "loot": _loot,
	}
	for k: String in map:
		ctx.on(k, map[k])

func who(pid: Variant) -> Array:
	var r: Dictionary = ctx.row(int(pid)) if pid != null else {}
	return [str(r.get("name", Data.text("ev_somebody"))), Pal.player(int(r.get("color", 7)))]

func mine(pid: Variant) -> bool:
	return pid != null and int(pid) == ctx.my_id

func _line(e: Dictionary, key: String, icon: String) -> void:
	hud.feed([{"icon": icon}, who(e.get("pid")), Data.text(key)])

func _by(e: Dictionary, key: String, icon: String) -> void:
	if e.get("by") != null:
		hud.feed([{"icon": icon}, who(e["by"]), Data.text(key, {"n": e.get("n", "")})])

func _chat(e: Dictionary) -> void:
	var w: Array = who(e["pid"]) if e.get("pid") != null else ["", Pal.PAPER]
	hud.chat.line(w[0], w[1], str(e.get("m", "")))

func _zdie(e: Dictionary) -> void:
	var by: Variant = e.get("by")
	var ty: String = E.ZTYPES[int(e["ty"])] if e.get("ty") is int else str(e.get("ty", ""))
	if ty == "llama":
		hud.announce(Data.text("ev_llama_dead"), Data.text("ev_llama_dead_sub", {"name": who(by)[0]}), Pal.PINK, 3.0)
	elif ty == "brute" and by != null:
		hud.feed([{"icon": "zombie"}, who(by), Data.text("ev_brute", {"name": UiData.name_of("zombies", "brute")})])
	if not mine(by):
		return
	hud.hitmarker(bool(e.get("head", false)), true)
	_kills.append(ctx.time)
	while ctx.time - _kills[0] > 4.0:
		_kills.pop_front()
	var t: int = -1
	for n: int in STREAK:
		if _kills.size() >= n:
			t = STREAK[n]
	if t > _tier:
		hud.caption(Data.text("streak_%d" % t), [Pal.GOLD, Pal.ORANGE, Pal.PINK, Pal.TEAL, Pal.CYAN, Pal.RED][t])
	_tier = t
	_chain = _chain + 1 if ctx.time - _chain_at < CHAIN_GAP else 1
	_chain_at = ctx.time
	if CHAIN.has(_chain):
		hud.feed([{"icon": "skull"}, who(by), Data.text("ev_chain_%d" % CHAIN.find(_chain), {"n": _chain})])

func _down(e: Dictionary) -> void:
	_line(e, "ev_down", "floor")
	if not mine(e.get("pid")):
		hud.toast(Data.text("down_friend", {"name": who(e.get("pid"))[0]}), Pal.RED)

func _revived(e: Dictionary) -> void:
	if e.get("by") != null and e["by"] != e["pid"]:
		var bits: Array = [{"icon": "revive"}] # "{name} hauled {who} back": names keep their colours wherever they stand
		for part: String in str(Data.text("revive")).replace("{name}", "\n{name}\n").replace("{who}", "\n{who}\n").split("\n", false):
			bits.append(who(e["by"]) if part == "{name}" else (who(e["pid"]) if part == "{who}" else part))
		hud.feed(bits)
	else:
		_line(e, "ev_revived_self", "revive")

func _respawn(e: Dictionary) -> void:
	if mine(e.get("pid")):
		hud.toast(Data.text("ev_respawn"), Pal.CYAN)

func _power(e: Dictionary) -> void:
	hud.announce(Data.text("ev_power"), Data.text("ev_power_sub", {"name": who(e.get("by"))[0]}), Pal.GOLD)

## Somebody bought a spell or an upgrade for Blip. The `buy` that comes with it is only for the sound.
func _learn(e: Dictionary) -> void:
	var school: String = str(e.get("school", ""))
	var up: String = str(e.get("up", ""))
	var spell: bool = str(e.get("kind", "")) == "spell"
	var r: Dictionary = Data.row("spells", up) if spell else AbilityRules.tree(school).get(up, {})
	if spell and mine(e.get("pid")) and str(e.get("swap", "")) != "":
		hud.toast(Data.text("ev_spell_gone", {"name": UiData.name_of("spells", str(e["swap"]))}), Pal.SCHOOL.get(school, Pal.MAGIC))
	hud.feed([{"icon": str(r.get("icon", school))}, who(e.get("pid")), Data.text("ev_learned", {"name": str(r.get("name", up))})])

func _slot(e: Dictionary) -> void:
	if str(e.get("a", "")) == "jackpot":
		hud.announce(Data.text("ev_jackpot"), Data.text("ev_jackpot_sub", {"name": who(e.get("pid"))[0]}), Pal.GOLD, 3.6)

func _loot(e: Dictionary) -> void:
	if e.get("w") == "cards" and not mine(e.get("pid")):
		return
	if str(e.get("kind", "")) == "gun":
		hud.feed([{"icon": UiData.icon_of("weapon", str(e["w"]))}, who(e.get("pid")), Data.text("ev_floor_gun", {"name": UiData.gun_name({"id": e.w, "tier": e.get("tier", 0), "pap": e.get("pap", false)})})])

func _buy(e: Dictionary) -> void:
	if e.get("what") == "cards" and not mine(e.get("pid")):
		return
	if str(e.get("kind", "")) == "altar":
		return
	var what: String = str(e.get("what", ""))
	if str(e.get("kind", "")) == "bar":
		hud.feed([{"icon": UiData.icon_of("drink", what)}, who(e.get("pid")), Data.text("ev_perk", {"name": UiData.name_of("drink", what)})])
		return
	for v: Array in [["perk", "ev_perk"], ["weapon", "ev_gun"], ["school", "ev_learned"]]:
		if not UiData.row(v[0], what).is_empty():
			var key: String = "ev_machine" if str(e.get("kind", "")) in ["pap", "machine"] else v[1]
			hud.feed([{"icon": UiData.icon_of(v[0], what)}, who(e.get("pid")), Data.text(key, {"name": UiData.name_of(v[0], what)})])
			return

func _powerup(e: Dictionary) -> void:
	var r: Dictionary = Data.row("powerups", str(e.get("kind", "")))
	hud.announce(str(r.get("name", str(e.get("kind", "")).to_upper())), Data.text("ev_powerup_by", {"name": who(e["by"])[0]}) if e.get("by") != null else str(r.get("desc", "")), Color(str(r.get("color", "#ffc63f"))), 2.2)

func _round(e: Dictionary) -> void:
	var n: int = int(e.get("n", 1))
	var sp: Variant = e.get("special")
	if sp != null and str(sp) not in ["", "false", "0"]:
		hud.announce(Data.text("ev_hounds"), Data.text("ev_hounds_sub"), Pal.ORANGE, 3.4)
	else:
		hud.announce(Data.text("ev_round", {"n": n}), tannoy(n), Pal.TEAL, 3.6)

## The bored voice from the pool speakers.
static func tannoy(n: int) -> String:
	if n == 1:
		return Data.text("ev_round_first")
	return Data.text("announcer_round_%d" % n if Data.strings.has("announcer_round_%d" % n) else "announcer_round")

func _round_end(_e: Dictionary) -> void:
	hud.announce(Data.text("ev_round_end"), Data.text("ev_round_end_sub"), Pal.PAPER, 2.2)

func _quest(e: Dictionary) -> void:
	var text: String = str(e.get("msg", ""))
	if text == "" and e.has("key"):
		text = Data.text(str(e["key"]), e.get("vars", {}))
	hud.announce(Data.text("ev_quest_boss" if int(e.get("step", 0)) == 5 else "ev_quest"), text, Pal.CYAN, 3.8)

func _toast(e: Dictionary) -> void:
	if e.get("pid") == null or mine(e["pid"]):
		var c: Variant = e.get("color")
		var s: String = str(e["msg"]) if e.has("msg") else Data.text(str(e.get("key", "")), e.get("vars", {}))
		hud.toast(s, c if c is Color else (Color(str(c)) if c != null and Color.html_is_valid(str(c)) else Pal.PAPER))

func _chair(e: Dictionary) -> void:
	_line(e, "ev_chair_on" if e.get("on", false) else "ev_chair_off", "clock")

func _join(e: Dictionary, key: String) -> void:
	if int(e.get("pid", -1)) == ctx.my_id: # I know that I am here
		return
	hud.feed([{"icon": "person"}, [str(e.get("name", "?")), Pal.GOLD], Data.text(key)])

func _slam(e: Dictionary) -> void:
	var at: Variant = e.get("at", e.get("pos"))
	if at == null and e.has("x"):
		at = Vector3(float(e["x"]), 0, float(e["z"]))
	if at is Vector3 and ctx.player and Vector2(at.x - ctx.player.pos.x, at.z - ctx.player.pos.z).length() < float(e.get("r", 3.0)):
		hud.toast(Data.text("ev_slam"), Pal.RED)

func _gunbreak(e: Dictionary) -> void:
	var nm: String = UiData.name_of("weapon", str(e.get("w", "")))
	hud.feed([{"icon": "gun_wonder"}, who(e.get("pid")), Data.text("ev_break", {"name": nm, "n": e.get("shots", 0)})])
	if mine(e.get("pid")):
		hud.announce(Data.text("ev_break_big"), Data.text("ev_break", {"name": nm, "n": e.get("shots", 0)}), Pal.GOLD, 2.6)

func _llama(e: Dictionary) -> void:
	if str(e.get("a", "")) == "spawn":
		hud.announce(UiData.name_of("zombies", "llama"), Data.text("ev_llama_sub"), Pal.ORANGE, 3.6)

func _unbox(e: Dictionary) -> void:
	if not bool(e.get("rare", false)): # my own result stands on my reel
		return
	var it: Array = e["item"]
	if it[1] in ["cards", "heart_cards", "stacked_deck"] and not mine(e.get("pid")):
		return
	hud.feed([{"icon": "crate"}, who(e.get("pid")), Data.text("ev_unbox", {"name": UiData.name_of(ReelPanel.kind_of(it), str(it[1]))})])

func _shared(e: Dictionary) -> void:
	var it: Array = e["item"]
	var nm: String = Rules.weapon_name(str(it[1]), Data.tables, false, int(it[2])) if it[0] == "gun" else UiData.name_of(ReelPanel.kind_of(it), str(it[1]))
	hud.feed([{"icon": "crate"}, who(e["pid"]), Data.text("ev_shared", {"name": nm})])

func _react(e: Dictionary) -> void:
	if mine(e.get("by")) and (e.get("pos", Vector3.ZERO) as Vector3).distance_to(ctx.player.pos) > SpellReactions.REACH: # nearer ones carry their name in the world
		var nm: String = str(Data.row("reactions", str(e.get("kind", ""))).get("name", ""))
		if nm != "":
			hud.caption(nm, Pal.CYAN)

func _boss(e: Dictionary) -> void:
	var a: String = str(e.get("a", ""))
	match a:
		"rise": _title(1)
		"stage": _title(int(e.get("n", 1)))
		"wave", "sweep", "charge", "pull", "hearts", "shieldoff": # what to do, a few times only
			var n: int = int(_told.get(a, 0))
			if a in ["hearts", "shieldoff"] or (n < 3 and ctx.time > _tell_gap):
				_told[a] = n + 1
				_tell_gap = ctx.time + 2.6
				hud.toast(Data.text("boss_tip_" + a), Pal.GOLD if a in ["wave", "sweep"] else Pal.RED)

func _title(n: int) -> void:
	if n != _stage:
		_stage = n
		hud.announce(Data.text("boss_stage_%d" % n), Data.text("boss_stage_%d_sub" % n), Pal.RED, 4.2)

func _win(_e: Dictionary) -> void:
	hud.announce(Data.text("ev_win"), Data.text("ev_win_sub"), Pal.GOLD, 9.0)

func _phase(e: Dictionary) -> void:
	if str(e.get("now", "")) == "play":
		_stage = 0
		_told.clear()

func call_for_help() -> void:
	if ctx.time - _help_at > 4.0:
		_help_at = ctx.time
		ctx.send({"t": "chat", "m": Data.text("down_self")})
		ctx.send({"t": "emote", "e": "honk"})
