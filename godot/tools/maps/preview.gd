extends SceneTree
## Draws maps to docs/maps/<id>.png (<id>_1.png for the level above, ...):
##   godot --headless --path . -s tools/maps/preview.gd -- [map ...] [--ascii] [--seed=N]
## Without a seed every group shows its first option and there are no house rules.

func _init() -> void:
	var ids: PackedStringArray = []
	var with_seed: int = -1
	var as_text: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			with_seed = int(a.trim_prefix("--seed="))
		elif a == "--ascii":
			as_text = true
		else:
			ids.append(a)
	DirAccess.make_dir_recursive_absolute("res://docs/maps")
	if not FileAccess.file_exists("res://docs/.gdignore"):      # pictures for people, not game assets
		FileAccess.open("res://docs/.gdignore", FileAccess.WRITE).close()
	for id: String in (ids if not ids.is_empty() else PackedStringArray(MapLoader.ids())):
		var map: Dictionary = MapLoader.read(id)
		var picks: Dictionary = {}
		if with_seed < 0:
			picks["rules"] = []
			for g: Dictionary in map.get("variants", []):
				picks[g["id"]] = g["options"][0]["id"]
		var m: Dictionary = Layout.roll(map, with_seed, picks).patched()
		if as_text:
			print(MapPreview.ascii(m))
			continue
		var all: Array[Image] = MapPreview.images(m)
		for l: int in all.size():
			var path: String = "res://docs/maps/%s%s.png" % [id.get_file().get_basename(), "" if l == 0 else "_%d" % l]
			all[l].save_png(path)
			print(path)
	quit()
