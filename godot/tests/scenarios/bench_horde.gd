extends Scenario
## The standalone harness is also available via the game's scenario runner.
func needs_game() -> bool:
	return Args.has("bench-live")

func run(_ctx: Ctx) -> void:
	if App.ui and not needs_game():
		App.ui.process_mode = Node.PROCESS_MODE_DISABLED
		if App.ui.has_method("hide"):
			App.ui.hide()
	var arena := preload("res://tools/bench_arena.gd").new()
	if needs_game():
		check(ctx.crowd != null and ctx.fx != null,"Crowd and FX loaded")
		if not ctx.crowd or not ctx.fx:
			arena.free()
			return
		dev("god")
		dev("spawn",{"ty":"walker","n":clampi(Args.num("zombies",200),1,240)})
		await wait(1.0)
		arena.use_game(ctx)
	add_child(arena)
	await arena.finished
	if not needs_game():
		check(arena.crowd.visible_count == arena.count,"All synthetic zombies submitted")
	check(arena.sums[2] > 0.0,"GPU timestamps available")
