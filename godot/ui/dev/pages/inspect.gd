extends "res://ui/dev/dev_page.gd"
## Live inspection: a frozen copy of one zombie or player, my effect sources and the numbers they make, and the message log.

var view: String = "entity"
var copy: Dictionary = {}       # the last devinfo
var _listening: Ctx
var _log_box: VBoxContainer
var _t: float = 0.0

func title() -> String:
	return "Inspect"

func rows() -> Array:
	return [{"id": "entity", "cells": {"name": "Inspect a zombie or player"}}, {"id": "effects", "cells": {"name": "My effect sources and stats"}}, {"id": "messages", "cells": {"name": "Message log, rates, sizes"}}]

func detail(id: String) -> Control:
	return UiD.para("Open the Inspect page (%s)." % id)

func full() -> Control:
	if not in_game():
		return UiD.col([UiD.label("Live inspect needs a running game.", "Heading", 24, Pal.PAPER)], 8)
	_listen()
	var tabs: HFlowContainer = UiD.choice(["entity", "effects", "messages"], view, func(v: String) -> void:
		view = v
		win.rebuild.call_deferred(), ["Zombie or player", "My effects and stats", "Messages"])
	_log_box = null
	var body: Control
	match view:
		"entity":
			body = _entity()
		"effects":
			body = _effects()
		_:
			_log_box = UiD.col([], 6)
			_fill_log()
			body = Ui.scroll(_log_box)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return UiD.col([tabs, body], 8)

func _listen() -> void:
	if _listening == ctx:
		return
	_listening = ctx
	ctx.on("devinfo", _on_info)

func _on_info(e: Dictionary) -> void:
	copy = e
	if win.host.is_open and win.page() == self:
		win.rebuild.call_deferred()

func inspect(kind: String, id: int) -> void:
	if not in_game():
		return
	_listen()
	view = "entity"
	dev("inspect", {"kind": kind, "id": id})

## The zombie or player closest to the middle of my screen.
func inspect_aimed() -> void:
	if not in_game():
		return
	var eye: Vector3 = ctx.camera.global_position
	var dir: Vector3 = -ctx.camera.global_basis.z
	var best: float = 0.9
	var found: Array = []
	for z: ZView in ctx.zombies.values():
		var d: float = dir.dot((z.pos + Vector3(0, z.height * 0.55, 0) - eye).normalized())
		if d > best:
			best = d
			found = ["zombie", z.id]
	for q: PView in ctx.players.values():
		var d: float = dir.dot((q.pos + Vector3(0, 1.0, 0) - eye).normalized())
		if q.id != ctx.my_id and d > best:
			best = d
			found = ["player", q.id]
	if found.is_empty():
		inspect("player", ctx.my_id)
	else:
		inspect(found[0], found[1])

func _entity() -> Control:
	var list: VBoxContainer = UiD.col([], 3)
	list.add_child(UiD.button("What I am looking at (F4)", inspect_aimed))
	list.add_child(UiD.label("Players", "Big"))
	for r: Dictionary in ctx.G.get("players", []):
		var id: int = int(r["id"])
		list.add_child(UiD.button("%d  %s%s" % [id, r.get("name", "?"), "  (me)" if id == ctx.my_id else ""], inspect.bind("player", id)))
	var ids: Array = ctx.zombies.keys()
	var me: Vector3 = ctx.player.pos
	ids.sort_custom(func(a: int, b: int) -> bool: return ctx.zombies[a].pos.distance_squared_to(me) < ctx.zombies[b].pos.distance_squared_to(me))
	list.add_child(UiD.label("Zombies, nearest first (%d)" % ids.size(), "Big"))
	for id: int in ids.slice(0, 40):
		var z: ZView = ctx.zombies[id]
		list.add_child(UiD.button("%d  %s  %.0f m  %d%% hp" % [id, z.type, z.pos.distance_to(me), z.hp], inspect.bind("zombie", id)))
	var left: ScrollContainer = Ui.scroll(UiD.card(list, ""))
	left.custom_minimum_size.x = 280
	left.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var right: VBoxContainer = UiD.col([], 6)
	var fields: Dictionary = copy.get("fields", {})
	if copy.is_empty():
		right.add_child(UiD.note("Pick somebody on the left. You get every sim field, copied at that moment."))
	elif copy.get("gone", false):
		right.add_child(UiD.note("%s %d is gone." % [copy["kind"], copy["id"]]))
	else:
		right.add_child(UiD.row([UiD.label("%s %d" % [copy["kind"], copy["id"]], "Heading", 22), UiD.label("frozen copy, sim time %.2f s" % float(copy.get("at", 0.0)), "Note"), UiD.button("Copy again", func() -> void: dev("inspect", {"kind": copy["kind"], "id": copy["id"]}))]))
		var rows_: Array = []
		var keys: Array = fields.keys()
		for k: String in keys:
			var v: Variant = fields[k]
			var text: String = Glossary.num(v) if v is float else str(v)
			rows_.append([k, text.left(400), k + " (sim field)"])
		right.add_child(UiD.kv(rows_, 2, 300.0))
	var scroll: ScrollContainer = Ui.scroll(UiD.card(right, ""))
	return UiD.row([left, scroll], 10)

## [{stat, tag, base, add, mul, value, from}] for every stat my sources touch.
func stat_rows(sources: Array) -> Array:
	var found: Dictionary = {}
	for src: String in sources:
		for e: Dictionary in Effects.of(src):
			if not e.has("stat"):
				continue
			var key: String = "%s|%s" % [e["stat"], e.get("tag", "")]
			var row: Dictionary = found.get_or_add(key, {"stat": e["stat"], "tag": e.get("tag", ""), "add": 0.0, "mul": 1.0, "from": PackedStringArray()})
			if e.has("add"):
				row["add"] += float(e["add"])
				row["from"].append("%s %s%s" % [src, "+" if float(e["add"]) >= 0.0 else "", Glossary.num(e["add"])])
			if e.has("mul"):
				row["mul"] *= float(e["mul"])
				row["from"].append("%s x%s" % [src, Glossary.num(e["mul"])])
	var player: Dictionary = Data.t("player")
	var bases: Dictionary = {"max_hp": player.get("hp", 100), "regen": player.get("regen", 0), "regen_delay": player.get("regen_delay", 0), "mana": player.get("mana", 100), "mana_regen": player.get("mana_regen", 0), "bleedout": player.get("bleedout", 0), "weapon_slots": 3, "max_mana": player.get("mana", 100), "perk_slots": Data.t("economy").get("perk_slots", 5)}
	var out: Array = found.values()
	for r: Dictionary in out:
		var unit: String = str(Data.row("stats", r["stat"]).get("unit", ""))
		var base: float = float(bases.get(r["stat"], 1.0 if unit == "x" else 0.0))
		r["base"] = base
		r["value"] = (base + r["add"]) * r["mul"]
		r["unit"] = unit
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["stat"] + a["tag"] < b["stat"] + b["tag"])
	return out

func _effects() -> Control:
	var sources: Array = ctx.me.get("fx", [])
	var w: Dictionary = {}
	var weapons: Array = ctx.me.get("weapons", [])
	if int(ctx.me.get("cur", 0)) < weapons.size():
		w = weapons[int(ctx.me.get("cur", 0))]
	var gun: Array = Guns.sources(w) if not w.is_empty() else []
	var box: VBoxContainer = UiD.col([], 8)
	box.add_child(UiD.label("Sources on me (%d) and on the gun in my hands (%d)" % [sources.size(), gun.size()], "Big"))
	var src_rows: Array = []
	for src: String in sources + gun:
		var texts: PackedStringArray = []
		for e: Dictionary in Effects.of(src):
			texts.append(Glossary.effect_text(e))
		src_rows.append([src, "on the gun" if src in gun and not src in sources else "on me", "\n".join(texts) if not texts.is_empty() else "no effects"])
	box.add_child(UiD.table(["source", "where", "effects"], src_rows) if not src_rows.is_empty() else UiD.note("Nothing yet. Give yourself a perk or a glow-up on the Cheats page."))
	box.add_child(UiD.label("Resulting stats: value = (base + adds) x muls", "Big"))
	var rows_: Array = []
	for r: Dictionary in stat_rows(sources + gun):
		var meta: Dictionary = Data.row("stats", r["stat"])
		var name_: Label = UiD.label(r["stat"], "Strong", 14, Color.TRANSPARENT, "%s (%s)" % [meta.get("desc", "not in data/stats.json"), meta.get("unit", "?")])
		rows_.append([name_, str(r["tag"]), Glossary.num(r["base"]), Glossary.num(r["add"]), Glossary.num(r["mul"]), "%s %s" % [Glossary.num(r["value"]), r["unit"]], ", ".join(r["from"])])
	box.add_child(UiD.table(["stat", "only", "base", "+ add", "x mul", "value", "comes from"], rows_, ["", "Tag the effect is limited to", "What the game starts from; 1 for factors"]))
	if not w.is_empty():
		box.add_child(UiD.label("Held gun: " + Guns.display_name(w), "Big"))
		var calc: Dictionary = (load("res://ui/dev/dev_calc.gd") as GDScript).call("weapon", w, _typed(sources))
		box.add_child(UiD.kv([["dmg per bullet", snappedf(calc["body"], 0.1), Glossary.tip("damage")], ["headshot", snappedf(calc["head"], 0.1), ""], ["rpm", roundf(calc["rpm"]), Glossary.tip("rpm")], ["magazine", float(calc["mag"]), ""], ["reload s", snappedf(calc["reload"], 0.01), ""], ["pierce", float(calc["pierce"]), ""]], 3))
	var scroll: ScrollContainer = Ui.scroll(UiD.card(box, ""))
	return scroll

static func _typed(list: Array) -> Array[String]:
	var out: Array[String] = []
	out.assign(list)
	return out

func _fill_log() -> void:
	if _log_box == null or not is_instance_valid(_log_box):
		return
	Ui.clear(_log_box)
	var log: RefCounted = win.host.log
	var top: VBoxContainer = UiD.col([], 6)
	var t: Dictionary = App.debug_stats().get("tick", {})
	top.add_child(UiD.row([UiD.button("Resume" if log.paused else "Pause", func() -> void:
		log.paused = not log.paused
		_fill_log()), UiD.label("ping %d ms%s" % [ctx.net.ping, ", sim tick avg %.2f ms, p99 %.2f ms" % [t["avg"], t["p99"]] if t.has("avg") else ""], "Strong"),
		UiD.note("in and out" if log.sees_out else "incoming only: outgoing is counted on the host", 320)]))
	var rows_: Array = []
	for r: Dictionary in log.table():
		rows_.append([r["key"], str(r["n"]), "%.1f" % r["per_s"], "%.0f" % r["bytes_s"], str(r["last"])])
	top.add_child(UiD.table(["message", "count", "per s", "bytes/s", "last size B"], rows_, ["", "since the panel first saw this game", "over the last 5 s", "unpacked size, over the last 5 s"]))
	_log_box.add_child(UiD.card(top, ""))
	var lines: Array = []
	for l: Array in log.lines.slice(maxi(0, log.lines.size() - 30)):
		lines.append(["%.2f" % l[0], l[1], l[2], str(l[3]), str(l[4])])
	lines.reverse()
	_log_box.add_child(UiD.card(UiD.table(["time", "dir", "kind", "B", "content"], lines), ""))

func tick(dt: float) -> void:
	_t -= dt
	if view == "messages" and _t <= 0.0:
		_t = 1.0
		_fill_log()
