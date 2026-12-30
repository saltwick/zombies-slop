extends SceneTree
## Writes tools/release/LICENSES.txt, which goes into both downloads: godot --headless --path . -s res://tools/release/licenses.gd   Again after a change of Godot or fonts.
func _init() -> void:
	var out: String = "Dead Silly is made with Godot Engine and uses two fonts. Their licences:\n\n==== Godot Engine ====\n\n" + Engine.get_license_text().strip_edges()
	for f: String in ["LondrinaSolid", "AtkinsonHyperlegibleNext"]:
		out += "\n\n==== Font %s ====\n\n" % f + FileAccess.get_file_as_string("res://assets/fonts/%s-OFL.txt" % f).strip_edges()
	out += "\n\n==== Parts of Godot Engine by others ====\n"
	for c: Dictionary in Engine.get_copyright_info():
		out += "\n" + str(c["name"]) + "\n"
		for p: Dictionary in c["parts"]:
			out += "  Copyright %s\n  License: %s\n" % ["; ".join(p["copyright"]), p["license"]]
	var all: Dictionary = Engine.get_license_info()
	for k: String in all:
		out += "\n---- %s ----\n\n%s\n" % [k, str(all[k]).strip_edges()]
	FileAccess.open("res://tools/release/LICENSES.txt", FileAccess.WRITE).store_string(out)
	quit()
