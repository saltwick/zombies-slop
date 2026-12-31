extends "res://tests/scenarios/gallery.gd"
## --port=8381 --res=1280x720 --map=classic --look=dark. Add --pair and join with --to=localhost:8381.
## --manual waits for physical E and Q. Without it, drive the same actions from the scenario.

func needs_game() -> bool:
	return not Args.has("to")

func run(_c: Ctx) -> void:
	Settings.values.vol_music = 0.0
	Settings.changed.emit("vol_music")
	if Args.has("to"):
		await _guest()
		return
	get_window().title = "Dead Silly - Arc host"
	_hide_graph()
	out = ProjectSettings.globalize_path("res://.shots/hold_chain")
	take = "raw"
	AudioServer.add_bus_effect(0, recorder)
	dev("god")
	dev("calm", {"on": true})
	dev("spell", {"id": "chain_lightning", "slot": 0})
	await _crowd(12, 5.0)
	_pose(-0.10)
	if Args.has("pair"):
		print("JOIN NOW")
		check(await until(func() -> bool:
			for p: PView in ctx.players.values():
				if p.pos.distance_to(_fwd(-1.7, 2.0)) < 0.8:
					return true
			return false, 35.0), "guest in position")
	await wait(0.6)
	print("READY KEYS ", ctx.me.spells, " ", ctx.zombies.size(), " foes")
	await _roll("hold", 5.8, _drive)
	check(ctx.abilities.book.cds.has("chain_lightning"), "released")
	check(ctx.abilities.book.cds.has("blip"), "blipped")

func _drive() -> void:
	if not Args.has("manual"):
		hold("cast", true)
	if not await until(func() -> bool: return ctx.abilities.input.channeling(), 1.2):
		check(false, "E starts the stream")
		return
	await wait(1.0)
	print("BEAM ", ctx.abilities.schools.lightning._arcs.visible_instance_count, " mana ", ctx.player.mana)
	await wait(0.7)
	if not Args.has("manual"):
		hold("cast", false)
	await wait(0.55)
	_pose(-0.33)
	if not Args.has("manual"):
		await press("blip", 0.38)
		await wait(0.24)
		await press("blip", 0.52)

func _guest() -> void:
	App.join(Args.text("to"), {"name": "Guest", "color": 1})
	if not await until(func() -> bool: return App.state == "game" and App.ctx != null and not App.ctx.me.is_empty(), 35.0):
		check(false, "join")
		return
	ctx = App.ctx
	_hide_graph()
	ctx.player.auto = true
	await tp(_fwd(-1.7, 2.0), YAW)
	look_at(_fwd(2.0) + Vector3.UP * 1.2)
	var school: SpellSchool = ctx.abilities.schools.lightning
	if not await until(func() -> bool: return school._arcs.visible_instance_count > 1, 20.0):
		check(false, "remote arc")
		return
	await wait(0.45)
	print("GUEST BEAM ", school._arcs.visible_instance_count)
	check(ctx.audio._active.values().any(func(v: Variant) -> bool: return v.key == "chain_lightning_loop"), "remote loop")
	await shot("guest")
	check(await until(func() -> bool: return school._streams.is_empty(), 5.0), "remote release")
	await wait(1.5)

func _hide_graph() -> void:
	for l: CanvasLayer in ctx.crowd.find_children("*", "CanvasLayer", false, false):
		if l.get_script() == preload("res://client/crowd/perf_overlay.gd"):
			l.visible = false
