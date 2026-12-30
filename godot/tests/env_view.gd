extends Node
## env_tour without the game around it. For work on the look while other parts of the project are broken.

func _ready() -> void:
	var s: Scenario = (load("res://tests/scenarios/%s.gd" % Args.text("view", "env_tour")) as GDScript).new()
	s.scenario = Args.text("view", "env_tour")
	add_child(s)
	if Args.has("res"):
		var r: PackedStringArray = Args.text("res").split("x")
		get_window().borderless = true                  # a title bar makes the window manager shrink it
		get_window().size = Vector2i(int(r[0]), int(r[1]))
	await s.run(null)
	get_tree().quit(1 if s.fails.size() > 0 else 0)
