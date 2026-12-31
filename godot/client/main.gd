extends Node
## Main scene: only starts the App. Everything else hangs under the autoload.

func _ready() -> void:
	if not Args.has("server"): # F6 for everyone and F2 for the owner, even before any game module exists
		load("res://ui/dev/dev_host.gd").ensure(get_tree())
	App.boot.call_deferred()
