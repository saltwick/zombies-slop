extends Node3D
# Renders contact sheets of glb files. godot --path <here> -- spec.json
# spec: {out, cell:[w,h], cols, light:"studio"|"night", bg, cells:[{glb, clip, t, yaw, pitch, look:[x,y,z], h, mask, a, b, skin, label, raw}]}
var cache: Dictionary = {}

func load_glb(path: String) -> Node3D:
	if not cache.has(path):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(path, st) != OK:
			push_error("cannot load " + path)
			return Node3D.new()
		cache[path] = doc.generate_scene(st)
	return cache[path].duplicate()

func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.ends_with(".json"):
			await sheet(JSON.parse_string(FileAccess.get_file_as_string(a)))
	get_tree().quit()

func lights(vp: SubViewport, kind: String, bg: Color) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.2
	env.ssao_enabled = true
	var night := kind == "night"
	env.background_color = Color("141636") if night else bg
	env.ambient_light_color = Color("4a4e9c") if night else Color("aab4d8")
	env.ambient_light_energy = 0.75 if night else 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 35, 0)
	key.light_color = Color("8b9cff") if night else Color("fff1da")
	key.light_energy = 0.35 if night else 0.95
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 30
	vp.add_child(key)
	if night:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(1.8, 2.7, 1.9)
		lamp.omni_range = 9
		lamp.light_color = Color("ffb35c")
		lamp.light_energy = 3.0
		vp.add_child(lamp)
	else:
		var fill := DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(-15, 200, 0)
		fill.light_color = Color("8fa8ff")
		fill.light_energy = 0.3
		vp.add_child(fill)

func dress(n: Node, c: Dictionary) -> void:
	if n is MeshInstance3D and c.get("raw", false):
		for i: int in n.mesh.get_surface_count():
			var bm: BaseMaterial3D = n.mesh.surface_get_material(i)
			bm.vertex_color_use_as_albedo = true
	if n is MeshInstance3D and not c.get("raw", false):
		var mesh: Mesh = n.mesh
		for i in mesh.get_surface_count():
			var src: BaseMaterial3D = mesh.surface_get_material(i)
			var m := ShaderMaterial.new()
			m.shader = load("res://char.gdshader")
			m.set_shader_parameter("atlas", src.albedo_texture)
			if src.emission_texture:
				m.set_shader_parameter("glow", src.emission_texture)
			else:
				m.set_shader_parameter("glow_power", 0.0)
			m.set_shader_parameter("mask", int(c.get("mask", 65535)))
			for k: String in ["a", "b", "skin"]:
				if c.has(k) and c[k]:
					m.set_shader_parameter("tint_" + k, Color(c[k] as String))
			n.set_surface_override_material(i, m)
	for ch in n.get_children():
		dress(ch, c)

func pose(n: Node, clip: String, t: float) -> void:
	var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
	if ap == null or clip == "":
		return
	if not ap.has_animation(clip):
		push_warning("no clip " + clip)
		return
	ap.play(clip)
	ap.seek(t if t >= 0.0 else -t * ap.get_animation(clip).length, true)
	ap.pause()

func hold(o: Node3D, path: String) -> void:
	var sk: Skeleton3D = o.find_children("*", "Skeleton3D", true, false)[0]
	var at := BoneAttachment3D.new()
	sk.add_child(at)
	at.bone_name = "hand_r"
	var gun := load_glb(path)
	at.add_child(gun)
	gun.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(0.0, -0.085, 0.03))

func sheet(s: Dictionary) -> void:
	var w := int(s.cell[0])
	var h := int(s.cell[1])
	var cols := int(s.cols)
	var cells: Array = s.cells
	var rows := ceili(cells.size() / float(cols))
	var img := Image.create(w * cols, h * rows, false, Image.FORMAT_RGBA8)
	for i in cells.size():
		var c: Dictionary = cells[i]
		var vp := SubViewport.new()
		vp.size = Vector2i(w, h)
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		lights(vp, c.get("light", s.get("light", "studio")), Color(s.get("bg", "8d93a8")))
		for g: Variant in (c.glb if c.glb is Array else [c.glb]):
			var o := load_glb(g)
			vp.add_child(o)
			dress(o, c)
			pose(o, c.get("clip", ""), float(c.get("t", 0.0)))
			o.position.x = float(c.get("x", 0.0))
			o.position.y = float(c.get("lift", 0.0))
			if c.has("gun"):
				hold(o, c.gun)
		var fl := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(60, 60)
		fl.mesh = pm
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color("3c3f58") if c.get("light", s.get("light", "")) == "night" else Color("747a92")
		fl.material_override = fm
		fl.position.y = -0.002
		if not c.get("nofloor", false):
			vp.add_child(fl)
		var cam := Camera3D.new()
		var look := Vector3(0, 0.95, 0)
		if c.has("look"):
			look = Vector3(c.look[0], c.look[1], c.look[2])
		var high := float(c.get("h", 2.15))
		cam.fov = 26
		var dist := high * 0.5 / tan(deg_to_rad(13.0))
		var yaw := deg_to_rad(float(c.get("yaw", 0)))
		var pit := deg_to_rad(float(c.get("pitch", 8)))
		vp.add_child(cam)
		cam.position = look + Vector3(sin(yaw) * cos(pit), sin(pit), cos(yaw) * cos(pit)) * dist
		cam.look_at(look)
		if c.has("label"):
			var l := Label.new()
			l.text = c.label
			l.add_theme_font_size_override("font_size", 15)
			l.position = Vector2(5, 2)
			vp.add_child(l)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var p := vp.get_texture().get_image()
		p.convert(Image.FORMAT_RGBA8)
		img.blit_rect(p, Rect2i(0, 0, w, h), Vector2i(i % cols * w, i / cols * h))
		vp.queue_free()
	img.save_png(s.out)
	print("sheet ", s.out)
