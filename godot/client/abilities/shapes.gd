class_name SpellShapes
extends RefCounted
## The silly things spells are made of, baked from simple painted shapes: what I hold (metres, held at the origin, pointing to -Z) and what
## flies, falls or rolls. Every shape is two meshes: [painted, glowing].

static func make(id: String) -> Array[PrimKit]:
	var k := PrimKit.new()
	var g := PrimKit.new()
	match id:
		"potato": _potato(k, g)
		"bottle": _bottle(k, g)
		"sun": _sun(k, g)
		"lolly": _lolly(k)
		"snow": _snow(k)
		"icicle": _icicle(k, g)
		"skate": _skate(k)
		"plug": _plug(k, g)
		"clapper": _clapper(k)
		"ticket": _ticket(k)
		"bulb": _bulb(k, g)
		"ring": g.ring(Color("ffe9a0"), 0, 0.06, -0.09, 0.075, 0.013)
		"angel": _angel(k, g)
		"anvil": _anvil(k)
		"disc": _disc(k)
		"mallet": _mallet(k)
		"die": _die(k)
		"flag": _flag(k)
		"key_w": k.box(Color("fff8e8"), 0, 0, 0, 0.17, 0.10, 0.86).box(Color("d9cdb4"), 0, -0.055, 0, 0.16, 0.02, 0.84)
		"key_b": k.box(Color("2a2638"), 0, 0, 0, 0.12, 0.13, 0.56).box(Color("4d4668"), 0, 0.066, 0.02, 0.09, 0.012, 0.48)
		"glovebox": _glovebox(k)
		"glove": _glove(k)
		"wand": _wand(k, g)
		"plate": _plate(k, g)
		"racket": _racket(k)
		"safe": _safe(k)
		"fridge": _fridge(k)
		"cow": _cow(k)
		"cloud": _cloud(k)
		"palm": _palm(k)
		"letter": _letter(k)
		"coil": k.add(_torus(1.0, 0.16), Color("d8dde6"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
		"hoop": _hoop(k, g)
		"spear": _spear(k, g)
		"shell": _shell(k, g)
		_: k.box(Color("b9a7d0"), 0, 0, 0, 0.1, 0.1, 0.1)
	return [k, g]

## A stick from a to b.
static func rod(k: PrimKit, c: Color, a: Vector3, b: Vector3, r: float, r2: float = -1.0, sides: int = 8) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r if r2 < 0.0 else r2
	m.height = a.distance_to(b)
	m.radial_segments = sides
	m.rings = 0
	k.add(m, c, Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())) if absf((b - a).normalized().y + 1.0) > 0.001 else Basis(Vector3.RIGHT, PI), (a + b) * 0.5))

## One splinter of ice: five sides, crooked, pointed. dir = where it grows. UV = (random, 0 foot .. 1 tip), as ice_solid.gdshader wants it.
static func shard(st: SurfaceTool, foot: Vector3, dir: Vector3, high: float, wide: float, rnd: float, blunt: float = 0.0) -> void:
	var side: Vector3 = dir.cross(Vector3.RIGHT if absf(dir.x) < 0.8 else Vector3.BACK).normalized().rotated(dir.normalized(), rnd * 6.0)
	var other: Vector3 = dir.cross(side).normalized()
	var rings: Array = [[0.0, 0.95], [0.42, 1.0], [0.80, 0.52 + 0.45 * blunt], [1.0, 0.82 * blunt]]
	var pts: Array = []
	for r: Array in rings:
		var ring: Array[Vector3] = []
		for s: int in 5:
			var a: float = TAU * (s + 0.25 * sin(s * 3.7 + rnd * 20.0)) / 5.0
			var w: float = wide * float(r[1]) * (1.0 + 0.22 * sin(s * 5.1 + rnd * 31.0))
			ring.append(foot + dir * high * (float(r[0]) + (0.06 * sin(s * 2.0 + rnd * 9.0) if r[0] > 0.7 else 0.0)) + (side * cos(a) + other * sin(a)) * w)
		pts.append(ring)
	st.set_smooth_group(-1)
	for i: int in rings.size() - 1:
		for s: int in 5:
			var t: int = (s + 1) % 5
			for q: Array in [[i, s], [i + 1, t], [i, t], [i, s], [i + 1, s], [i + 1, t]]:
				st.set_uv(Vector2(rnd, rings[q[0]][0]))
				st.add_vertex(pts[q[0]][q[1]])
	if blunt > 0.0:
		for s: int in range(1, 4):
			for q: int in [0, s, s + 1]:
				st.set_uv(Vector2(rnd, 1.0))
				st.add_vertex(pts[3][q])

static func _potato(k: PrimKit, g: PrimKit) -> void:
	var skin := Color("b9793f")
	k.ball(skin, 0, 0.012, -0.05, 0.056, 0.046, 0.074).ball(skin.lightened(0.12), 0.012, 0.028, -0.07, 0.04, 0.034, 0.048)
	k.ball(Color("cfd6e2"), 0, -0.004, -0.028, 0.06, 0.045, 0.056) # foil
	for i: int in 7:
		var a: float = i * 0.9
		k.box(Color("eef2fa"), cos(a) * 0.05, sin(a) * 0.036, -0.05, 0.02, 0.012, 0.03, Vector3(0.4, a, a))
	g.box(Color("ff8a2a"), 0, 0.055, -0.066, 0.016, 0.012, 0.07).box(Color("ffd45a"), 0.016, 0.054, -0.06, 0.008, 0.01, 0.04).ball(Color("ffb03a"), -0.026, 0.044, -0.1, 0.009)

static func _bottle(k: PrimKit, g: PrimKit) -> void:
	var red := Color("e8402a")
	rod(k, red, Vector3(0, -0.02, 0.05), Vector3(0, 0.03, -0.11), 0.036, 0.034, 14)
	rod(k, Color("ffd24a"), Vector3(0, 0.03, -0.11), Vector3(0, 0.045, -0.165), 0.03, 0.007, 14)
	rod(k, Color("fff4dc"), Vector3(0, -0.006, 0.006), Vector3(0, 0.016, -0.064), 0.0375, 0.0365, 14)
	g.ball(Color("ff8a2a"), 0, 0.024, -0.03, 0.012, 0.03, 0.012).ball(Color("ff9a2a"), 0, 0.047, -0.172, 0.009)

static func _sun(k: PrimKit, g: PrimKit) -> void:
	g.ball(Color("ffb52e"), 0, 0.05, -0.08, 0.05)
	for i: int in 9:
		var a: float = i * TAU / 9.0
		rod(g, Color("ffe07a"), Vector3(cos(a) * 0.056, 0.05 + sin(a) * 0.056, -0.08), Vector3(cos(a) * 0.092, 0.05 + sin(a) * 0.092, -0.08), 0.014, 0.0, 5)
	k.ball(Color("3a2410"), -0.018, 0.062, -0.034, 0.007).ball(Color("3a2410"), 0.018, 0.062, -0.034, 0.007) # it has a face
	k.box(Color("3a2410"), 0, 0.04, -0.033, 0.026, 0.005, 0.006)

static func _lolly(k: PrimKit) -> void:
	k.box(Color("d9b27a"), 0, 0.0, 0.0, 0.018, 0.007, 0.1)
	k.box(Color("7fd8f2"), 0, 0.0, -0.105, 0.07, 0.03, 0.11).ball(Color("7fd8f2"), 0, 0.0, -0.16, 0.035, 0.015, 0.03)
	k.box(Color("d8f7ff"), 0, 0.0, -0.075, 0.072, 0.032, 0.022).box(Color("49b6dc"), 0.018, 0.015, -0.12, 0.008, 0.006, 0.075).box(Color("49b6dc"), -0.018, 0.015, -0.12, 0.008, 0.006, 0.075)
	k.ball(Color("ffffff"), 0.026, 0.004, -0.165, 0.016, 0.02, 0.016)

static func _snow(k: PrimKit) -> void:
	k.ball(Color("eef8ff"), 0, 0, 0, 1.0)
	for i: int in 26:
		var y: float = 1.0 - 2.0 * (i + 0.5) / 26.0
		var a: float = i * 2.4
		var r: float = sqrt(1.0 - y * y)
		var p := Vector3(cos(a) * r, y, sin(a) * r) * 0.9
		k.ball(Color("ffffff") if i % 3 else Color("bfe6f6"), p.x, p.y, p.z, 0.24 + 0.1 * (i % 2))
	k.ball(Color("20232f"), 0.3, 0.35, -0.95, 0.11).ball(Color("20232f"), -0.3, 0.35, -0.95, 0.11)
	rod(k, Color("ff8a2e"), Vector3(0, 0.12, -0.95), Vector3(0.04, 0.05, -1.5), 0.11, 0.0, 7)
	rod(k, Color("6b4630"), Vector3(0.8, 0.1, 0.0), Vector3(1.5, 0.6, -0.1), 0.05, 0.03, 5)
	rod(k, Color("6b4630"), Vector3(-0.8, 0.1, 0.0), Vector3(-1.5, 0.45, 0.2), 0.05, 0.03, 5)

static func _icicle(k: PrimKit, g: PrimKit) -> void:
	rod(k, Color("a9e8fb"), Vector3(0, 0, 0.12), Vector3(0, 0, -0.42), 0.03, 0.0, 6)
	rod(k, Color("e8fbff"), Vector3(0.014, 0.012, 0.1), Vector3(0.004, 0.002, -0.3), 0.016, 0.0, 5)
	rod(k, Color("6cc8ea"), Vector3(-0.012, -0.012, 0.12), Vector3(-0.004, 0.0, -0.22), 0.022, 0.0, 5)
	g.ball(Color("d8fbff"), 0, 0, -0.41, 0.005, 0.005, 0.03)

static func _skate(k: PrimKit) -> void:
	k.box(Color("4fc4ea"), 0, 0.03, 0.0, 0.05, 0.05, 0.12).box(Color("4fc4ea"), 0, 0.085, 0.03, 0.05, 0.08, 0.055).box(Color("ffffff"), 0, 0.128, 0.03, 0.056, 0.016, 0.062)
	k.box(Color("e4f3fb"), 0, -0.02, -0.01, 0.006, 0.03, 0.17).box(Color("ffffff"), 0, 0.045, -0.04, 0.054, 0.012, 0.02)

static func _plug(k: PrimKit, g: PrimKit) -> void:
	var y := Color("ffd22e")
	k.box(Color("2b2a3c"), 0, 0.0, -0.02, 0.062, 0.05, 0.05).box(y, 0, 0.0, -0.06, 0.074, 0.06, 0.04)
	rod(k, Color("2b2a3c"), Vector3(0, -0.004, 0.0), Vector3(0.01, -0.05, 0.1), 0.012)
	rod(k, Color("2b2a3c"), Vector3(0.01, -0.05, 0.1), Vector3(-0.05, -0.16, 0.18), 0.012)
	k.box(Color("d8dde6"), 0.018, 0, -0.1, 0.006, 0.018, 0.05).box(Color("d8dde6"), -0.018, 0, -0.1, 0.006, 0.018, 0.05)
	g.ball(Color("fff7b0"), 0.018, 0, -0.127, 0.008).ball(Color("fff7b0"), -0.018, 0, -0.127, 0.008)

static func _clapper(k: PrimKit) -> void:
	rod(k, Color("2b2a3c"), Vector3(0, -0.02, 0.05), Vector3(0, 0.02, -0.04), 0.012)
	for i: int in 3: # three plastic hands on a stick
		var c: Color = [Color("ff5a7a"), Color("ffd22e"), Color("4fc4ea")][i]
		var x: float = (i - 1) * 0.026
		k.box(c, x, 0.05, -0.09, 0.012, 0.075, 0.062, Vector3(-0.3, (1 - i) * 0.22, 0))
		for f: int in 4:
			k.box(c, x + (i - 1) * 0.008, 0.105, -0.07 - f * 0.017 - 0.02, 0.011, 0.045, 0.012, Vector3(-0.3, (1 - i) * 0.22, 0))

static func _ticket(k: PrimKit) -> void:
	k.box(Color("ffe14a"), 0, 0.03, -0.05, 0.06, 0.004, 0.11, Vector3(0.5, 0, 0)).box(Color("2b2a3c"), 0, 0.036, -0.045, 0.044, 0.004, 0.014, Vector3(0.5, 0, 0)).box(Color("2b2a3c"), 0, 0.045, -0.062, 0.044, 0.004, 0.008, Vector3(0.5, 0, 0))

static func _bulb(k: PrimKit, g: PrimKit) -> void:
	rod(k, Color("b9a06a"), Vector3(0, -0.01, 0.02), Vector3(0, 0.03, -0.03), 0.017, 0.02, 10)
	g.ball(Color("fff3c0"), 0, 0.066, -0.07, 0.037, 0.037, 0.04)
	rod(g, Color("ffe9a0"), Vector3(0, 0.03, -0.03), Vector3(0, 0.05, -0.05), 0.02, 0.03, 10)

static func _angel(k: PrimKit, g: PrimKit) -> void: # a plush one, about 0.2 tall
	k.ball(Color("fff4df"), 0, 0.03, -0.06, 0.042, 0.05, 0.038).ball(Color("ffd9b8"), 0, 0.1, -0.06, 0.036)
	k.ball(Color("ffb0c0"), 0.02, 0.092, -0.032, 0.009).ball(Color("ffb0c0"), -0.02, 0.092, -0.032, 0.009).ball(Color("2b2233"), 0.012, 0.104, -0.027, 0.005).ball(Color("2b2233"), -0.012, 0.104, -0.027, 0.005)
	for s: float in [-1.0, 1.0]:
		k.ball(Color("ffffff"), 0.06 * s, 0.062, -0.08, 0.034, 0.02, 0.008).ball(Color("e9f2ff"), 0.076 * s, 0.046, -0.08, 0.024, 0.014, 0.008)
	g.add(_torus(0.03, 0.005), Color("ffe48a"), Transform3D(Basis.IDENTITY, Vector3(0, 0.152, -0.06)))

static func _torus(r: float, thick: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = r - thick
	m.outer_radius = r + thick
	m.rings = 20
	m.ring_segments = 6
	return m

## 1 wide; scale it.
static func _anvil(k: PrimKit) -> void:
	var c := Color("35354a")
	k.box(c, 0, 0.1, 0, 0.62, 0.2, 0.44).box(c.lightened(0.06), 0, 0.3, 0, 0.36, 0.24, 0.26).box(c.lightened(0.12), 0, 0.53, 0, 0.74, 0.24, 0.36)
	k.box(Color("7d7d9c"), 0, 0.655, 0, 0.74, 0.02, 0.36)
	rod(k, c.lightened(0.12), Vector3(0.36, 0.56, 0), Vector3(0.74, 0.6, 0), 0.13, 0.02, 9)
	k.box(c.lightened(0.12), -0.42, 0.57, 0, 0.16, 0.14, 0.3)
	k.box(Color("f2efe4"), 0, 0.31, 0.135, 0.2, 0.12, 0.01).box(Color("f2efe4"), 0, 0.31, -0.135, 0.2, 0.12, 0.01) # how many tons is left to the reader

## A mallet as only cartoons have them. Handle from the origin up to y = 1, where the head sits across it; its face looks to -Z.
static func _mallet(k: PrimKit) -> void:
	var wood := Color("b5713a")
	rod(k, Color("e0b06a"), Vector3(0, -0.06, 0), Vector3(0, 1.0, 0), 0.034, 0.042, 10)
	rod(k, Color("d8433f"), Vector3(0, -0.07, 0), Vector3(0, 0.10, 0), 0.045, 0.045, 10)
	rod(k, wood, Vector3(0, 1, 0.24), Vector3(0, 1, -0.24), 0.265, 0.265, 18)
	for s: float in [-1.0, 1.0]:
		rod(k, wood.lightened(0.18), Vector3(0, 1, 0.24 * s), Vector3(0, 1, 0.315 * s), 0.285, 0.25, 18)
		rod(k, Color("ffce4a"), Vector3(0, 1, 0.13 * s), Vector3(0, 1, 0.19 * s), 0.282, 0.282, 18)
		rod(k, wood.lightened(0.34), Vector3(0, 1, 0.314 * s), Vector3(0, 1, 0.319 * s), 0.19, 0.19, 18)
		rod(k, wood.lightened(0.10), Vector3(0, 1, 0.318 * s), Vector3(0, 1, 0.323 * s), 0.11, 0.11, 14)
	rod(k, Color("e0b06a"), Vector3(0, 1.2, 0), Vector3(0, 1.31, 0), 0.05, 0.05, 10)

## The die that decides, held over the palm.
static func _die(k: PrimKit) -> void:
	var c := Vector3(0, 0.075, -0.07)
	k.box(Color("ff6fbe"), c.x, c.y, c.z, 0.088, 0.088, 0.088, Vector3(0.3, 0.5, 0.2))
	var b := Basis.from_euler(Vector3(0.3, 0.5, 0.2))
	for f: Array in [[Vector3.BACK, [Vector2.ZERO]], [Vector3.RIGHT, [Vector2(-1, -1), Vector2(1, 1)]], [Vector3.UP, [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)]],
			[Vector3.LEFT, [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1)]], [Vector3.FORWARD, [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2.ZERO]]]:
		var n: Vector3 = f[0]
		var u: Vector3 = n.cross(Vector3.UP if absf(n.y) < 0.5 else Vector3.RIGHT)
		var w: Vector3 = n.cross(u)
		for q: Vector2 in f[1]:
			var p: Vector3 = c + b * (n * 0.0445 + (u * q.x + w * q.y) * 0.022)
			k.ball(Color("fff8f0"), p.x, p.y, p.z, 0.0095)

## What comes out when nothing comes out: a stick, a white cloth, a face that is sorry.
static func _flag(k: PrimKit) -> void:
	rod(k, Color("c98b4a"), Vector3(0, -0.03, -0.05), Vector3(0, 0.235, -0.05), 0.006, 0.006, 7)
	k.ball(Color("ffce4a"), 0, 0.24, -0.05, 0.013)
	for i: int in 3:
		k.box(Color("fffaf0") if i % 2 == 0 else Color("f1e6d2"), 0.032 + i * 0.052, 0.172 - i * 0.010, -0.05 + 0.007 * (i % 2), 0.054, 0.105, 0.005, Vector3(0, 0.22 if i % 2 else -0.22, -0.10))
	for s: float in [-1.0, 1.0]:
		k.ball(Color("2a2638"), 0.080 + 0.024 * s, 0.182 - 0.003 * s, -0.038, 0.0075)
	for i: int in 3:
		k.box(Color("2a2638"), 0.080 + (i - 1) * 0.017, 0.140 - 0.006 * absf(i - 1.0), -0.037, 0.018, 0.0055, 0.004, Vector3(0, 0, -(i - 1) * 0.5))

static func _disc(k: PrimKit) -> void:
	rod(k, Color("ff8be0"), Vector3(0, 0.02, -0.1), Vector3(0, 0.026, -0.1), 0.1, 0.1, 22)
	rod(k, Color("0b0713"), Vector3(0, 0.024, -0.1), Vector3(0, 0.029, -0.1), 0.088, 0.088, 22)

static func _glovebox(k: PrimKit) -> void:
	k.box(Color("7a4fd0"), 0, 0.0, -0.03, 0.12, 0.11, 0.11).box(Color("ffd22e"), 0, 0.0, -0.087, 0.13, 0.12, 0.012).box(Color("5a35ad"), 0, 0.0, -0.09, 0.09, 0.08, 0.012)
	k.ball(Color("e23a4e"), 0, 0.004, -0.11, 0.045, 0.042, 0.04).ball(Color("e23a4e"), 0.036, 0.012, -0.1, 0.018, 0.024, 0.022)

## About 1 across, knuckles to -Z.
static func _glove(k: PrimKit) -> void:
	var c := Color("e23a4e")
	k.ball(c, 0, 0.0, -0.12, 0.46, 0.42, 0.44).ball(c.lightened(0.08), 0, 0.14, -0.26, 0.42, 0.3, 0.32).ball(c.darkened(0.08), 0.4, 0.06, -0.02, 0.18, 0.24, 0.3)
	rod(k, Color("f6efe0"), Vector3(0, 0, 0.18), Vector3(0, 0, 0.44), 0.3, 0.34, 14)
	rod(k, c.darkened(0.15), Vector3(0, 0, 0.42), Vector3(0, 0, 0.48), 0.36, 0.36, 14)
	k.ball(Color("ff8d98"), -0.16, 0.3, -0.36, 0.1, 0.05, 0.08)

static func _wand(k: PrimKit, g: PrimKit) -> void:
	rod(k, Color("35c2b0"), Vector3(0, -0.02, 0.05), Vector3(0, 0.03, -0.08), 0.008)
	k.add(_torus(0.05, 0.007), Color("35c2b0"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.35), Vector3(0, 0.075, -0.1)))
	g.add(_torus(0.036, 0.003), Color("b8ffe6"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.35), Vector3(0, 0.075, -0.1)))

## A riot door: 2.4 wide, 1.7 tall, standing at the origin, face to -Z.
static func _plate(k: PrimKit, g: PrimKit) -> void:
	var c := Color("35c2b0")
	for i: int in 5:
		var a: float = (i - 2) * 0.17
		k.box(c if i % 2 == 0 else c.lightened(0.14), sin(a) * 1.35 * 0.98, 0.95, (1.0 - cos(a)) * 1.3, 0.47, 1.5, 0.05, Vector3(0, -a, 0))
	k.box(Color("fff6dc"), 0, 1.02, -0.045, 0.16, 0.62, 0.03) # a big hand that says no
	for i: int in 4:
		k.box(Color("fff6dc"), -0.15 + i * 0.1, 1.42 - 0.02 * absf(i - 1.5), -0.045, 0.075, 0.34, 0.03)
	k.box(Color("fff6dc"), 0, 1.1, -0.045, 0.38, 0.32, 0.03).box(Color("fff6dc"), 0.26, 1.08, -0.045, 0.08, 0.26, 0.03, Vector3(0, 0, -0.6))
	g.box(Color("b8ffe6"), 0, 1.72, 0.03, 1.9, 0.035, 0.05).box(Color("b8ffe6"), 0, 0.19, 0.03, 1.9, 0.035, 0.05)

static func _racket(k: PrimKit) -> void:
	rod(k, Color("2b2a3c"), Vector3(0, -0.01, 0.06), Vector3(0, 0.03, -0.08), 0.013)
	k.add(_torus(0.085, 0.009), Color("35c2b0"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.1) * Basis.from_scale(Vector3(0.85, 1, 1.12)), Vector3(0, 0.115, -0.115)))
	for i: int in 5:
		k.box(Color("fff6dc"), -0.056 + i * 0.028, 0.115, -0.115, 0.003, 0.16 - 0.02 * absf(i - 2), 0.003).box(Color("fff6dc"), 0, 0.055 + i * 0.03, -0.115, 0.13 - 0.02 * absf(i - 2), 0.003, 0.003)

static func _safe(k: PrimKit) -> void:
	k.box(Color("56637a"), 0, 0.6, 0, 1.1, 1.2, 1.0).box(Color("8493ab"), 0, 0.62, 0.51, 0.94, 1.0, 0.06).box(Color("ffd24a"), 0.36, 0.62, 0.56, 0.05, 0.36, 0.05)
	k.ring(Color("ffd24a"), -0.06, 0.68, 0.57, 0.16, 0.03).ball(Color("ffd24a"), -0.06, 0.68, 0.57, 0.06)
	for s: Vector2 in [Vector2(-0.4, -0.35), Vector2(0.4, -0.35), Vector2(-0.4, 0.35), Vector2(0.4, 0.35)]:
		k.box(Color("3b4559"), s.x, -0.03, s.y, 0.16, 0.08, 0.16)

static func _fridge(k: PrimKit) -> void:
	k.box(Color("d9f2f7"), 0, 0.95, 0, 0.95, 1.9, 0.85).box(Color("f6fdff"), 0, 1.45, 0.45, 0.88, 0.75, 0.06).box(Color("f6fdff"), 0, 0.56, 0.45, 0.88, 0.95, 0.06)
	k.box(Color("7d8fa3"), -0.34, 1.42, 0.5, 0.05, 0.42, 0.05).box(Color("7d8fa3"), -0.34, 0.72, 0.5, 0.05, 0.42, 0.05)
	k.box(Color("ff7fb0"), 0.2, 1.55, 0.49, 0.12, 0.12, 0.02).box(Color("ffe14a"), 0.05, 1.32, 0.49, 0.16, 0.2, 0.012, Vector3(0, 0, 0.2))

static func _cow(k: PrimKit) -> void:
	var w := Color("fbf6ea")
	var b := Color("2c2836")
	k.box(w, 0, 0.95, 0, 0.68, 0.7, 1.35).box(b, 0.2, 1.08, 0.3, 0.32, 0.5, 0.46).box(b, -0.24, 0.98, -0.34, 0.26, 0.44, 0.4).ball(w, 0, 1.0, 0.68, 0.34, 0.36, 0.2)
	k.box(w, 0, 1.42, 0.92, 0.42, 0.4, 0.42).box(Color("ffb0b8"), 0, 1.3, 1.16, 0.44, 0.24, 0.16).box(b, 0.14, 1.5, 0.95, 0.18, 0.26, 0.4)
	for s: float in [-1.0, 1.0]:
		k.box(w, 0.24 * s, 0.32, 0.46, 0.17, 0.64, 0.17).box(w, 0.24 * s, 0.32, -0.46, 0.17, 0.64, 0.17).box(b, 0.24 * s, 0.06, 0.46, 0.18, 0.12, 0.18).box(b, 0.24 * s, 0.06, -0.46, 0.18, 0.12, 0.18)
		k.box(w.darkened(0.1), 0.32 * s, 1.5, 0.84, 0.22, 0.12, 0.08, Vector3(0, 0, -0.4 * s))
		k.ball(Color.WHITE, 0.12 * s, 1.5, 1.13, 0.07).ball(b, 0.12 * s, 1.5, 1.19, 0.035)
		rod(k, Color("e8d9a8"), Vector3(0.13 * s, 1.6, 0.9), Vector3(0.24 * s, 1.8, 0.9), 0.045, 0.01, 7)
	k.ball(Color("ffb0b8"), 0, 0.6, -0.3, 0.2, 0.13, 0.22)

static func _cloud(k: PrimKit) -> void: # 2 wide
	var c := Color("5a5f86")
	for p: Array in [[0.0, 0.0, 0.0, 0.62], [0.6, -0.08, 0.1, 0.45], [-0.62, -0.05, -0.05, 0.48], [0.25, 0.28, -0.1, 0.45], [-0.3, 0.24, 0.12, 0.42], [0.1, -0.05, 0.45, 0.4], [-0.1, -0.05, -0.48, 0.4], [1.0, -0.14, 0.0, 0.26], [-1.02, -0.12, 0.05, 0.28]]:
		k.ball(c.lightened(clampf(float(p[1]) * 0.5 + 0.08, 0.0, 0.3)), p[0], p[1], p[2], p[3], float(p[3]) * 0.72, p[3])
	k.ball(Color("fffbe0"), 0.24, 0.02, 0.6, 0.1).ball(Color("fffbe0"), -0.24, 0.02, 0.6, 0.1).ball(Color("1d1b30"), 0.24, -0.01, 0.69, 0.04).ball(Color("1d1b30"), -0.24, -0.01, 0.69, 0.04)
	k.box(Color("1d1b30"), 0.24, 0.13, 0.66, 0.22, 0.04, 0.05, Vector3(0, 0, 0.4)).box(Color("1d1b30"), -0.24, 0.13, 0.66, 0.22, 0.04, 0.05, Vector3(0, 0, -0.4))

## A paper hand, about 1 tall, flat side to -Z.
static func _palm(k: PrimKit) -> void:
	var c := Color("ffe14a")
	k.box(c, 0, -0.12, 0, 0.62, 0.56, 0.16).box(c.darkened(0.1), 0, -0.48, 0.0, 0.42, 0.22, 0.14).box(Color("fff6dc"), 0, -0.6, 0.0, 0.52, 0.12, 0.2)
	for i: int in 4:
		k.box(c.lightened(0.1 * (i % 2)), -0.235 + i * 0.157, 0.36 - 0.05 * absf(i - 1.4), 0, 0.135, 0.5, 0.15, Vector3(0, 0, 0.05 * (1.5 - i)))
	k.box(c, 0.4, 0.0, 0, 0.14, 0.4, 0.15, Vector3(0, 0, -0.6))

static func _letter(k: PrimKit) -> void:
	k.box(Color("fff6dc"), 0, 0, 0, 0.3, 0.2, 0.014).box(Color("d9c9a4"), 0.06, 0.045, 0, 0.16, 0.012, 0.02, Vector3(0, 0, -0.62)).box(Color("d9c9a4"), -0.06, 0.045, 0, 0.16, 0.012, 0.02, Vector3(0, 0, 0.62))
	k.ball(Color("e23a4e"), 0, 0.0, 0.0, 0.026, 0.026, 0.014).box(Color("35c2b0"), 0.11, 0.065, 0, 0.045, 0.045, 0.018)

## A double gold ring, radius 1, lying flat.
static func _hoop(k: PrimKit, g: PrimKit) -> void:
	g.add(_torus(1.0, 0.05), Color("ffd977"), Transform3D.IDENTITY)
	k.add(_torus(0.86, 0.022), Color("e6a93a"), Transform3D.IDENTITY)

## An icicle of 1.7 m, point to -Z.
static func _spear(k: PrimKit, g: PrimKit) -> void:
	rod(k, Color("7fd4ee"), Vector3(0, 0, 0.75), Vector3(0, 0, -0.95), 0.085, 0.0, 6)
	rod(k, Color("d8f7ff"), Vector3(0.04, 0.03, 0.7), Vector3(0.01, 0.005, -0.6), 0.045, 0.0, 5)
	rod(k, Color("4db4dc"), Vector3(-0.04, -0.03, 0.75), Vector3(-0.01, 0, -0.4), 0.06, 0.0, 5)
	k.ball(Color("eafcff"), 0, 0, 0.74, 0.1, 0.1, 0.07)
	g.ball(Color("e8feff"), 0, 0, -0.93, 0.012, 0.012, 0.06)

## The ring somebody stands in who gives it all back: arrows that point outwards.
static func _shell(k: PrimKit, g: PrimKit) -> void:
	g.add(_torus(1.0, 0.03), Color("62f0b4"), Transform3D.IDENTITY)
	for i: int in 8:
		var a: float = TAU * i / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		rod(k, Color("dcfff1"), d * 1.08 + Vector3.UP * 0.03, d * 1.34 + Vector3.UP * 0.03, 0.11, 0.0, 4)
