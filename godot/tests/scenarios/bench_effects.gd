extends "res://tests/scenarios/bench_fight.gd"
## The fight of bench_fight.gd with the effects of eight busy players on top: grenades, power bills, tracers, impacts, rings. Only things every version of
## client/fx can do, so that two versions can be compared. --calm: the same fight without them. Arguments as in bench_fight.gd, always without magic.

const GUNS := ["grenade", "raygun", "voidstaff", "goose", "yeet"]
var _t_boom: int
var _t_bill: int
var _t_shot: int
var _t_ring: int
var _dice := RandomNumberGenerator.new()
var _calm := false

func _prepare() -> void:
	_calm = Args.has("calm")
	_dice.seed = 3
	await super()

func _spot() -> Vector3:
	return _spots[_dice.randi_range(0, _spots.size() - 1)]

func _drive(now: int) -> void:
	super(now)
	_effects(now)

func _effects(now: int) -> void:
	if _calm:
		return
	if now >= _t_boom: # ten a second
		_t_boom = now + 100000
		ctx.emit("boom", {"pos": _spot() + Vector3.UP * 0.5, "w": GUNS[_dice.randi_range(0, 4)], "r": 4.0, "by": 99})
	if now >= _t_bill:
		_t_bill = now + 1500000
		var pts: Array = []
		for i: int in 8:
			pts.append(_spot() + Vector3.UP)
		ctx.emit("cfx", {"a": "bill", "pid": ctx.my_id, "pts": pts})
	if now >= _t_shot: # seven more guns
		_t_shot = now + 14000
		var a := _spot() + Vector3.UP * 1.4
		var b := _spot() + Vector3.UP
		ctx.fx.muzzle(a)
		ctx.fx.tracer(a, b)
		ctx.fx.blood(b, (b - a).normalized(), 6)
		ctx.fx.burst(b, Color("ffd9a0"), 5, 3.0, 0.06)
	if now >= _t_ring:
		_t_ring = now + 300000
		ctx.fx.shockwave(_spot(), 5.0)
		ctx.fx.smoke(_spot(), Color("9a90b0"), 8)

## --pairs: the camera stands still and the effects go on and off every 1.5 seconds, so the difference is what they cost and nothing else.
func run(c: Ctx) -> void:
	if not Args.has("pairs"):
		await super(c)
		return
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	await _prepare()
	hold("fire", false)
	_calm = true
	var cam := get_viewport().get_camera_3d()
	var seen := PackedVector3Array()
	for p: Vector3 in _spots: # everything goes off in sight
		if cam.is_position_in_frustum(p + Vector3.UP) and p.distance_to(cam.global_position) > 5.0:
			seen.append(p)
	check(seen.size() > 5, "%d places in view" % seen.size())
	_spots = seen
	RenderingServer.frame_pre_draw.connect(_before_draw)
	var sums := [[], []]
	var costs := [[], []]
	var start := Time.get_ticks_usec()
	var secs := Args.num("bench-secs", 24)
	var picture := Args.text("picture")
	while true:
		var t := (Time.get_ticks_usec() - start) * 1e-6
		if t > secs:
			break
		var on := int(t / 1.5) % 2
		_pre = Time.get_ticks_usec()
		_calm = on == 0
		_effects(_pre)
		await get_tree().process_frame
		if picture != "" and on == 1 and fmod(t, 1.5) > 1.2:
			await shot(picture)
			picture = ""
			continue
		if fmod(t, 1.5) > 0.75: # the last ones are gone, the new ones are in full swing
			sums[on].append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			costs[on].append(_main * 0.001)
	var out: Array = []
	for set: Array in [sums, costs]:
		for part: Array in set:
			part.sort()
			out.append(part[part.size() / 2])
	print("[fight] pairs quality=%s gpu off=%.3f on=%.3f extra=%.3f | main off=%.3f on=%.3f extra=%.3f frames=%d" % [Settings.value("quality"), out[0], out[1], out[1] - out[0], out[2], out[3], out[3] - out[2], sums[0].size() + sums[1].size()])
