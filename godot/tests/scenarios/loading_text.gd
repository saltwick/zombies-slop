extends Scenario
## The screen while a map is built says so, and does not claim to knock on a door.

func needs_game() -> bool:
	return false

func run(_c: Ctx) -> void:
	await wait(0.5)
	App.quick_play({"map": "big"})
	check(await until(func() -> bool: return App._loading != null, 10.0), "the map loads")
	await wait(0.6)
	var s := App.ui.base as WaitScreen
	check(s != null and s._title.text == Data.text("wait_load"), "it says that it loads")
	await shot("loading_text")
	check(await until(func() -> bool: return App.state == "game", 60.0), "then the game is there")
