extends Node
## Compiles every script in the project and reports the ones that fail.

func _ready() -> void:
	var bad: PackedStringArray = []
	var n: int = _walk("res://", bad)
	for b: String in bad:
		print("BROKEN ", b)
	print("checked %d scripts, %d broken" % [n, bad.size()])
	get_tree().quit(1 if bad.size() > 0 else 0)

func _walk(dir: String, bad: PackedStringArray) -> int:
	var n: int = 0
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			n += 1
			var s := load(dir.path_join(f)) as GDScript
			if s == null or (not s.can_instantiate() and not s.is_abstract()):
				bad.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and d != "docs":
			n += _walk(dir.path_join(d), bad)
	return n
