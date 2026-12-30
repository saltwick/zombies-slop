extends SceneTree
## godot --headless --path . -s tools/maps/validate.gd -- [map ...]    exit code 1 when a map breaks a promise

func _init() -> void:
	var ids: PackedStringArray = OS.get_cmdline_user_args()
	if ids.is_empty():
		ids = PackedStringArray(MapLoader.ids())
	var bad: bool = false
	for id: String in ids:
		var t: int = Time.get_ticks_msec()
		var r: Dictionary = MapValidator.new().run(MapLoader.read(id))
		print(MapValidator.text(r))
		print("  %.1f s" % ((Time.get_ticks_msec() - t) / 1000.0))
		bad = bad or not r["errors"].is_empty()
	quit(1 if bad else 0)
