@tool
extends EditorScenePostImport
## Godot 4.7 can leave the first material's albedo white despite a COLOR_0 stream.
func _post_import(scene: Node) -> Object:
	var children: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	if scene is MeshInstance3D:
		children.append(scene)
	for instance: MeshInstance3D in children:
		var mesh: ArrayMesh = instance.mesh as ArrayMesh
		for i: int in mesh.get_surface_count():
			var material: BaseMaterial3D = mesh.surface_get_material(i) as BaseMaterial3D
			if material and mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
				material.vertex_color_use_as_albedo = true
	return scene
