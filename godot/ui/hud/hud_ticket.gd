class_name HudTicket
extends RefCounted
## The slip under the prompt: what the thing in front of me does, before I pay for it. Perks, the Gun Wash, guns on the wall. Altars and benches speak for themselves (ui/kit/spot_text.gd).

const W := 560.0
var icon: String = ""
var text: String = ""
var tone: Color = Pal.TEAL
var tier: String = ""
var flavor: String = ""
var _para := TextParagraph.new()
var _dim := TextParagraph.new()

## null when there is nothing worth saying.
static func about(ctx: Ctx, p: Dictionary) -> HudTicket:
	var it: Dictionary = item(ctx, str(p.get("id", "")))
	if str(p.get("type", "item")) != "item" or it.is_empty():
		return null
	var t := HudTicket.new()
	match str(it.get("kind", "")):
		"perk":
			var id: String = str(it.get("perk", ""))
			if (ctx.me.get("perks", []) as Array).has(id):
				return null
			t.icon = UiData.icon_of("perk", id)
			t.text = UiData.desc_of("perk", id)
			t.flavor = str(UiData.row("perk", id).get("flavor", ""))
			t.tone = Color(str(UiData.row("perk", id).get("color", "#35c2b0")))
		"machine", "pap":
			var list: Array = ctx.me.get("weapons", [])
			var i: int = int(ctx.me.get("cur", 0))
			if i >= list.size() or not str(p.get("key", "")).trim_prefix("prompt_") in ["machine", "machine_reroll"]:
				return null
			var g: String = str(list[i]["id"])
			t.icon = "machine"
			t.tone = Pal.PINK
			var strong: bool = list[i].get("sig", false) or E.TIERS.find(UiData.tier_of(list[i])) >= E.TIERS.find("epic") # only then the signature wakes up
			var key := "ticket_machine" if strong else "ticket_machine_weak"
			if g == "cards":
				key = "ticket_machine_cards"
			t.text = Data.text("ticket_reroll") if list[i].get("pap", false) else Data.text(key, {"name": str(Data.row("weapons", g).get("pap_name", "")), "sig": UiData.name_of("sig", g), "desc": UiData.desc_of("sig", g)})
		"wallbuy":
			var w: String = str(it.get("weapon", ""))
			t.icon = UiData.icon_of("weapon", w)
			t.text = UiData.desc_of("weapon", w)
			t.flavor = str(UiData.row("weapon", w).get("flavor", ""))
			t.tier = str(Data.row("weapons", w).get("native", "common"))
			t.tone = Pal.tier(t.tier)
		"bar":
			var d: String = str((ctx.G.get("bar", {}) as Dictionary).get(str(it["id"]), {}).get("drink", ""))
			var dr: Dictionary = Data.row("drinks", d)
			if dr.is_empty() or str(p.get("key", "")) != "prompt_bar":
				return null
			t.icon = str(dr["icon"])
			t.text = UiData.desc_of("drink", d)
			if float(dr.get("secs", 0.0)) > 0.0:
				t.text += " " + Data.text("ticket_secs", {"n": int(dr["secs"])})
			var mine: Array = (ctx.me.get("drinks", []) as Array).map(func(m: Array) -> String: return str(m[0]))
			if mine.has(d):
				t.text += " " + Data.text("ticket_drink_again" if float(dr.get("secs", 0.0)) > 0.0 else "ticket_drink_same")
			elif mine.size() >= int(Data.t("economy").get("bar", {}).get("most", 2)):
				t.text += " " + Data.text("ticket_drink_full")
			t.flavor = str(dr.get("flavor", ""))
			t.tone = Color(str(dr["color"]))
		"slots":
			if str(p.get("key", "")) != "prompt_slots":
				return null
			t.icon = "dice"
			t.text = Data.text("ticket_slots")
			t.tone = Pal.PINK
		_:
			return null
	if t.text.strip_edges() == "":
		return null
	t._para.width = W - 100
	t._para.add_string(t.text, UiTheme.body, 19)
	if t.flavor != "":
		t._dim.width = W - 100
		t._dim.add_string(t.flavor, UiTheme.body, 16)
	return t

## Items as this run's layout placed them.
static func item(ctx: Ctx, id: String) -> Dictionary:
	if ctx.grid and ctx.grid.get("items") is Dictionary:
		return ctx.grid.items.get(id, {})
	for i: Dictionary in Data.map(str(ctx.G.get("map", ""))).get("items", []):
		if str(i.get("id", "")) == id:
			return i
	return {}

func height() -> float:
	return maxf(62.0, _para.get_size().y + _dim.get_size().y + 26)

func draw(on: CanvasItem, at: Vector2) -> void: # at = top middle
	var ci: RID = on.get_canvas_item()
	var r := Rect2(at.x - W * 0.5, at.y, W, height())
	Sketch.shape(ci, Sketch.rect(r, 31, 8, 3), Pal.PAPER, 3.0, Vector2(3, 5))
	Sketch.shape(ci, Sketch.rect(Rect2(r.position + Vector2(10, 9), Vector2(58, r.size.y - 18)), 6, 6, 2), tone, 2.5, Vector2.ZERO)
	on.draw_texture_rect(UiIcon.tex(icon), Rect2(r.position + Vector2(10, r.size.y * 0.5 - 29), Vector2(58, 58)), false)
	var y: float = (r.size.y - _para.get_size().y - _dim.get_size().y) * 0.5
	_para.draw(ci, r.position + Vector2(82, y), Pal.INK)
	if flavor != "":
		_dim.draw(ci, r.position + Vector2(82, y + _para.get_size().y), Pal.MUTED)
