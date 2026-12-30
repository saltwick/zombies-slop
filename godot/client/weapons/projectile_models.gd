class_name ProjectileModels
extends RefCounted
## What a projectile looks like. assets/models/arms/proj_<id>.glb when there is one, else shapes. Nose towards -Z.

static var _made: Dictionary = {}

static func make(w: String) -> Node3D:
	if Guns.def(w).has("toss"): # the gun itself, tumbling
		var hold := Node3D.new()
		hold.add_child(GunModels.make(w))
		return hold
	if not _made.has(w):
		_made[w] = _build(w)
	return (_made[w] as Node3D).duplicate()

static func _build(w: String) -> Node3D:
	var path: String = GunModels.ARMS + "proj_%s.glb" % w
	if ResourceLoader.exists(path):
		return (load(path) as PackedScene).instantiate()
	var root := Node3D.new()
	var k := PrimKit.new()
	var white := Color("fff4d9")
	var black := Color("1a1720")
	var lit: bool = true
	match w:
		"gust", "shrink", "hole":
			var c: Color = Projectiles.TRAIL[w]
			k.ball(Color("080312") if w == "hole" else c, 0, 0, 0, 0.12, 0.12, 0.15)
			for i: int in 3:
				k.ring(c, 0, 0, i * 0.09, 0.24 - i * 0.05, 0.019)
		"freezer":
			k.tube(Color("63faff"), 0, 0, -0.18, 0.12, 0.36, 0.0, 6).tube(Color("d5feff"), 0, 0, 0.09, 0.0, 0.18, 0.12, 6)
		"bees":
			k.ball(Color("ffbe21"), 0, 0, 0, 0.094, 0.094, 0.14).ball(black, 0, 0, 0, 0.101, 0.101, 0.05)
			for s: float in [-1.0, 1.0]:
				k.ball(white, s * 0.096, 0.08, 0, 0.078, 0.024, 0.09)
		"goose":
			lit = false
			k.ball(white, 0, 0, 0, 0.17, 0.14, 0.33).ball(white, 0, 0.15, -0.23, 0.067, 0.22, 0.065).ball(white, 0, 0.35, -0.25, 0.095, 0.1, 0.103).ball(Color("ff8a1b"), 0, 0.334, -0.371, 0.07, 0.033, 0.093)
			for s: float in [-1.0, 1.0]:
				k.ball(black, s * 0.084, 0.37, -0.285, 0.017)
				var wing := PrimKit.new().ball(white, s * 0.29, 0.01, 0.02, 0.32, 0.052, 0.15)
				for j: int in 4:
					wing.ball(black if j == 3 else white, s * (0.35 + j * 0.09), 0, 0.128, 0.061, 0.027, 0.163)
				root.add_child(wing.node(PrimKit.paint(), "wing_l" if s < 0.0 else "wing_r"))
		"seeker":
			lit = false
			k.tube(Color("545160"), 0, 0, 0, 0.079, 0.4).tube(Color("f93513"), 0, 0, -0.27, 0.079, 0.16, 0.01).ball(Color("ffc539"), 0, 0, 0.25, 0.065, 0.065, 0.16)
			for i: int in 4:
				k.box(Color("f93513"), sin(i * PI / 2.0) * 0.1, cos(i * PI / 2.0) * 0.1, 0.15, 0.012, 0.1, 0.12, Vector3(0, 0, -i * PI / 2.0))
		"raygun":
			k.ball(Color("aaff88"), 0, 0, 0, 0.09, 0.09, 0.16)
			for i: int in 3:
				k.ring(Color("38ff6a"), 0, 0, i * 0.18, 0.21 - i * 0.043, 0.018)
		"voidstaff":
			k.ball(Color("cd71ff"), 0, 0, 0, 0.216).ring(Color("883cff"), 0, 0, 0, 0.31, 0.018).ring(Color("883cff"), 0, 0, 0.1, 0.27, 0.014)
		"crossbow":
			k.tube(Color("dca051"), 0, 0, 0.16, 0.015, 0.54).tube(Color("29ffdf"), 0, 0, -0.16, 0.03, 0.12, 0.002).box(Color("29ffdf"), 0, 0, 0.4, 0.1, 0.012, 0.09)
		"grenade":
			lit = false
			k.ball(Color("536142"), 0, 0, 0, 0.075, 0.092, 0.075).box(Color("e7b731"), 0, 0.095, 0, 0.05, 0.04, 0.05).box(Color("8a929c"), 0.045, 0.06, 0, 0.012, 0.1, 0.03, Vector3(0, 0, -0.3)).ring(Color("8a929c"), -0.05, 0.1, 0, 0.022, 0.005)
			for i: int in 3:
				k.ring(Color("3f4a32"), 0, 0, 0, 0.074, 0.006) if i == 0 else k.box(Color("3f4a32"), 0, -0.035 + i * 0.03, 0, 0.152 - i * 0.012, 0.008, 0.1)
		_:
			k.ball(Color("ffd789"), 0, 0, 0, 0.06)
	root.add_child(k.node(PrimKit.paint(lit), "body"))
	return root

## The glowing ring over a boss's head: shoot here.
static func weak_spot() -> Node3D:
	var root := Node3D.new()
	root.add_child(PrimKit.new().ball(Color("ff643d"), 0, 0, 0, 0.48).ring(Color("ffce70"), 0, 0, 0, 0.61, 0.056).node(PrimKit.paint(true)))
	return root

static func forget() -> void:
	for model: Node in _made.values():
		model.free()
	_made.clear()
