extends Node
## Main scene: only starts the App. Everything else hangs under the autoload.

func _ready() -> void:
	App.boot.call_deferred()
	if not Args.has("server"): # F2 and F6 work in every copy, also in the menu, before any game module exists
		load("res://ui/dev/dev_host.gd").ensure(get_tree())
