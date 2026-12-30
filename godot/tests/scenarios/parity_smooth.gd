extends Scenario
## "Keep it smooth" for real: every frame wastes 40 ms until the picture gets cheaper, then stops and waits for it to come back. Needs the window to have focus.

func run(_ctx: Ctx) -> void:
	Settings.values.smooth = true
	Settings.values.vsync = "disabled"
	Settings.set_process(true)
	get_window().grab_focus()
	var before: float = get_viewport().scaling_3d_scale
	check(await _until(25.0, true, func() -> bool: return Settings._smooth.level == 1), "25 fps: one step cheaper (focus: %s)" % get_window().has_focus())
	print("scale %.2f -> %.2f" % [before, get_viewport().scaling_3d_scale])
	check(is_equal_approx(get_viewport().scaling_3d_scale, before * 0.85), "the viewport follows")
	check(await _until(25.0, false, func() -> bool: return Settings._smooth.level == 0), "fast again: back up (%d fps)" % Settings._smooth.fps)
	check(is_equal_approx(get_viewport().scaling_3d_scale, before), "to what it was")

func _until(secs: float, slow: bool, fn: Callable) -> bool:
	var end: int = Time.get_ticks_msec() + int(secs * 1000)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		if slow:
			OS.delay_msec(40)
		if fn.call():
			return true
	return false
