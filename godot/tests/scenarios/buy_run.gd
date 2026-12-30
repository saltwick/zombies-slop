extends Scenario
## Shopping the way a person does with a crowd at their heels: real keys and mouse, sprinting up to a station, looking at what I want, F once, turning away and
## running on. Prints for every purchase the seconds from being in reach to having it and the slowest I got. Then the same things through the page, as it was before.
## tools/run.sh --dev --scenario=buy_run --map=resort [--only=bench_tier,wash] [--zombies=65]

var keys := PlayKeys.new()
var menus: int = 0                    # frames of the round in which something wanted my keyboard or mouse
var frames_: int = 0
var watching: bool = false
var rows: Array[Array] = []
var per_px: float = 0.0
var got: Dictionary = {}              # event -> when it last came for me
var slow: float = INF

func options() -> Dictionary:
	return {"map": "resort", "seed": 5}

func _process(_dt: float) -> void:
	if not watching or ctx == null:
		return
	frames_ += 1
	if ctx.menu_open() or ctx.hud.wants_cursor() or not ctx.player.locked():
		menus += 1
	slow = minf(slow, Vector2(ctx.player.mover.vel.x, ctx.player.mover.vel.z).length())

func now() -> float:
	return Time.get_ticks_usec() * 1e-6

func run(_c: Ctx) -> void:
	add_child(keys)
	for k: String in ["learn", "tier", "mod", "ammo", "wash", "loot"]:
		ctx.on(k, func(e: Dictionary) -> void: if int(e.get("pid", ctx.my_id)) == ctx.my_id: got[k] = now())
	dev("god")
	dev("power")
	dev("doors")
	dev("points", {"n": 90000})
	dev("give", {"w": "ak"})
	await wait(1.2)
	dev("round", {"n": 11}) # the round after it brings the llama
	dev("spawn", {"ty": "walker", "n": int(Args.text("zombies", "65"))})
	await until(func() -> bool: return ctx.zombies.size() > 40, 8.0)
	var y: float = ctx.player.yaw
	keys.look(Vector2(100, 0))
	await wait(0.15)
	per_px = angle_difference(y, ctx.player.yaw) / 100.0
	watching = true
	for job: Array in [["altar_spell", "altar_c", 1, "learn"], ["tutor", "tutor", 0, "learn"], ["bench_tier", "bench0", 1, "tier"], ["bench_mod", "bench0", 3, "mod"],
			["bench_ammo", "bench0", 0, "ammo"], ["wash", "pap", -1, "wash"], ["gun_swap", "", -1, "loot"]]:
		if Args.has("only") and not Args.text("only").split(",").has(job[0]):
			continue
		await _one(job)
	watching = false
	keys.let_go()
	print("[buy] zombies %d, frames in the round %d, frames with a menu or a free mouse %d" % [ctx.zombies.size(), frames_, menus])
	check(menus == 0, "no menu and no free mouse in the whole round")
	for r: Array in rows:
		print("[buy] %-14s %5.2f s from in reach to having it, %5.2f s from the key, slowest %4.1f m/s, presses %d%s" % r)
		check(r[1] < 1.0 and r[3] > 1.0, "%s under a second and never standing" % r[0])
	await _before()

func _one(job: Array) -> void:
	var it: Dictionary = ctx.grid.items.get(job[1], {})
	if job[0] == "bench_ammo":
		keys.put("fire", true)
		await wait(0.6)
		keys.put("fire", false)
	var goal: Vector3
	var f: Vector3 = Vector3.FORWARD
	if it.is_empty():
		dev("give", {"w": "smg"})
		var room: Dictionary = ctx.grid.items["altar_c"]
		await tp(_floor(room["pos"] + room["facing"] * 5.0), room["yaw"])
		await wait(0.4)
		f = Vector3(-sin(ctx.player.yaw), 0, -cos(ctx.player.yaw)) * -1.0
		dev("offer", {"w": "shotgun"})
		await wait(0.9)
		for d: Dictionary in ctx.G["drops"]:
			if d["kind"] == "gun":
				goal = d["pos"] + Vector3.UP * 0.7
				job[1] = "gun:%d" % int(d["id"])
	else:
		f = it["facing"]
		goal = Spots.places(it, Spots.of(it, ctx.G, ctx.me, ctx.stats).size())[job[2]] if job[2] >= 0 else it["pos"] + Vector3.UP * 1.3
	var want: String = "%s#%d" % [job[1], job[2]] if job[2] >= 0 else str(job[1])
	var way: Vector3 = _open(goal + f * 1.3, f)
	await tp(_floor(goal + f * 1.3 + way * minf(6.5, _room(goal + f * 1.3, way) - 0.5)))
	_aim(goal, 1.0)
	await wait(0.15)
	keys.put("move_forward", true)
	keys.put("sprint", true)
	var t0: float = -1.0
	var t1: float = -1.0
	var end: float = now() + 4.0
	got.erase(job[3])
	var presses: int = keys.presses.get("interact", 0)
	while now() < end and not got.has(job[3]):
		_aim(goal, 0.3)
		if t0 < 0.0 and ctx.interact.target.get("id", "") == want:
			t0 = now()
			slow = INF
			await get_tree().create_timer(0.12).timeout # the eye has to see it
			t1 = now()
			keys.tap("interact")
			goal = goal - way * 12.0 if it.is_empty() else goal + f * 6.0 - (way - f * way.dot(f)) * 9.0 # straight on over it, or turn away at once
		await get_tree().process_frame
	var t2: float = got.get(job[3], INF)
	var past: float = now() + 0.7
	var slowest: float = slow
	while now() < past:
		_aim(goal, 0.3)
		await get_tree().process_frame
		if now() < past - 0.4: # after that I may well be at the next wall
			slowest = slow
	if job[0] == "bench_tier":
		await shot("after_" + job[0])
	rows.append([job[0], t2 - t0 if t0 > 0.0 else INF, t2 - t1, slowest, keys.presses.get("interact", 0) - presses, "" if t0 > 0.0 else "  NEVER IN REACH, target %s" % ctx.interact.target.get("id", "none")])
	keys.put("move_forward", false)
	keys.put("sprint", false)
	await wait(0.2)

func _floor(p: Vector3) -> Vector3:
	return Vector3(p.x, ctx.grid.floor_at(p), p.z)

## The way I come from: whichever slant in front of the thing has the most room.
func _open(from: Vector3, f: Vector3) -> Vector3:
	var best: Vector3 = f
	var most: float = 0.0
	for a: float in [0.5, -0.5, 0.8, -0.8, 0.2, -0.2, 1.0, -1.0, 1.4, -1.4]:
		var d: Vector3 = f.rotated(Vector3.UP, a)
		var l: float = _room(from, d)
		if l > most + 0.5:
			most = l
			best = d
	return best

## Metres of open floor that way, on the same storey.
func _room(from: Vector3, d: Vector3) -> float:
	var y: float = ctx.grid.floor_at(from)
	var l: float = ctx.grid.ray(Vector3(from.x, y + 0.7, from.z), d, 9.0)
	var at: float = 0.5
	while at < l and absf(ctx.grid.floor_at(from + d * at) - y) < 0.6:
		at += 0.25
	return minf(l, at)

func _aim(at: Vector3, share: float) -> void:
	var d: Vector3 = at - ctx.player.eye_pos()
	var turn: float = angle_difference(ctx.player.yaw, atan2(-d.x, -d.z))
	keys.look(Vector2(turn * share / per_px, 0))

## The old way, still there for the quiet: page open, mouse free, find the button, click, close it. As fast as a machine can point.
func _before() -> void:
	dev("break", {"n": 60})
	await until(func() -> bool: return Rules.quiet(ctx.G), 3.0)
	for job: Array in [["tutor", "up_quick", "learn"], ["bench0", "tier", "tier"]]:
		var it: Dictionary = ctx.grid.items[job[0]]
		await tp(_floor(it["pos"] + it["facing"] * 1.6))
		look_at(it["pos"] + Vector3.UP * 1.5)
		await wait(0.4)
		got.erase(job[2])
		var t: float = now()
		ctx.hud.open_shop(str(it["kind"]), it) # F did this at once before
		await wait(0.15)
		if not ctx.hud.shop.visible:
			print("[buy] the page is not there: quiet %s, G %s" % [Rules.quiet(ctx.G), [ctx.G["quiet"], ctx.G["inter"], ctx.G["left"], ctx.G.get("boss"), ctx.G["quest"].get("step")]])
			continue
		var b: Control = ctx.hud.shop.page.find_child(job[1], true, false)
		if b:
			await keys.click(b)
		await until(func() -> bool: return got.has(job[2]), 2.0)
		var have: float = now() - t
		await keys.tap("interact")
		await until(func() -> bool: return not ctx.menu_open() and ctx.player.locked(), 2.0)
		print("[buy] page %-8s bought %s after %.2f s, playing again after %.2f s, standing still all of it, mouse freed, keys: F, click, F (the hand needs about a second more to find the button)" % [job[0], got.has(job[2]), have, now() - t])
