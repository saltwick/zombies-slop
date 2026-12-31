class_name PropsView
extends Node3D
## The things you press F on: models from data/assets.json "props", price tags, a glow when you can afford the one you look at,
## and their states straight from ctx.G. No model = a coloured block with its name, and one warning.

const REACH := 46.0                       # models beyond this are not drawn
const TAG_REACH := 18.0
## kind -> prop name. %s takes the field behind the bar.
const MODELS := {"wallbuy": "wallbuy", "grenades": "wallbuy", "perk": "perk_%s|perk", "altar": "altar_%s|school", "tutor": "tutor", "bench": "bench", "machine": "machine", "pap": "machine", "power": "power",
	"portal": "portal", "exit": "exit", "goose": "goose_stand", "shrine": "shrine", "dial": "dial", "chair": "chair", "toilet": "toilet", "case": "case_stash", "banana": "banana", "bar": "bar_wheel", "slots": "slots", "surge": "surge_%s|surge", "pump": "pump_%s|pump"}
const NEEDS_POWER: Array[String] = ["perk", "machine", "pap", "bench", "portal"]

var ctx: Ctx
var g: MapGrid
var mats: WorldMats
var rows: Array[Dictionary] = []          # {it, node, parts: {name: Node3D}, base: {name: Transform3D}, meshes, tag, kind, x: per kind scratch}
var by_id: Dictionary = {}
var _views: Dictionary = {}               # each view keeps its row, so the row must never own the view
var boxes: Dictionary = {}                # spot id -> row of the claw machine standing there
var power: float = 0.0                    # eases to 1 with the lights
var _hinted: Dictionary = {}
var _hint: float = 0.0
var _busy: Dictionary = {}                # machine id -> seconds left of the wash
var _from: int = -1
var _sight: RoomSight
var _near: Array[Dictionary] = []
var _scan_at := Vector3.INF
var _box_ids: Array[String] = []

func setup(c: Ctx, m: WorldMats) -> void:
	ctx = c
	g = c.grid
	mats = m
	for it: Dictionary in g.items.values():
		_place(it)
	for id: String in Data.t("weapons"):
		if float(Data.row("weapons", id).get("box", 0.0)) > 0.0:
			_box_ids.append(id)
	ctx.on("g", _state)
	ctx.on("machine", _on_machine)
	ctx.on("pap", _on_machine)

## Name of the model for an item.
static func model_of(it: Dictionary) -> String:
	var m: String = MODELS.get(it["kind"], str(it["kind"]))
	if m.contains("|"):
		var cut: PackedStringArray = m.split("|")
		return cut[0] % str(it.get(cut[1], ""))
	return m

## The painted footprint and the machine that covers it need the same centre.
static func position_of(it: Dictionary) -> Vector3:
	var kind: String = it["kind"]
	var f: Vector3 = it["facing"]
	var pos: Vector3 = it["pos"]
	if kind in ["wallbuy", "grenades"]:
		pos.y += 1.0
		if not it.has("at"):
			pos -= f * 0.22
	elif kind == "dial" and not it.has("at"):
		pos -= f * 0.4
	elif not it.has("at"):
		pos -= f * (0.1 if kind in ["portal", "exit", "shrine"] else -0.12)
	if kind == "bar": # the turntable stands on the counter, the item in front of it
		pos += Vector3.UP * float(it.get("top", 1.2)) - f * float(it.get("back", 0.55))
	return pos

func _place(it: Dictionary) -> void:
	var kind: String = it["kind"]
	var node: Node3D = Node3D.new() if kind == "box" else model(model_of(it), kind)
	node.name = str(it["id"]).validate_node_name()
	node.position = position_of(it)
	node.rotation.y = it["yaw"]
	if kind in ["wallbuy", "grenades"]:
		var side := Vector3(it.facing.z, 0, -it.facing.x)
		var cell := g.node_at(it.pos + it.facing * 0.5)
		for hand: int in [-1, 1]:
			var d := WorldShell.DIRS.find(Vector2i(roundi(side.x * hand), roundi(side.z * hand)))
			if ctx.world.shell.wall_at.has(Vector2i(cell, d)):
				node.position -= side * hand * 0.42
	add_child(node)
	var row: Dictionary = _row(it, node)
	rows.append(row)
	by_id[str(it["id"])] = row
	match kind:
		"grenades":
			var count: int = int(Data.row("combat", "grenade").max)
			for i: int in count:
				var mesh: Node3D = (load(Data.t("assets").arms.proj_grenade) as PackedScene).instantiate()
				mats.adopt(mesh)
				var frag: Node3D = _centered(mesh, 0.65)
				frag.position = Vector3((i - (count - 1) * 0.5) * 1.48 / count, 0.62, 0.2)
				node.add_child(frag)
			_tag(row, Data.text("grenade_peg"), float(Data.row("combat", "grenade").cost), Vector3(0, 1.36, 0.12))
		"wallbuy":
			_wall_gun(row, str(it["weapon"]))
			_tag(row, Rules.weapon_name(str(it["weapon"]), Data.tables), float(it.get("cost", 0)), Vector3(0, 1.36, 0.12))
		"perk":
			var p: Dictionary = Data.row("perks", str(it.get("perk", "")))
			_tag(row, str(p.get("name", it.get("perk", ""))), float(p.get("cost", 0)), Vector3(0, 2.05, 0.71), Color(str(p.get("color", "#ffe7b8"))))
		"altar":
			var s: Dictionary = Data.row("schools", str(it.get("school", "")))
			_tag(row, str(s.get("name", it.get("school", ""))), float(Data.row("spells", str((s.get("spells", [""]) as Array)[0])).get("cost", 0)), Vector3(0, 2.62, 0.3), Color(str(s.get("color", "#ffe7b8"))))
		"case":
			_views[it["id"]] = CaseView.new(self, row)
		"goose":
			_goose(row)
		"dial":
			_dial(row)
		"bar":
			_views[it["id"]] = BarView.new(self, row)
		"slots":
			_views[it["id"]] = SlotsView.new(self, row)
		"surge", "pump":
			_views[it["id"]] = MachineView.new(self, row)

func _row(it: Dictionary, node: Node3D) -> Dictionary:
	var row := {"it": it, "kind": it["kind"], "room": g.room_ids.find(str(it.get("room", ""))), "node": node, "parts": {}, "base": {}, "meshes": [], "x": {}}
	for n: Node in node.find_children("*", "Node3D", true, false):
		row["parts"][str(n.name)] = n
		row["base"][str(n.name)] = (n as Node3D).transform
		if n is MeshInstance3D:
			row["meshes"].append(n)
	return row

## A model from data/assets.json in the world's own materials.
func model(name: String, fallback: String = "") -> Node3D:
	var path: String = str((Data.t("assets").get("props", {}) as Dictionary).get(name, ""))
	var out: Node3D = null
	if path != "" and ResourceLoader.exists(path):
		out = (load(path) as PackedScene).instantiate()
	else:
		push_warning("no model for " + name)
		out = Node3D.new()
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.8, 1.4, 0.6)
		mi.mesh = box
		mi.position.y = 0.7
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color.from_hsv(float(hash(fallback) % 100) / 100.0, 0.5, 0.8)
		mi.material_override = sm
		out.add_child(mi)
	mats.adopt(out)
	for n: Node in out.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).visibility_range_end = REACH
	return out

func _tag(row: Dictionary, title: String, cost: float, at: Vector3, color: Color = Color("#ffe7b8")) -> void:
	var node: Node3D = row["node"]
	var name_l := WorldText.label(title, 0.27, color.lerp(Color.WHITE, 0.35), false, TAG_REACH)
	name_l.position = at
	node.add_child(name_l)
	row["x"]["name"] = name_l
	if cost > 0.0:
		var price := WorldText.label(str(Rules.price(cost, ctx.G)), 0.21, Color("#fff6dc"), false, TAG_REACH)
		price.position = at - Vector3(0, 0.25, 0)
		node.add_child(price)
		row["x"]["price"] = [price, cost]

func _wall_gun(row: Dictionary, id: String) -> void:
	var gun: Node3D = gun_model(id, 1.15)
	gun.position = Vector3(0, 0.62, 0.2)
	gun.rotation = Vector3(0, PI * 0.5, 0)
	(row["node"] as Node3D).add_child(gun)
	row["x"]["gun"] = gun

## A gun `long` metres in size, centred on its own middle, barrel along -z.
func gun_model(id: String, long: float, inst: Dictionary = {}) -> Node3D:
	return _centered(GunModels.make(id, inst), long)

func _centered(gun: Node3D, long: float) -> Node3D:
	var holder := Node3D.new()
	holder.add_child(gun)
	var box := AABB()
	for n: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var up: Node = n
		while up != holder:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		var b: AABB = at * n.mesh.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
		n.visibility_range_end = REACH * 0.7
	var k: float = minf(long / maxf(box.size.z, 0.01), long * 0.62 / maxf(box.size.y, 0.01))
	gun.scale *= k
	gun.position = (gun.position - box.get_center()) * k
	return holder

func _goose(row: Dictionary) -> void:
	var goose: CharRig = CharRig.make(["goose"], ctx.world, 1.0)
	goose.play("idle", 0.0)
	goose.advance(0.0)
	goose.position.y = 0.92
	(row["node"] as Node3D).add_child(goose)
	row["parts"]["goose"] = goose
	row["base"]["goose"] = goose.transform

## The four dials show a sign each. The signs are models too, one is visible at a time.
func _dial(row: Dictionary) -> void:
	var plate: Node3D = row["parts"].get("dial", row["node"])
	var signs: Array[Node3D] = []
	for s: String in Data.t("quest").get("symbols", []):
		var one: Node3D = model("dial_" + s)
		one.position = plate.transform.affine_inverse() * Vector3(0, 0.794 - 0.39 * 1.3, 0.24) # in the middle: the sign is all that counts
		one.scale = Vector3(1.3, 1.3, 1.0)
		one.visible = false
		plate.add_child(one)
		signs.append(one)
	row["x"]["signs"] = signs
	var number: Label3D = WorldText.label(str(int(row["it"].get("dial", 0)) + 1), 0.34, Color("#ffe7b8"), false, 20.0) # the task names them by it
	number.position = Vector3(0, 1.84, 0.22)
	(row["node"] as Node3D).add_child(number)

# ---- state

func _state(_e: Dictionary = {}) -> void:
	for row: Dictionary in rows:
		if row["x"].has("price"):
			row["x"]["price"][0].text = str(Rules.price(row["x"]["price"][1], ctx.G))
	_boxes()
	var dials: Array = (ctx.G.get("quest", {}) as Dictionary).get("dials", [])
	for row: Dictionary in rows:
		if row["kind"] == "dial":
			var i: int = int(row["it"].get("dial", 0))
			var signs: Array = row["x"]["signs"]
			for k: int in signs.size():
				signs[k].visible = i < dials.size() and int(dials[i]) == k

func _on_machine(_e: Dictionary) -> void:
	for row: Dictionary in rows:
		if row["kind"] in ["machine", "pap"]:
			_busy[str(row["it"]["id"])] = 2.6

## One claw machine per active spot: G.box plus the fire sale ones.
func _boxes() -> void:
	ctx.grid.show_boxes(ctx.G)
	var live: Dictionary = {}
	var main: Dictionary = ctx.G.get("box", {})
	if str(main.get("at", "")) != "":
		live[str(main["at"])] = main
	for id: String in ctx.G.get("sale", {}):
		live[id] = ctx.G["sale"][id]
	for id: String in live:
		if not boxes.has(id) and by_id.has(id):
			var spot: Dictionary = by_id[id]
			var node: Node3D = model("box")
			node.transform = (spot["node"] as Node3D).transform
			add_child(node)
			var row: Dictionary = _row(spot["it"], node)
			row["kind"] = "claw"
			row["x"] = {"born": 0.0, "gun": null, "gun_id": "", "roll": 0.0, "state": "", "beam": _beam(node)}
			boxes[id] = row
			node.visible = _sight == null or _sight.sees(_from, row["room"])
	for id: String in boxes.keys():
		if not live.has(id):
			(boxes[id]["node"] as Node3D).queue_free()
			boxes.erase(id)
		else:
			boxes[id]["b"] = live[id]

## A thin column of light over the claw machine, so it can be found across the map.
func _beam(node: Node3D) -> MeshInstance3D:
	var bin := MeshBin.new()
	bin.cone(Vector3(0, 13.0, 0), 11.0, 0.5, 0.34, Color("#ffd45e"), 0.34, 1.0)
	bin.halo(Vector3(0, 2.5, 0.1), 1.5, Color("#ffd45e"), 0.5, 1.0, Vector3.BACK)
	bin.glow.set_material(mats.glow)
	var mi := MeshInstance3D.new()
	mi.mesh = bin.glow.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2, 0, -2), Vector3(4, 14, 4))
	node.add_child(mi)
	return mi

func show_rooms(sight: RoomSight, from: int) -> void:
	_from = from
	_scan_at = Vector3.INF
	_sight = sight
	for row: Dictionary in rows + boxes.values():
		(row["node"] as Node3D).visible = sight.sees(from, row["room"])

# ---- every frame

func tick(dt: float, grid_power: float) -> void:
	var t: float = ctx.time
	var on: bool = grid_power > 0.5
	var eye: Vector3 = ctx.camera.global_position if ctx.camera else Vector3.ZERO
	if absf(power - grid_power) > 0.001:
		power = grid_power
		for row: Dictionary in rows:
			if NEEDS_POWER.has(row["kind"]) and str(row["it"].get("perk", "")) != "revive":
				for m: MeshInstance3D in row["meshes"]:
					m.set_instance_shader_parameter("alive", lerpf(0.22, 1.0, power))
	if eye.distance_squared_to(_scan_at) >= 1.0:
		_scan_at = eye
		_near.clear()
		for row: Dictionary in rows:
			var model: Node3D = row.node
			if model.visible and model.position.distance_squared_to(eye) < 961.0:
				_near.append(row)
	for row: Dictionary in _near:
		_animate(row, t, dt, on)
	for id: String in boxes:
		_claw(boxes[id], t, dt)
	_target(dt)

func _part(row: Dictionary, name: String) -> Node3D:
	return row["parts"].get(name)

## Offset from where the part stands in the model.
func _move(row: Dictionary, name: String, by: Vector3, rot: Basis = Basis.IDENTITY) -> void:
	var n: Node3D = _part(row, name)
	if n:
		var b: Transform3D = row["base"][name]
		n.transform = Transform3D(b.basis * rot, b.origin + by)

func _animate(row: Dictionary, t: float, dt: float, on: bool) -> void:
	var s: float = t + float(hash(row["it"]["id"]) % 100) * 0.1
	match row["kind"]:
		"perk":
			if on or str(row["it"].get("perk", "")) == "revive":
				_move(row, "topper", Vector3(0, absf(sin(s * 2.4)) * 0.05, 0), Basis(Vector3.BACK, sin(s * 2.4) * 0.07))
				_move(row, "tap", Vector3.ZERO, Basis(Vector3.BACK, maxf(0.0, sin(s * 1.3) - 0.8) * 1.6))
		"power":
			var lever: float = row["x"].get("lever", 0.0)
			lever = move_toward(lever, 1.0 if bool(ctx.G.get("power", false)) else 0.0, dt * 3.2)
			row["x"]["lever"] = lever
			_move(row, "lever", Vector3.ZERO, Basis(Vector3.RIGHT, lerpf(0.0, 1.9, smoothstep(0.0, 1.0, lever))))
			var run: float = 9.0 if on else 0.0
			row["x"]["spin"] = float(row["x"].get("spin", 0.0)) + dt * run
			_move(row, "wheel", Vector3.ZERO, Basis(Vector3.BACK, row["x"]["spin"]))
			_move(row, "hamster", Vector3(0, absf(sin(t * 16.0)) * 0.03 if on else sin(t * 1.4) * 0.006, 0), Basis(Vector3.BACK, sin(t * 16.0) * 0.12 if on else 0.0))
		"machine", "pap":
			var id: String = str(row["it"]["id"])
			var busy: float = maxf(0.0, float(_busy.get(id, 0.0)) - dt)
			_busy[id] = busy
			var spin: float = float(row["x"].get("spin", 0.0)) + dt * (14.0 if busy > 0.0 else (1.6 if on else 0.0))
			row["x"]["spin"] = spin
			_move(row, "brushL", Vector3.ZERO, Basis(Vector3.UP, spin))
			_move(row, "brushR", Vector3.ZERO, Basis(Vector3.UP, -spin))
			_move(row, "tray", Vector3(0, 0, sin(clampf(busy / 2.6, 0.0, 1.0) * PI) * -0.55))
			_move(row, "bell", Vector3.ZERO, Basis(Vector3.BACK, sin(t * 30.0) * 0.4 if busy > 0.0 and busy < 0.5 else 0.0))
			var foam: Node3D = _part(row, "foam")
			if foam:
				foam.visible = on
				_move(row, "foam", Vector3(0, sin(s * 2.0) * 0.02, 0), Basis.from_scale(Vector3.ONE * (1.0 + (0.35 if busy > 0.0 else 0.05) * absf(sin(t * 5.0)))))
		"portal", "exit":
			_move(row, "whirl", Vector3.ZERO, Basis(Vector3.BACK, -s * (2.6 if on or row["kind"] == "exit" else 0.25)))
		"goose":
			(row["parts"]["goose"] as CharRig).advance(dt)
			_move(row, "goose", Vector3.ZERO, Basis(Vector3.UP, sin(s * 0.7) * 0.4))
		"shrine":
			var q: Dictionary = ctx.G.get("quest", {})
			var full: float = float(q.get("souls", 0)) / maxf(float(q.get("soulsNeed", 25)), 1.0) if int(q.get("step", 0)) == 2 else (1.0 if int(q.get("step", 0)) > 2 else float(q.get("placed", 0)) / maxf(float(q.get("need", 5)), 1.0))
			row["x"]["full"] = lerpf(float(row["x"].get("full", 0.0)), full, minf(1.0, dt * 4.0))
			_move(row, "gauge", Vector3.ZERO, Basis(Vector3.BACK, -2.2 * row["x"]["full"] + sin(t * 9.0) * 0.02))
		"altar", "tutor":
			var up: float = sin(s * 1.6) * 0.05
			_move(row, "flame", Vector3(0, up * 0.4, 0), Basis.from_scale(Vector3(1.0 + sin(s * 11.0) * 0.06, 1.0 + sin(s * 8.0) * 0.12, 1.0)))
			_move(row, "mic", Vector3(0, up, 0))
			_move(row, "spark", Vector3.ZERO, Basis(Vector3.UP, floorf(s * 9.0) * 1.3) * Basis.from_scale(Vector3.ONE * (1.0 if sin(s * 23.0) > -0.6 else 0.5)))
			_move(row, "handL", Vector3(0, up, 0), Basis(Vector3.BACK, sin(s * 3.0) * 0.12))
			_move(row, "handR", Vector3(0, -up, 0), Basis(Vector3.BACK, -sin(s * 3.0) * 0.12))
			_move(row, "handleL", Vector3.ZERO, Basis(Vector3.RIGHT, maxf(0.0, sin(s * 0.9)) * 0.3))
			_move(row, "lid", Vector3(0, maxf(0.0, up), 0), Basis(Vector3.BACK, sin(s * 6.0) * 0.03))
			_move(row, "pointer", Vector3.ZERO, Basis(Vector3.BACK, sin(s * 1.1) * 0.25))
		"bar", "slots", "case", "surge", "pump":
			_views[row["it"]["id"]].tick(t, dt)
		"banana":
			var gone: bool = (ctx.G.get("bananas_taken", {}) as Dictionary).has(str(row["it"]["id"]))
			if gone != bool(row["x"].get("gone", false)): # somebody has it: an empty case with the lights out
				row["x"]["gone"] = gone
				_part(row, "banana").visible = not gone
				for m: MeshInstance3D in row["meshes"]:
					m.set_instance_shader_parameter("alive", 0.22 if gone else 1.0)
			_move(row, "banana", Vector3(0, sin(s * 2.0) * 0.04, 0), Basis(Vector3.UP, s))

func _claw(row: Dictionary, t: float, dt: float) -> void:
	var b: Dictionary = row.get("b", {})
	var x: Dictionary = row["x"]
	var node: Node3D = row["node"]
	var rest: Vector3 = (by_id[str(row["it"]["id"])]["node"] as Node3D).position
	x["born"] = minf(1.0, float(x["born"]) + dt * 2.0)
	var state: String = str(b.get("state", "idle"))
	if state != x["state"]:
		x["state"] = state
		x["since"] = 0.0
		if state == "idle" or state == "moving":
			_claw_gun(row, "", 0)
		elif state == "ready":
			_claw_gun(row, str(b.get("weapon", "")), int(b.get("tier", 0)))
	x["since"] = float(x.get("since", 0.0)) + dt
	var since: float = x["since"]
	node.scale = Vector3.ONE * (1.0 if x["born"] >= 1.0 else maxf(0.02, 1.0 + 0.25 * sin(float(x["born"]) * PI) - pow(1.0 - float(x["born"]), 2.0)))
	node.position = rest
	node.rotation.z = 0.0
	var claw := Vector3(sin(t * 0.8) * 0.12, 0, 0)
	var brow: float = 0.0
	match state:
		"roll":
			claw = Vector3(sin(t * 7.0) * 0.3, -absf(sin(t * 3.5)) * 0.34, 0)
			node.rotation.z = sin(t * 26.0) * 0.012
			brow = 0.25 * sin(t * 12.0)
			x["roll"] = float(x["roll"]) - dt
			if x["roll"] <= 0.0:
				x["roll"] = 0.08 + minf(since, 4.0) * 0.07
				var ids: Array = _box_ids
				if not ids.is_empty():
					_claw_gun(row, str(ids[int(t * 97.0) % ids.size()]), 0)
		"ready":
			claw = Vector3(0, lerpf(-0.34, 0.0, smoothstep(0.0, 0.7, since)), 0)
			brow = -0.25
		"moving":
			var hop: float = absf(sin(since * 9.0))
			node.position = rest + Vector3(0, hop * 0.28 + maxf(0.0, since - 3.2) * maxf(0.0, since - 3.2) * 9.0, 0)
			node.rotation.z = sin(since * 9.0) * 0.12
			_move(row, "legL", Vector3(0, -0.52, 0), Basis(Vector3.RIGHT, sin(since * 18.0) * 0.5))
			_move(row, "legR", Vector3(0, -0.52, 0), Basis(Vector3.RIGHT, -sin(since * 18.0) * 0.5))
			brow = 0.4
	if state != "moving":
		_move(row, "legL", Vector3.ZERO)
		_move(row, "legR", Vector3.ZERO)
	_move(row, "claw", claw)
	_move(row, "browL", Vector3.ZERO, Basis(Vector3.BACK, brow))
	_move(row, "browR", Vector3.ZERO, Basis(Vector3.BACK, -brow))
	var prize: Node3D = _part(row, "prize")
	if prize:
		prize.visible = x["gun"] == null
		_move(row, "prize", Vector3(0, sin(t * 1.3) * 0.02, 0), Basis(Vector3.UP, sin(t * 0.7) * 0.5))
	if x["gun"]:
		(x["gun"] as Node3D).position = Vector3(0, 1.3 + (sin(t * 2.0) * 0.03 if state == "ready" else 0.0), 0.12 + (smoothstep(0.3, 1.0, since) * 0.5 if state == "ready" else 0.0))
		(x["gun"] as Node3D).rotation.y = PI * 0.5 + (sin(t * 1.2) * 0.35 if state == "ready" else 0.0)

func _claw_gun(row: Dictionary, id: String, tier: int) -> void:
	var x: Dictionary = row["x"]
	if x["gun_id"] == id:
		return
	x["gun_id"] = id
	if x["gun"]:
		(x["gun"] as Node3D).queue_free()
		x["gun"] = null
	if id != "":
		x["gun"] = gun_model(id, 0.95 if row["x"]["state"] == "ready" else 0.75, {"tier": E.TIERS[clampi(tier, 0, E.TIERS.size() - 1)]})
		(row["node"] as Node3D).add_child(x["gun"])

## What F would use glows: gold when you can afford it, a dull red when not.
func _target(dt: float) -> void:
	var t: Dictionary = ctx.interact.target if ctx.interact else {}
	var id: String = str(t.get("id", ""))
	var row: Dictionary = boxes.get(id, by_id.get(id, {}))
	if row.get("node") != _hinted.get("node"):
		_set_hint(_hinted, Color(0, 0, 0, 0))
		_hinted = row
		_hint = 0.0
	if not row.is_empty():
		_hint = minf(1.0, _hint + dt * 6.0)
		var ok: bool = bool((t.get("prompt", {}) as Dictionary).get("ok", true))
		var c: Color = Color("#ffd98a") if ok else Color("#6a4a58")
		c.a = _hint * (0.6 if ok else 0.25)
		_set_hint(row, c)

func _set_hint(row: Dictionary, c: Color) -> void:
	for m: Variant in row.get("meshes", []):
		if is_instance_valid(m):
			(m as MeshInstance3D).set_instance_shader_parameter("hint", c)
