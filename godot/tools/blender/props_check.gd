extends SceneTree
## After the shared import, run godot --headless --path . --script tools/blender/props_check.gd
func _initialize() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/assets.json"))
	var checked: Dictionary = {}
	for key: String in manifest.props:
		var path: String = manifest.props[key]
		if checked.has(path):
			continue
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			push_error(path)
			quit(1)
			return
		var model: Node3D = scene.instantiate() as Node3D
		var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
		if model is MeshInstance3D:
			meshes.append(model)
		var floor_y: float = INF
		var triangles: int = 0
		var parts: PackedStringArray = []
		for mesh: MeshInstance3D in meshes:
			parts.append(mesh.name)
			var bounds: AABB = mesh.transform * mesh.get_aabb()
			floor_y = minf(floor_y, bounds.position.y)
			for i: int in mesh.mesh.get_surface_count():
				var material: BaseMaterial3D = mesh.mesh.surface_get_material(i) as BaseMaterial3D
				triangles += int(mesh.mesh.surface_get_array_index_len(i) / 3.0)
				if not material or not material.vertex_color_use_as_albedo or (material.resource_name == "glow" and not material.emission_enabled):
					push_error("Material mismatch on " + key)
					model.free()
					quit(1)
					return
		print(key, " ", triangles, " ", ",".join(parts))
		if absf(floor_y) > 0.002 or triangles < 100 or triangles > 1500:
			push_error("%s y=%f triangles=%d" % [key, floor_y, triangles])
			model.free()
			quit(1)
			return
		model.free()
		checked[path] = true
	print("PASS imported ", checked.size(), " prop scenes with ", manifest.props.size(), " registry keys")
	quit()
