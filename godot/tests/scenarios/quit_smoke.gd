extends Scenario
## Exit with the real scene still mounted. The normal runner first returns to the menu.
func needs_game() -> bool:
	Engine.max_fps = 60
	return Args.text("from", "game") in ["game", "over"]

func run(c: Ctx) -> void:
	var screen := Args.text("from", "game")
	match screen:
		"game":
			dev("god")
			dev("spawn", {"n": 32, "ty": "runner"})
			hold("fire", true)
			await wait(0.8)
		"over":
			dev("round", {"n": 25})
			for i in 12:
				var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12)
				dev("spawn", {"pos": c.player.pos + dir * 1.4, "ty": "runner"})
			await until(func() -> bool: return App.state == "over", 20.0)
		"connecting":
			App.quick_play({"dev": true})
			await until(func() -> bool: return App._loading != null)
	await frames(5)
	print("[quit] state=", App.state)
	if screen == "connecting" and App.state == screen:
		App.notification(NOTIFICATION_WM_CLOSE_REQUEST)
		await get_tree().create_timer(20).timeout
		get_tree().quit(1)
	else:
		get_tree().quit(0 if App.state == screen else 1)
	await get_tree().process_frame
