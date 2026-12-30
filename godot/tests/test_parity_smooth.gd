extends TestCase
## "Keep it smooth": cheaper picture below 40 fps, back up when it can, hands off what the player picked.

## A computer that makes so many frames a second at each level.
func _play(k: KeepSmooth, clock: Array, secs: float, speed: Callable, levels: int = 6, most: float = INF) -> void:
	var end: int = clock[0] + int(secs * 1e6)
	while clock[0] < end:
		clock[0] += int(1e6 / minf(most, speed.call(k.level)))
		k.frame(clock[0], most, levels)

func test_parity_smooth_goes_down_and_up() -> void:
	var k := KeepSmooth.new()
	var t: Array = [1]
	_play(k, t, 30.0, func(_l: int) -> float: return 45.0)
	eq(k.level, 0, "45 fps is fine")
	_play(k, t, 4.0, func(_l: int) -> float: return 30.0)
	eq(k.level, 0, "a short dip is nothing")
	_play(k, t, 60.0, func(l: int) -> float: return 30.0 + l * 6.0)
	eq(k.level, 2, "down until it holds 40")
	near(k.scale(), 0.72, 0.001, "by render scale first")
	_play(k, t, 60.0, func(_l: int) -> float: return 90.0)
	eq(k.level, 0, "all the way back")
	_play(k, t, 200.0, func(_l: int) -> float: return 12.0, 3)
	eq(k.level, 3, "not lower than allowed")

func test_parity_smooth_does_not_hop() -> void:
	var k := KeepSmooth.new()
	var t: Array = [1]
	var hops: Array = [0, 0]
	_play(k, t, 600.0, func(l: int) -> float:
		if l != hops[1]:
			hops[1] = l
			hops[0] += 1
		return 38.0 if l == 0 else 60.0)
	ok(hops[0] < 14, "a step up that was too much is tried less and less: %d changes in ten minutes" % hops[0])

func test_parity_smooth_knows_slow_screens() -> void:
	var k := KeepSmooth.new()
	var t: Array = [1]
	_play(k, t, 60.0, func(_l: int) -> float: return 200.0, 6, 30.0)
	eq(k.level, 0, "a limit of 30 is not slowness")
	k.level = 2
	_play(k, t, 40.0, func(_l: int) -> float: return 200.0, 6, 50.0)
	eq(k.level, 0, "50 Hz may go back up too")
	t[0] += 900000
	k.frame(t[0], INF, 6)
	eq(k._frames, 0, "a loading pause does not count")

func test_parity_smooth_settings() -> void:
	var keep: Dictionary = Settings.values.duplicate(true)
	var saved: Dictionary = Settings._saved.duplicate(true)
	var k: KeepSmooth = Settings._smooth
	Settings.put("quality", "high", false)
	eq(Settings._smooth_levels(), 5, "three scales, then two presets down")
	k.level = 4
	Settings._lower()
	eq([Settings.value("quality"), Settings.value("shadows")], ["medium", "low"], "one preset lower")
	eq([Settings._saved["quality"], Settings._saved["shadows"]], ["high", "high"], "but that is never saved")
	k.level = 5
	Settings._lower()
	eq(Settings.value("quality"), "low", "two lower, counted from what was chosen")
	k.level = 3
	Settings._lower()
	eq([Settings.value("quality"), Settings.value("shadows"), Settings.value("resolution_scale")], ["high", "high", 1.0], "and back up")
	k.level = 5
	Settings._lower()
	Settings.put("glow", false)
	eq([k.level, Settings.value("quality"), Settings.value("shadows"), Settings.value("glow")], [0, "custom", "high", false], "touching a setting brings mine back first")
	Settings.put("quality", "ultra")
	eq([Settings.value("quality"), Settings._smooth_levels()], ["ultra", 3], "picked by hand: only the render scale may move")
	k.level = 2
	Settings.put("smooth", false)
	eq(k.level, 0, "off means off")
	Settings.values = keep
	Settings._saved = saved
	k.restart()
	Settings.save()
