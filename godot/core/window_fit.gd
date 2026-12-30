class_name WindowFit
## What a display mode and a resolution mean on this computer's screens. Only sums, core/settings.gd applies them.

const COMMON: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(2560, 1080),
	Vector2i(2560, 1440), Vector2i(2560, 1600), Vector2i(3440, 1440), Vector2i(3840, 1600), Vector2i(3840, 2160), Vector2i(5120, 1440), Vector2i(5120, 2160)]
const NATIVE := "native"   # the screen's own resolution, whatever screen that is

static func parse(size: String) -> Vector2i:
	var xy: PackedStringArray = size.split("x")
	return Vector2i(xy[0].to_int(), xy[1].to_int()) if xy.size() == 2 else Vector2i.ZERO

static func name_of(size: Vector2i) -> String:
	return "%dx%d" % [size.x, size.y]

## For the whole screen: the usual ones in the shape of this screen, smallest first. The last is the screen's own.
static func resolutions(screen: Vector2i) -> Array[String]:
	var out: Array[String] = []
	var shape: float = float(screen.x) / maxf(1.0, screen.y)
	for s: Vector2i in COMMON:
		if s.x < screen.x and s.y < screen.y and absf(float(s.x) / s.y - shape) < 0.05:
			out.append(name_of(s))
	out.append(NATIVE)
	return out

## For a window: all that fit on the desktop beside its bars. room = the free desktop without the window's own frame.
static func windows(room: Vector2i) -> Array[String]:
	var out: Array[String] = []
	for s: Vector2i in COMMON:
		if s.x <= room.x and s.y <= room.y:
			out.append(name_of(s))
	return out if not out.is_empty() else [name_of(room)] as Array[String]

## A window never opens larger than the desktop: then the largest one that fits, in the same shape.
static func fit(size: Vector2i, room: Vector2i) -> Vector2i:
	var k: float = minf(1.0, minf(float(room.x) / size.x, float(room.y) / size.y))
	return size if k >= 1.0 else Vector2i(Vector2(size) * k)

## The picture always covers the whole screen. A lower resolution draws the world smaller and enlarges it.
static func scale(resolution: String, screen: Vector2i) -> float:
	var want: Vector2i = parse(resolution)
	return 1.0 if want == Vector2i.ZERO or screen.y <= 0 else clampf(float(want.y) / screen.y, 0.25, 1.0)
