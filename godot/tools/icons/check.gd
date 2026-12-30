extends SceneTree
## Smoke test imported textures and make sheets using the actual Godot rasterization.

const OUTPUT := "res://.shots/icons/"
const FAMILIES := ["card", "crate", "glove", "knife", "powerup", "react", "status", "surface", "weapon", "zombie"]
var refs := {}
var pictures := {}

func collect(obj: Variant) -> void:
	if obj is Dictionary:
		for key in obj:
			if key == "icon":
				refs[obj[key]] = true
			else:
				collect(obj[key])
	elif obj is Array:
		for item in obj:
			collect(item)

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	for file in DirAccess.get_files_at("res://data"):
		if file.ends_with(".json") and file != "renames.json":
			collect(JSON.parse_string(FileAccess.get_file_as_string("res://data/" + file)))
	var names := refs.keys()
	names.sort()
	for key: String in names:
		var path := "res://assets/icons/" + key + ".svg"
		var texture := load(path) as Texture2D
		if not texture:
			push_error(path)
			quit(1)
			return
		if not key.contains("_") or key.get_slice("_", 0) not in FAMILIES:
			continue
		var img := texture.get_image()
		var rect := img.get_used_rect()
		if img.get_width() != 160 or not img.has_mipmaps() or rect.has_area() == false or not Rect2i(1, 1, 158, 158).encloses(rect):
			push_error("%s invalid import or cropped edge %s" % [key, rect])
			quit(1)
			return
		pictures[key] = img
	print("%d referenced textures loaded. %d stickers checked." % [refs.size(), pictures.size()])
	for size in [20, 24, 48, 128]:
		for paper in [false, true]:
			if not sheet(size, paper):
				quit(1)
				return
	quit()

func sheet(size: int, paper: bool) -> bool:
	var names := pictures.keys()
	if size == 20:
		names = names.filter(func(s): return s.begins_with("status_") or s.begins_with("surface_"))
	var columns := 12 if size == 20 else 10
	var step := size + 8
	var canvas := Image.create_empty(columns * step, ceili(float(names.size()) / columns) * step, false, Image.FORMAT_RGBA8)
	canvas.fill(Color("#f6e7c6") if paper else Color("#1b1430"))
	for index in names.size():
		var img: Image = pictures[names[index]].duplicate()
		img.resize(size, size, Image.INTERPOLATE_TRILINEAR)
		canvas.blend_rect(img, Rect2i(0, 0, size, size), Vector2i(index % columns, floori(float(index) / columns)) * step + Vector2i(4, 4))
	var file := OUTPUT + ("%s-%d.png" % ["paper" if paper else "dark", size])
	return canvas.save_png(file) == OK
