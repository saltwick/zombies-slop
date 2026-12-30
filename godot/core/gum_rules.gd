class_name GumRules
extends RefCounted
## Elastic Pickle numbers and geometry shared by the sim (decides) and the client (aims, flies). Port of ../shared/gum.js.

static func cfg() -> Dictionary:
	return Data.t("gum")

## One pistol punch: one hit up to round 10, two up to round 20, then slowly behind the zombies.
static func base_damage(r: int, diff: RefCounted) -> float:
	var c: Dictionary = cfg()["rules"]
	r = maxi(1, r)
	var top: int = int(c["cap_round"])
	var hp: float = float(diff.call("zombie_hp", mini(r, top)))
	return hp * float(c["early_hp"] if r <= int(c["early_round"]) else c["late_hp"]) * pow(float(c["late_growth"]), maxi(0, r - top))

static func damage(attack: String, r: int, ty: String, max_hp: float, diff: RefCounted) -> float:
	var d: float = base_damage(r, diff) * float(cfg()[attack]["k"])
	var cap: Dictionary = cfg()["cap"]
	if cap.has(ty):
		d = minf(d * 0.75, max_hp * float(cap[ty][attack]))
	return maxf(1.0, roundf(d))

## How far a ray passes a standing body: x = metres down the ray, y = metres beside its middle line.
static func ray_body(o: Vector3, d: Vector3, feet: Vector3, h: float) -> Vector2:
	var w: Vector3 = o - feet - Vector3(0.0, 0.2, 0.0)
	var length: float = maxf(0.1, h - 0.4)
	var dot: float = d.dot(w)
	var den: float = 1.0 - d.y * d.y
	var s: float = clampf((w.y - d.y * dot) / den if den > 0.0001 else w.y, 0.0, length)
	var mid: Vector3 = feet + Vector3(0.0, 0.2 + s, 0.0)
	var t: float = maxf(0.0, d.dot(mid - o))
	return Vector2(t, (o + d * t - mid).length())

## Anything of the body in sight? Windows are open for fists (grid.ray), walls and closed doors are not.
static func sees(grid: MapGrid, o: Vector3, feet: Vector3, radius: float, h: float) -> bool:
	for k: float in [0.55, 0.85, 0.25]:
		var v: Vector3 = feet + Vector3(0.0, h * k, 0.0) - o
		var d: float = maxf(0.01, v.length())
		var want: float = maxf(0.0, d - radius - 0.1)
		if want <= 0.0 or grid.ray(o, v / d, want) >= want:
			return true
	return false

## Is this body where the attack can reach? slack = metres forgiven for lag (sim).
static func in_reach(attack: String, o: Vector3, d: Vector3, feet: Vector3, radius: float, h: float, slack: float = 0.0) -> bool:
	var a: Dictionary = cfg()[attack]
	var reach: float = float(a["range"])
	if attack == "pistol":
		var rb: Vector2 = ray_body(o, d, feet, h)
		return rb.x <= reach + radius + slack and rb.y <= radius + float(a["pad"]) + slack
	var v := Vector3(feet.x - o.x, clampf(o.y - feet.y, h * 0.3, h * 0.9) + feet.y - o.y, feet.z - o.z)
	var length: float = v.length()
	if length > reach + radius + slack:
		return false
	if length < radius + 0.9:
		return v.x * d.x + v.z * d.z > -0.6 - slack
	return acos(clampf(v.dot(d) / length, -1.0, 1.0)) <= float(a["angle"]) + atan2(radius * 0.7 + slack * 0.5, length)

## Bazooka at a wall or a ledge: where the hands hold on and how you fly there. {} = nothing to grab.
## {at, dist, ledge, wall, time, to, vel}
static func rocket_plan(grid: MapGrid, eye: Vector3, d: Vector3, feet_y: float, gravity: float = 18.0) -> Dictionary:
	var k: Dictionary = cfg()["rocket"]
	var hit: Dictionary = grid.ray_hit(eye, d, float(k["range"]))
	if hit.is_empty():
		return {}
	var l: float = float(hit["dist"])
	if l >= float(k["range"]) or l < float(k["min"]) or absf((hit["normal"] as Vector3).y) >= 0.5:
		return {} # too near, too far, or plain floor or ceiling
	var at: Vector3 = eye + d * l
	var u := Vector3(d.x, 0.0, d.z).normalized()
	var to := Vector3(at.x - u.x * 0.75, at.y - 1.0, at.z - u.z * 0.75)
	var ledge: bool = false
	var probe := Vector3(at.x + u.x * 0.75, at.y + 3.0, at.z + u.z * 0.75)
	if grid.node_at(probe) >= 0:
		var top: float = grid.floor_at(probe, 0.0)
		if top - at.y < 3.0 and top >= at.y - 0.05:
			ledge = true
			to = Vector3(probe.x, top + 0.55, probe.z)
	var m := Vector3(to.x - eye.x, to.y - feet_y, to.z - eye.z)
	var h: float = Vector2(m.x, m.z).length()
	var up: float = float(k["up"])
	var t: float = maxf(0.18, m.length() / float(k["speed"]))
	while m.y / t + gravity * t / 2.0 > up and t < 0.9 and m.y / (t * 1.05) + gravity * t * 0.525 < m.y / t + gravity * t / 2.0:
		t *= 1.05
	var v: float = minf(float(k["flat"]), h / t)
	var vel := Vector3(m.x / h * v if h > 0.01 else 0.0, clampf(m.y / t + gravity * t / 2.0, 2.5, up), m.z / h * v if h > 0.01 else 0.0)
	return {"at": at, "dist": l, "ledge": ledge, "wall": not ledge, "time": t, "to": to, "vel": vel}
