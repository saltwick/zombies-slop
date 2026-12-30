@tool
extends EditorScenePostImport
## Retain Blender's paint on every shared surface. The 4.7 glTF importer
## sometimes leaves vertex albedo disabled even when COLOR_0 is present.
func _post_import(scene: Node) -> Object:
	for obj: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in obj.mesh.get_surface_count():
			var mat: BaseMaterial3D = obj.mesh.surface_get_material(i)
			mat.vertex_color_use_as_albedo = true
	return scene
