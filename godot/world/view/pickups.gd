class_name PickupsView
extends Node3D
## Small things that lie about: power-up drops, the quest's flip-flops, the hidden urns (`ducks` in the maps and the sim) and the four signs painted on the walls.

const DROPS := {"coins": "chips", "candy": "pickup_gum"}
var ctx: Ctx
var props: PropsView
var _live: Dictionary = {}                # id -> {node, drop, kind, pos, until}
var _ducks: Dictionary = {}
var _signs: Array[Array] = []

func setup(c: Ctx, p: PropsView) -> void:
	ctx = c
	props = p
	for d: Dictionary in ctx.grid.quest.get("ducks", []):
		var n: Node3D = p.model("urn") # Sam did not want rubber ducks hanging about. Stands on something: dy in the map is 0.26 over it
		n.scale = Vector3.ONE * 0.55
		n.position = d["pos"] - Vector3(0, 0.26, 0)
		n.rotation.y = WorldShell.hash01(hash(str(d["id"]))) * TAU
		add_child(n)
		_ducks[str(d["id"])] = n
	for k: Dictionary in ctx.grid.quest.get("clues", []):
		var set_of: Array = []
		for s: String in Data.t("quest").get("symbols", []):
			var one: Node3D = p.model("dial_" + s)
			one.scale = Vector3.ONE * 1.9
			one.position = k["pos"] - Vector3(0, 0.75, 0) + k["dir"] * 0.02
			one.rotation.y = atan2(k["dir"].x, k["dir"].z)
			one.visible = false
			add_child(one)
			set_of.append(one)
		_signs.append([int(k.get("id", 0)), set_of])
	ctx.on("g", _state)

func _state(_e: Dictionary = {}) -> void:
	var seen: Dictionary = {}
	for r: Dictionary in ctx.G.get("drops", []):
		_want("d%s" % r["id"], str(r["kind"]), r["pos"], float(r.get("t", 26.0)), seen, r)
	for r: Dictionary in ctx.G.get("runes", []):
		_want("r%s" % r["id"], "flipflop", r["pos"], INF, seen)
	for id: String in _live.keys():
		if not seen.has(id):
			(_live[id]["node"] as Node3D).queue_free()
			if _live[id].get("tag"):
				(_live[id]["tag"] as Node3D).queue_free()
			_live.erase(id)
	for id: String in _ducks:
		_ducks[id].visible = not (ctx.G.get("ducks", []) as Array).has(id)
	var clues: Array = (ctx.G.get("quest", {}) as Dictionary).get("clues", [])
	for s: Array in _signs:
		for k: int in s[1].size():
			s[1][k].visible = bool(ctx.G.get("power", false)) and s[0] < clues.size() and int(clues[s[0]]) == k

func _want(id: String, kind: String, at: Vector3, left: float, seen: Dictionary, r: Dictionary = {}) -> void:
	seen[id] = true
	if not _live.has(id):
		var name: String = kind if kind == "flipflop" else str(DROPS.get(kind, "pickup_" + kind))
		var n: Node3D = props.gun_model(str(r["w"]), 1.1, r) if kind == "gun" else props.model(name)
		add_child(n)
		_live[id] = {"node": n, "drop": n.find_child("drop", true, false), "kind": kind, "born": ctx.time}
		if kind == "flipflop":
			n.scale = Vector3.ONE * 1.25
		if kind == "points": # a small handful or a big one
			_live[id]["size"] = 0.55 + 0.45 * clampf(sqrt(float(r.get("n", 50)) / 250.0), 0.0, 1.0)
		if kind == "gun":
			_live[id]["tag"] = _gun_tag(r)
		if float(r.get("air", 0.0)) > 0.0:
			_live[id].merge({"from": r["from"], "fly": float(r["fly"]), "down": ctx.time + float(r["air"])})
	_live[id]["pos"] = at
	_live[id]["until"] = ctx.time + left + float(r.get("air", 0.0))

## Its name, and its tier in the colour of that, always upright over it. Somebody else's gift stays without one: it is not on offer.
func _gun_tag(r: Dictionary) -> Label3D:
	if int(r.get("for", ctx.my_id)) != ctx.my_id:
		return null
	var tier: Dictionary = Guns.tier_row(clampi(int(r.get("tier", 0)), 0, E.TIERS.size() - 1))
	var title: String = Guns.def(r.w).pap_name if r.get("pap", false) else Rules.weapon_name(str(r.w), Data.tables)
	var l: Label3D = WorldText.label(title, 0.26, Color.WHITE, true, 14.0)
	var under: Label3D = WorldText.label(str(tier.get("name", "")), 0.19, Color(str(tier.get("color", "#ffffff"))).lerp(Color.WHITE, 0.15), true, 14.0)
	under.position.y = -0.24
	l.add_child(under)
	add_child(l)
	return l

func tick(_dt: float) -> void:
	var t: float = ctx.time
	for id: String in _live:
		var r: Dictionary = _live[id]
		var n: Node3D = r["node"]
		var s: float = t + float(hash(id) % 50) * 0.13
		var grow: float = clampf((t - float(r["born"])) * 4.0, 0.05, 1.0)
		var left: float = float(r["until"]) - t
		n.visible = left > 5.0 or fmod(t, 0.32) < 0.2          # about to go: blinks slower than three a second
		if r["kind"] == "flipflop":
			n.position = r["pos"] + Vector3(0, sin(s * 2.4) * 0.06, 0)
			n.rotation.y = s * 1.5
		else:
			n.position = r["pos"] + Vector3(0, 0.7 + sin(s * 2.6) * 0.08, 0)
			n.rotation.y = s * 1.75
			n.scale = Vector3.ONE * grow * 0.8 * float(r.get("size", 1.0))
			if r.has("down"):
				_fly(r, n, t)
			if r.get("tag"):
				(r["tag"] as Label3D).position = n.position + Vector3(0, 0.75, 0)
				(r["tag"] as Label3D).visible = n.visible and not r.has("down")

## Thrown through the air: up in a bow, over and over, and a clink where it lands.
func _fly(r: Dictionary, n: Node3D, t: float) -> void:
	var k: float = 1.0 - (float(r["down"]) - t) / float(r["fly"])
	if k >= 1.0:
		r.erase("down")
		n.rotation.x = 0.0
		ctx.sound("nade_bounce", {"pos": r["pos"], "vol": 0.6})
		return
	n.position = (r["from"] as Vector3).lerp(r["pos"] + Vector3(0, 0.7, 0), k) + Vector3(0, 4.0 * k * (1.0 - k) * 1.3, 0)
	n.rotation = Vector3(t * 9.0, t * 5.0, 0) * (1.0 - k)
