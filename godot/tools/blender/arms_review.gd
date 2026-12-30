extends SceneTree
## DISPLAY=:0 godot --script tools/blender/arms_review.gd -- LABEL MODE ID...
## Modes: orig | studio | fps | gloves | import | imported_studio | ads
var stage := Node3D.new()
var cam := Camera3D.new()
var folder := "res://.shots/arms/"
var mode: String

func _initialize() -> void:
	call_deferred("review")

func model(id: String) -> Node3D:
	var path := "res://assets/models/arms/%s.glb" % id
	if mode == "orig":
		path = "res://assets/orig/models/gun_%s.glb" % id
	if mode in ["import", "orig", "imported_studio", "ads"]:
		return (load(path) as PackedScene).instantiate() as Node3D
	var file := GLTFDocument.new()
	var state := GLTFState.new()
	assert(file.append_from_file(path, state) == OK)
	return file.generate_scene(state) as Node3D

func light_at(loc: Vector3, color: Color, energy: float) -> void:
	var sun := DirectionalLight3D.new()
	sun.light_energy = energy
	sun.light_color = color
	stage.add_child(sun)
	sun.look_at_from_position(loc, Vector3.ZERO)

func bounds(node: Node3D) -> AABB:
	var b := AABB()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = mesh.global_transform * mesh.get_aabb()
		b = a if not b.has_volume() else b.merge(a)
	return b

func review() -> void:
	var args := OS.get_cmdline_user_args()
	mode = args[1]
	var fps := mode in ["fps", "import", "ads"]
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(800,450) if fps else Vector2i(640,360)
	root.msaa_3d = Viewport.MSAA_4X
	root.add_child(stage)
	stage.add_child(cam)
	cam.near = 0.012
	cam.fov = 70.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("252641" if fps else "393851")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a9acff" if fps else "c8dbff")
	env.ambient_light_energy = 0.67 if fps else 0.62
	cam.environment = env
	light_at(Vector3(-3,5,2), Color("ffcc94" if fps else "ffe4c8"), 1.52)
	light_at(Vector3(2,3,-3), Color("75baff"), 1.5)
	if not fps:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.position.z = 4
	for id: String in args.slice(2):
		var obj := model(id)
		stage.add_child(obj)
		if fps:
			var height: float = obj.get_node("sight").position.y
			var depth: float = -obj.get_node("muzzle").position.z
			var offset: float = 0.293 if depth < 0.32 else (0.44 if height < 0.21 else 0.52)
			if id == "shield": offset = 0.60
			if id == "cards": offset = 0.36
			if id == "raygun": offset = 0.435
			if id == "blade": offset = 0.34
			if id == "goose" or id == "violet" or id == "seeker": height -= 0.08
			obj.position = Vector3(offset * 0.60, -height - 0.054, -offset)
			obj.rotation = Vector3(0.014,0.14,-0.07)
			if id == "shield":
				obj.rotation = Vector3(0.79,0,-1.45)
				obj.position = Vector3(0.33,-0.34,-0.65)
			if id == "cards": obj.position.x = 0.06
			if id == "dualies":
				obj.position = Vector3(0,-0.22,-0.345)
				obj.rotation = Vector3.ZERO
			if mode == "ads":
				obj.position = Vector3(0,0,-0.34)-obj.get_node("sight").position
				obj.rotation = Vector3.ZERO
			for side: String in ["r","l"]:
				if id in ["blade","shield"] and side == "l": continue
				var hands := model("plain")
				var hand := hands.get_node("grip_r" if side=="r" else ("grip_l" if id=="dualies" else "support_l"))
				hand.owner = null
				hands.remove_child(hand)
				obj.get_node("hand_" + side).add_child(hand)
				hands.free()
			if mode == "import":
				var mats: Array[String] = []
				for mesh: MeshInstance3D in obj.find_children("*","MeshInstance3D",true,false):
					for i in mesh.mesh.get_surface_count():
						var mat: StandardMaterial3D = mesh.mesh.surface_get_material(i)
						if mat.resource_name not in mats:
							mats.append(mat.resource_name)
						assert(mat.vertex_color_use_as_albedo)
				print("Checked ", id, " ", mats)
				assert("accent" in mats and "pack" in mats)
		else:
			obj.rotation = Vector3(-0.32, 2.13 if mode != "orig" else -1.01, 0.0)
			if id == "cards":
				obj.rotation = Vector3(0.69, 0.61, 0.0)
			if mode == "gloves":
				obj.rotation = Vector3(1.0, 0, 0)
				for child: Node3D in obj.get_children():
					if child.name == "open_r" or child.name == "grip_l":
						child.position.x = 0.075 if child.name == "open_r" else -0.075
					else:
						child.free()
			var a := bounds(obj)
			obj.position -= a.get_center()
			cam.size = maxf(a.size.x * 0.5625, a.size.y)*1.10
		for mesh: MeshInstance3D in obj.find_children("*","MeshInstance3D",true,false):
			if mode in ["fps","studio","gloves"]:
				for i in mesh.mesh.get_surface_count():
					mesh.mesh.surface_get_material(i).vertex_color_use_as_albedo = true
		await process_frame
		await RenderingServer.frame_post_draw
		var pic := root.get_texture().get_image()
		if mode == "ads" and pic.get_pixel(400,225) != pic.get_pixel(0,0):
			push_error("Obstructed sight on " + id)
			quit(1)
			return
		pic.save_png(folder + args[0] + "-" + id + ".png")
		obj.free()
	quit()
