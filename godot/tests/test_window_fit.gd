extends TestCase
## Display modes and resolutions for this computer's screens: core/window_fit.gd, core/settings.gd

func test_resolutions_follow_the_screen() -> void:
	eq(WindowFit.resolutions(Vector2i(2560, 1440)), ["1280x720", "1366x768", "1600x900", "1920x1080", "native"] as Array[String], "a 1440p screen")
	eq(WindowFit.resolutions(Vector2i(3440, 1440)), ["2560x1080", "native"] as Array[String], "a wide one gets no squeezed pictures")
	eq(WindowFit.resolutions(Vector2i(1024, 600)), ["native"] as Array[String], "a tiny one still has its own")

func test_a_window_fits_the_desktop() -> void:
	ok(not WindowFit.windows(Vector2i(1904, 1000)).has("1920x1080"), "a window as large as the screen is not offered")
	eq(WindowFit.fit(Vector2i(1600, 900), Vector2i(1904, 1000)), Vector2i(1600, 900), "one that fits stays")
	var small: Vector2i = WindowFit.fit(Vector2i(3840, 2160), Vector2i(1904, 1000))
	ok(small.x <= 1904 and small.y <= 1000 and absf(small.x / float(small.y) - 16.0 / 9.0) < 0.01, "a larger one shrinks in shape: %s" % small)
	eq(WindowFit.windows(Vector2i(800, 500)).size(), 1, "there is always one")

func test_lower_resolution_draws_smaller() -> void:
	eq(WindowFit.scale("native", Vector2i(2560, 1440)), 1.0, "own resolution")
	eq(WindowFit.scale("1280x720", Vector2i(2560, 1440)), 0.5, "half")
	eq(WindowFit.scale("3840x2160", Vector2i(1920, 1080)), 1.0, "chosen on a larger screen: never above this one")

func test_saved_values_are_checked() -> void:
	eq(Settings._checked("resolution", "native"), "native", "native")
	eq(Settings._checked("resolution", "banana"), "native", "rubbish")
	eq(Settings._checked("size", "native"), "1600x900", "a window has a real size")
	eq(Settings._checked("window_mode", "sideways"), "fullscreen", "unknown mode")
	eq(Settings._checked("screen", "2"), "2", "screen")
