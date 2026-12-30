extends SceneTree
## godot --headless --script tools/blender/arms_check.gd
## Check the same PackedScenes and materials that the client receives.
var errors: int = 0

func require(ok: bool, where: String) -> void:
	if not ok:
		errors += 1
		push_error("Arms check failed on " + where)

func _initialize() -> void:
	var files: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/assets.json"))["arms"]
	var report := "id\ttriangles\tmeshes\tmarkers\tmaterials\n"
	for id: String in E.WEAPONS + E.KNIVES + E.GLOVES:
		require(files.has(id), id)
	for id: String in files:
		var scene := load(files[id]) as PackedScene
		require(scene != null, id)
		if not scene:
			continue
		var model := scene.instantiate() as Node3D
		var tris: int = 0
		var mats: Array[String] = []
		var meshes: Array[String] = []
		for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			meshes.append(mesh.name)
			for i in mesh.mesh.get_surface_count():
				var mat := mesh.mesh.surface_get_material(i) as StandardMaterial3D
				require(mat != null and mat.vertex_color_use_as_albedo, id + " albedo")
				if not mat.resource_name in mats:
					mats.append(mat.resource_name)
				var data := mesh.mesh.surface_get_arrays(i)
				var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
				var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
				var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
				require(colors.size() == points.size() and normals.size() == points.size(), id + " vertex data")
				for n: Vector3 in normals:
					if not n.is_finite() or absf(n.length_squared()-1.0) > 0.005:
						require(false, id + " normals")
						break
				tris += int(indices.size() / 3.0)
		require(tris > 0, id + " empty")
		if id in E.WEAPONS:
			for marker: String in ["muzzle","hand_l","hand_r","eject","sight","body"]:
				require(model.has_node(marker), id + "/" + marker)
			require(model.get_node("muzzle").position.z < 0, id + " direction")
			require(tris >= 6000 and tris <= 12000, id + " budget")
			require("accent" in mats and "pack" in mats, id + " paint")
		if id in E.GLOVES:
			for side: String in ["l","r"]:
				for pose: String in ["grip","support","open","point","fist"]:
					require(pose+"_"+side in meshes, id + " poses")
		var markers: Array[String] = []
		for child: Node in model.get_children():
			if child is Node3D and child is not MeshInstance3D:
				markers.append(child.name)
		report += "%s\t%d\t%s\t%s\t%s\n" % [id, tris, ", ".join(meshes), ", ".join(markers), ", ".join(mats)]
		model.free()
	DirAccess.make_dir_recursive_absolute("res://.shots/arms")
	FileAccess.open("res://.shots/arms/inventory.tsv",FileAccess.WRITE).store_string(report)
	print("Arms check: %d models, %d issues" % [files.size(), errors])
	quit(1 if errors else 0)
