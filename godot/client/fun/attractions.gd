extends Node3D
## Things of a map that move people and zombies: springboards, currents, rooms that clear themselves. Each has its own view, this only starts them.
## The machines with the buttons stand in world/view/machine_view.gd.

var board: BoardView
var river: RiverView
var surge: SurgeView

func setup(ctx: Ctx) -> void:
	name = "Attractions"
	if ctx.world == null or ctx.world.get("mats") == null:
		return
	board = BoardView.new()
	river = RiverView.new()
	surge = SurgeView.new()
	for v: Node3D in [board, river, surge]:
		add_child(v)
		v.call("setup", ctx)
