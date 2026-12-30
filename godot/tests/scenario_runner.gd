class_name ScenarioRunner
extends Node
## Loads tests/scenarios/NAME.gd, hosts a game for it, runs it, quits with exit code 1 when a check failed.

func start(scenario_name: String) -> void:
	var path: String = "res://tests/scenarios/%s.gd" % scenario_name
	var script: GDScript = load(path) as GDScript if ResourceLoader.exists(path) else null
	if script == null or not script.can_instantiate():
		printerr("no such scenario, or it does not compile: ", path)
		get_tree().quit(1)
		return
	var s: Scenario = script.new()
	s.scenario = scenario_name
	s.name = "Scenario"
	add_child(s)
	App._load_ui()
	if s.needs_game():
		var opts: Dictionary = {"dev": true}
		for k: String in s.options():
			if not Args.has(k):
				opts[k] = s.options()[k]
		App.game_ready.connect(func(c: Ctx) -> void:
			s.ctx = c
			c.dev = true
			c.player.auto = true)
		App.quick_play(opts)
		var ok: bool = await s.until(func() -> bool: return App.ctx != null and not App.ctx.me.is_empty(), 60.0)
		if not ok:
			printerr("the game did not start")
			get_tree().quit(1)
			return
		if s.options().has("round"):
			s.dev("round", {"n": int(s.options()["round"])})
		await s.wait(0.5)
	else:
		App._set_state("menu", true)
	await s.run(s.ctx)
	print("[scenario] %s done, %d pictures, %d failed checks" % [scenario_name, s.shots, s.fails.size()])
	App.leave()
	await get_tree().process_frame
	App.request_quit(1 if s.fails.size() > 0 else 0)
