extends Node
## Plays the games of a job file one after the other and writes one line of JSON for each. tools/balance.sh makes the files.
## godot --headless --path . res://tests/balance/balance_run.tscn -- --jobs=file --out=file [--patch=file]
## patch = {table: {row: {...}}}, merged into the data of this process only: try numbers without touching data/.

const Game := preload("res://tests/balance/balance_game.gd")

func _ready() -> void:
	var arg: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		arg[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	if arg.has("patch"):
		var with: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arg["patch"]))
		patch(Data.tables, with)
		preload("res://tests/balance/bal_sim.gd").try_out = with.get("difficulty", {})
	var out: FileAccess = FileAccess.open(arg["out"], FileAccess.WRITE)
	for line: String in FileAccess.get_file_as_string(arg["jobs"]).split("\n", false):
		var game := Game.new(JSON.parse_string(line))
		out.store_line(JSON.stringify(game.lab() if game.opts.has("lab") else game.play()))
		out.flush()
		game.done()
	out.close()
	get_tree().quit()

static func patch(into: Dictionary, with: Dictionary) -> void:
	for k: String in with:
		if with[k] is Dictionary and into.get(k) is Dictionary:
			patch(into[k], with[k])
		elif with[k] == null:
			into.erase(k)
		else:
			into[k] = with[k]
