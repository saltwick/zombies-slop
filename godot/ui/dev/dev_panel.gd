extends Node
## The client module: in a game it only tells the one DevHost about ctx. Without --dev it does nothing at all.

const Host := preload("res://ui/dev/dev_host.gd")

var ctx: Ctx
var _host: Node

func setup(c: Ctx) -> void:
	if not Args.dev():
		return
	ctx = c
	_host = Host.ensure(get_tree())
	_host.attach(c)

func _exit_tree() -> void:
	if _host != null and is_instance_valid(_host):
		_host.detach(ctx)
