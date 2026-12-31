extends "res://tests/scenarios/env_tour.gd"
## Raw material for the explorer page (tools/explorer/build.py): --part=data (tables, maps, curves as JSON), top (every floor from above), rooms (pictures with their place), models (renders without background).
## godot --path . res://tests/env_view.tscn -- --view=explorer --part=top    ->  .shots/explorer/

const Resort := preload("res://tests/scenarios/resort_tour.gd")
const Calc := preload("res://ui/dev/dev_calc.gd")
const RESORT := "pool:%s,bridge:%s,lift:shut,slide:runs,chandelier:%s,cellar:%s,closed:%s"
## picks, name, eye, looks at
const CHANGES: Array[Array] = [
	[["flooded", "whole", "up", "dry", "none"], "pool_flooded", Vector3(43, 1.65, 36.5), Vector3(42, 2.0, 14)],
	[["frozen", "broken", "up", "dry", "none"], "pool_frozen_bridge_broken", Vector3(31, 5.65, 11), Vector3(55, 2.5, 15)],
	[["drained", "fallen", "up", "dry", "none"], "bridge_fallen", Vector3(43, 1.65, 34), Vector3(42, 2.5, 12)],
	[["drained", "whole", "crashed", "dry", "none"], "chandelier_crashed", Vector3(77, 5.65, 21), Vector3(66, 0.5, 9)],
	[["drained", "whole", "up", "flooded", "none"], "cellar_flooded", Vector3(55, -2.35, 39), Vector3(31, -3.0, 51)],
	[["drained", "whole", "up", "fire", "none"], "cellar_fire", Vector3(23, -2.35, 53), Vector3(7, -3.0, 41)],
]
const PER_M := 24.0

var _dir: String

func run(_c: Ctx) -> void:
	_dir = ProjectSettings.globalize_path("res://.shots/explorer/")
	DirAccess.make_dir_recursive_absolute(_dir)
	var app: Node = get_node_or_null("/root/App")
	if app and app.get("ui") and app.ui.has_method("hide"):
		app.ui.hide()
	await call("_part_" + Args.text("part", "data"))
	if _hold:
		_hold.free()
		await frames(2)

func _save(file: String, what: Variant) -> void:
	FileAccess.open(_dir + file, FileAccess.WRITE).store_string(JSON.stringify(what, "", false))
	print("[explorer] ", file)

func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]

# ---- data
func _part_data() -> void:
	var out: Dictionary = {"tables": {}, "strings": Data.strings}
	# Keep the source placeholders and nested copy after all runtime overrides.
	out["copy_tables"] = {}
	for t: String in Data.tables:
		if t not in ["sounds", "assets", "gun_anims", "knife_anims", "gun_feel", "spell_feel"]:
			out["copy_tables"][t] = Data.tables[t]
		if t not in ["sounds", "assets", "gun_anims", "knife_anims", "gun_feel", "renames", "spell_feel", "stats"]:
			out["tables"][t] = _filled(Data.tables[t])
	out["keys"] = {}
	for action: String in Controls.GROUPS["magic"] + ["interact"]:
		out["keys"][action] = str(Controls.DEFAULTS[action][0]).get_slice(":", 1)
	out["guns"] = {}
	for id: String in Data.t("weapons"):
		var rows: Array = []
		for t: int in range(Guns.native_tier(id), E.TIERS.size()):
			for packed: bool in [false, true]:
				var w: Dictionary = Guns.fresh(id, t)
				w["pap"] = packed
				w["mods"] = []
				w["sig"] = false
				var c: Dictionary = Calc.weapon(w, [] as Array[String])
				var row: Dictionary = {"tier": t, "packed": packed}
				for k: String in ["body", "head", "burst_dps", "sustained_dps", "mag", "reserve", "reload", "rpm"]:
					row[k] = snappedf(float(c.get(k, 0.0)), 0.01)
				rows.append(row)
		out["guns"][id] = rows
	out["curves"] = {}
	for p: Dictionary in Difficulty.presets():
		var d: Difficulty = Difficulty.make(p["id"])
		var c: Dictionary = {"name": p["name"], "desc": p.get("desc", "")}
		for n: String in ["zombie_hp", "zombie_dmg", "count", "alive_cap", "runner_share", "brutes", "boss_hp"]:
			c[n] = {}
			for players: int in [1, 2, 4, 8]:
				c[n][str(players)] = Array(d.curve(n, players)).slice(0, 40).map(func(v: float) -> float: return snappedf(v, 0.01))
		out["curves"][p["id"]] = c
	out["maps"] = {}
	out["copy_tables"]["maps"] = {}
	out["copy_tables"]["signs"] = Data.read_json("res://world/view/rooms.json")
	for id: String in ["resort", "classic", "big"]:
		out["maps"][id] = _map(id)
		out["copy_tables"]["maps"][id] = Data.map(id)
	_save("data.json", out)

func _filled(v: Variant) -> Variant:
	if v is Array:
		return (v as Array).map(_filled)
	if not v is Dictionary:
		return v
	var out: Dictionary = {}
	for k: Variant in v:
		out[k] = _filled(v[k])
		if k is String and k in ["desc", "base", "twist"] and v[k] is String and (v[k] as String).contains("{"):
			out[k] = UiData.fill(v, k)
	return out

func _level(id: String, h: float) -> int:
	return clampi(roundi(h / 4.0), -1, 2) if id == "resort" else 0

func _map(id: String) -> Dictionary:
	var src: Dictionary = Data.map(id)
	var g: MapGrid = MapGrid.compile(src)
	var rooms: Dictionary = {}
	for r: String in g.rooms:
		var row: Dictionary = g.rooms[r]
		rooms[r] = {"name": row.get("name", r), "h": row.get("h", 0.0), "level": _level(id, float(row.get("h", 0.0))), "zone": row.get("zone", ""), "apart": row.get("apart", false), "passage": row.get("passage", false), "rects": row.get("rects", [])}
	var items: Array = []
	for it: Dictionary in g.items.values():
		var room: String = str(it.get("room", g.room_at(it["stand"])))
		var row: Dictionary = {"id": it["id"], "kind": it["kind"], "pos": _v(it["pos"]), "room": room, "level": rooms.get(room, {}).get("level", 0)}
		for k: String in ["weapon", "perk", "school", "crate", "cost", "pump", "surge", "feed"]:
			if it.has(k):
				row[k] = it[k]
		items.append(row)
	# Rides have no use prompt, so the grid keeps them apart from the stations.
	for ride: Dictionary in src.get("springboards", []):
		var room: String = ride["room"]
		var pos := [ride["x0"] + ride["x1"] + 1, rooms[room]["h"], ride["z0"] + ride["z1"] + 1]
		items.append({"id": ride["id"], "kind": "ride", "pos": pos, "room": room, "level": rooms[room]["level"]})
	for ride: Dictionary in src.get("currents", []):
		var point: Array = ride["path"][0]
		var pos := Vector3(point[0], 0, point[1])
		var room := g.room_at(pos)
		items.append({"id": ride["id"], "kind": "ride", "pos": _v(pos), "room": room, "level": rooms[room]["level"], "speed": ride["speed"]})
	for ride: Dictionary in src.get("slides", []):
		var point: Array = ride["from"]
		var room := g.room_at(Vector3(point[0], point[1], point[2]))
		items.append({"id": ride["id"], "kind": "ride", "pos": point, "room": room, "level": rooms[room]["level"]})
	var doors: Array = []
	for d: Dictionary in g.doors.values():
		doors.append({"id": d["id"], "label": d.get("label", ""), "cost": d.get("cost", 0), "a": d.get("a", ""), "b": d.get("b", ""), "pos": _v(d["pos"]), "level": _level(id, (d["pos"] as Vector3).y)})
	return {"cast": src["cast"], "name": src.get("name", id), "desc": Ui.tr_or("map_%s_desc" % id, ""), "size": src["size"], "rooms": rooms, "items": items, "doors": doors, "windows": g.windows.values().map(func(w: Dictionary) -> Dictionary: return {"pos": _v(w["face"]), "level": _level(id, (w["into"] as Vector3).y)}),
		"start": g.spawns["players"].map(_v), "variants": src.get("variants", []).map(func(v: Dictionary) -> Dictionary: return {"id": v["id"], "name": v.get("name", ""), "options": v["options"].map(func(o: Dictionary) -> Dictionary: return {"id": o["id"], "say": o.get("say", "")})}),
		"schools": src.get("schools", {}), "start_boxes": src.get("start_boxes", []), "hints": src.get("hints", {})}

# ---- from above
func _part_top() -> void:
	for id: String in Args.text("maps", "resort,classic,big").split(","):
		_open(id, (RESORT % ["drained", "whole", "up", "dry", "none"]) if id == "resort" else "")
		await wait(0.5)
		ctx.G["power"] = true
		for d: String in ctx.G["doors"]:
			ctx.G["doors"][d] = false
		ctx.emit("g", ctx.G)
		world.lights.set_power(true, true)
		world.mats.set_power(1.0)
		await wait(0.6)
		var deep: int = 0
		for r: Dictionary in ctx.grid.rooms.values():
			if not r.get("apart", false):
				for q: Array in r["rects"]:
					deep = maxi(deep, int(q[3]) + 2)
		var size_m := Vector2(ctx.grid.width * 2.0, deep * 2.0)
		var view := SubViewport.new()
		view.world_3d = get_viewport().world_3d
		view.size = Vector2i(size_m * PER_M)
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(view)
		var cam := Camera3D.new()
		view.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.size = size_m.y
		cam.rotation.x = -PI * 0.5
		var env: Environment = (world.env as Environment).duplicate()
		env.fog_enabled = false
		env.volumetric_fog_enabled = false
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#120f26")
		env.ssao_enabled = true
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.9, 0.88, 1.0)
		env.ambient_light_energy = Args.num("ambient", 0.8)
		cam.environment = env
		cam.current = true
		world.set_process(false)
		for l: Array in ([[-1, -0.42, 5.0], [0, 3.58, 6.0], [1, 7.5, 13.0], [2, 13.2, 18.0]] if id == "resort" else [[0, Args.num("cut", 3.7), 8.0]]):
			cam.position = Vector3(size_m.x * 0.5, l[1], size_m.y * 0.5)
			cam.near = 0.02
			cam.far = l[2]
			_show_all(_hold)
			world.lights.tick(9.0, Vector3(size_m.x * 0.5, l[1] - 2.0, size_m.y * 0.5))
			_show_all(_hold)
			await frames(12)
			await RenderingServer.frame_post_draw
			var img: Image = view.get_texture().get_image()
			img.save_png(_dir + "top_%s_%d.png" % [id, l[0]])
			print("[explorer] top %s %d %s" % [id, l[0], img.get_size()])
		view.queue_free()
		await frames(2)

func _show_all(n: Node) -> void:
	for m: Node in n.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).visibility_range_end = 0.0
	for c: MeshInstance3D in world._chunks:
		c.visible = true

# ---- rooms
func _light_up() -> void:
	ctx.G["power"] = true
	ctx.emit("g", ctx.G)
	world.lights.set_power(true, true)
	world.mats.set_power(1.0)

func _part_rooms() -> void:
	var list: Array = []
	_open("resort", RESORT % ["drained", "whole", "up", "dry", "none"])
	await wait(0.5)
	_light_up()
	await wait(0.6)
	for v: Array in Resort.VIEWS:
		await _look("resort", v[0], v[1], v[2], list)
		if Args.has("resume") and FileAccess.file_exists(_dir + "dark_" + str(v[0]) + ".png"):
			list.back()["dark"] = true
		elif v[0] in ["02_lobby_to_mezzanine", "04_hall_from_the_door", "13_arcade", "16_pump_room", "23_rooftop_bar", "17_ballroom"]:
			var before := WorldLook.values()
			WorldLook.choose(1.0, false)
			await wait(0.45)
			await shot("dark_" + str(v[0]))
			list.back()["dark"] = true
			WorldLook.apply(before, false)
			await wait(0.45)
	for id: String in ["classic", "big"]:
		_open(id, "")
		await wait(0.5)
		_light_up()
		await wait(0.6)
		for room: String in ctx.grid.rooms:
			var n: int = 0
			for s: Array in _stops(room):
				await _look(id, "%s_%d" % [room, n], s[0], s[1], list)
				n += 1
	for c: Array in CHANGES:
		_open("resort", RESORT % c[0])
		await wait(0.5)
		_light_up()
		await wait(0.6)
		await _look("resort", "change_" + c[1], c[2], c[3], list)
	_save("rooms.json", list)

func _look(id: String, file: String, from: Vector3, to: Vector3, list: Array) -> void:
	_cam.look_at_from_position(from, to)
	ctx.camera.global_transform = _cam.global_transform
	var room: String = ctx.grid.room_at(from - Vector3(0, 0.8, 0))
	if not Args.has("resume") or not FileAccess.file_exists(_dir + "room_%s_%s.png" % [id, file]):
		world._enter(room, true)
		await frames(4)
		world.lights.tick(9.0, _cam.global_position)
		world.lights.tick(9.0, _cam.global_position)
		await frames(6)
		await shot("room_%s_%s" % [id, file])
	list.append({"map": id, "file": file, "room": room, "eye": _v(from), "at": _v(to), "level": _level(id, float((ctx.grid.rooms.get(room, {}) as Dictionary).get("h", 0.0)))})

# ---- models
# The raw mesh wears all its hats at once. Pick one valid outfit, as in the character viewer.
func _dress(node: Node3D, shader: Shader, outfit: Dictionary) -> void:
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i: int in mesh.mesh.get_surface_count():
			var src: BaseMaterial3D = mesh.mesh.surface_get_material(i)
			var mat := ShaderMaterial.new()
			mat.shader = shader
			mat.set_shader_parameter("atlas", src.albedo_texture)
			if src.emission_texture:
				mat.set_shader_parameter("glow", src.emission_texture)
			else:
				mat.set_shader_parameter("glow_power", 0.0)
			mat.set_shader_parameter("mask", int(outfit["mask"]))
			for k: String in ["a", "b", "skin"]:
				if outfit.has(k):
					mat.set_shader_parameter("tint_" + k, Color(outfit[k] as String))
			mesh.set_surface_override_material(i, mat)

func _part_models() -> void:
	var chars := Data.read_json("res://assets/models/chars/chars.json")
	var shader := Shader.new()
	shader.code = FileAccess.get_file_as_string("res://tools/blender/chars_view/char.gdshader")
	var todo: Array = []
	for id: String in Data.t("weapons"):
		for packed: bool in [false, true]:
			var w: Dictionary = Guns.fresh(id)
			w["pap"] = packed
			todo.append(["gun_%s%s" % [id, "_up" if packed else ""], func() -> Node3D: return GunModels.make(id, w), "side"])
	for id: String in ["pistol", "ak"]:
		for t: int in E.TIERS.size():
			if t >= Guns.native_tier(id):
				todo.append(["tier_%s_%d" % [id, t], func() -> Node3D: return GunModels.make(id, Guns.fresh(id, t)), "side"])
	var a: Dictionary = Data.t("assets")
	for group: String in ["arms", "chars", "props", "toys"]:
		for id: String in a.get(group, {}):
			if id.contains("_lod") or (group == "arms" and (Data.t("weapons").has(id) or id.begins_with("proj_") or id.begins_with("shell") or id.begins_with("magazine"))):
				continue
			var path: String = str(a[group][id])
			if ResourceLoader.exists(path):
				todo.append(["%s_%s" % [group.trim_suffix("s"), id], func() -> Node3D: return (load(path) as PackedScene).instantiate(), "side" if group == "arms" else "front"])
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_8X
	view.size = Vector2i(720, 720)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0, 0, 0, 0)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.78, 0.76, 0.9)
	we.environment.ambient_light_energy = 0.8
	view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0.0)
	sun.light_energy = 1.25
	view.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 26.0
	view.add_child(cam)
	for t: Array in todo:
		if not str(t[0]).begins_with(Args.text("prefix", "")):
			continue
		var node: Node3D = (t[1] as Callable).call()
		if node == null:
			print("[explorer] nothing for ", t[0])
			continue
		var pivot := Node3D.new()
		view.add_child(pivot)
		pivot.add_child(node)
		var variants: Array = chars.get(str(t[0]).trim_prefix("char_"), {}).get("variants", [])
		if not variants.is_empty():
			_dress(node, shader, variants[1 if "runner" in str(t[0]) else 0])
		var anims: Array = node.find_children("*", "AnimationPlayer", true, false)
		if not anims.is_empty():
			var p: AnimationPlayer = anims[0]
			for name_: String in ["idle", "walk", "run"]:
				if p.has_animation(name_):
					p.play(name_)
					p.seek(0.35, true)
					p.pause()
					break
		var b: AABB = (load("res://ui/dev/dev_viewer.gd") as GDScript).bounds(node)
		node.position -= b.get_center()
		pivot.rotation.y = (-PI * 0.5 if b.size.z > b.size.x else 0.0) + (0.28 if t[2] == "side" else 0.0)
		if t[2] == "front":
			pivot.rotation.y = 0.45
		var r: float = maxf(b.size.length() * 0.5, 0.03)
		var dist: float = r / sin(deg_to_rad(13.0)) * 1.0
		cam.look_at_from_position(Vector3(0, dist * 0.2, dist), Vector3.ZERO)
		cam.near = dist * 0.02
		cam.far = dist * 6.0
		await frames(3)
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png(_dir + "m_%s.png" % t[0])
		pivot.queue_free()
		await frames(1)
	print("[explorer] %d models" % todo.size())
