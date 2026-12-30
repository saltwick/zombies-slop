extends Scenario
## Films effects from the same spot, with the same crowd and the same cue (0.2 s) as the rig that films the browser game, for docs/EFFECTS.md.
## --only=card_bill,boom_grenade,...  --out=/dir (a folder per effect, 30 jpg a second)  --look=dark works as always.

const SPOT := Vector3(52.9, 0.0, 35.7)
const YAW := 1.8
var _yaw := YAW
const FPS := 30.0

var out: String = ""

func options() -> Dictionary:
	return {"map": "classic", "seed": 14, "round": 6}

func run(_c: Ctx) -> void:
	out = Args.text("out", ProjectSettings.globalize_path("res://.shots/effects/raw"))
	for l: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not ctx.fx.is_ancestor_of(l): # the glare of the big ones is part of the effect
			(l as CanvasLayer).visible = false
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for c: String in ["god", "points", "doors", "power", "killall"]:
		if c == "doors" and Args.text("only").split(",").has("door"):
			continue
		dev(c)
	dev("calm", {"on": true})
	Settings.values["fov"] = rad_to_deg(2.0 * atan(tan(deg_to_rad(40.0)) * 16.0 / 9.0)) # the browser game: 80 degrees upright
	if Args.has("flashes"):
		Settings.values["flashes"] = float(Args.text("flashes"))
		Settings.changed.emit("flashes")
	await wait(1.5)
	await tp(SPOT, _yaw)
	for id: String in Args.text("only", "card_bill,boom_grenade").split(","):
		# Look past the drain for the long shots. Its raised lid hides feet at 15 m.
		_yaw = 1.41 if id in ["far", "distant"] else YAW
		var kind: String = id.get_slice("_", 0)
		if kind == "card":
			await _card(id.trim_prefix("card_"))
		elif kind == "boom":
			await _boom(id, id.trim_prefix("boom_"))
		elif kind == "gun":
			await _gun(id.trim_prefix("gun_"))
		elif has_method("_" + id):
			await call("_" + id)
		else:
			check(false, "no effect called " + id)

func _fwd(m: float, side: float = 0.0) -> Vector3:
	return SPOT + Vector3(-sin(_yaw), 0.0, -cos(_yaw)) * m + Vector3(cos(_yaw), 0.0, -sin(_yaw)) * side

func _pose(pitch: float) -> void:
	ctx.player.yaw = _yaw
	ctx.player.pitch = pitch

func _hold(id: String, pap: bool = false) -> void:
	if ctx.weapons.current != id:
		dev("weapon", {"w": id, "tier": 3, "pap": pap})
		check(await until(func() -> bool: return ctx.weapons.current == id, 4.0), "got " + id)
		await wait(1.0)

func _crowd(n: int, near: float = 5.0, ty: String = "walker") -> void:
	dev("killall")
	await wait(0.4)
	await tp(SPOT, _yaw)
	dev("freeze", {"on": false})
	for i: int in n:
		dev("spawn", {"n": 1, "ty": ty, "pos": _fwd(near + 1.6 * int(i / 3), (i % 3 - 1) * 1.8 + 0.4 * (i % 2))})
	await wait(1.1 if n > 0 else 0.2) # out of the ground
	dev("freeze", {"on": true})
	await until(func() -> bool: return ctx.zombies.size() >= n, 2.0)
	await wait(3.2 if n > 0 else 0.6) # the goo of the last crowd is gone

func _roll(id: String, secs: float, go: Callable) -> void:
	var got: Array[Image] = []
	var t0: int = Time.get_ticks_msec()
	var gone: bool = false
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		await RenderingServer.frame_post_draw
		var t: float = (Time.get_ticks_msec() - t0) * 0.001
		if not gone and t >= 0.2:
			gone = true
			go.call()
		if t * FPS >= got.size():
			var img: Image = get_viewport().get_texture().get_image()
			while t * FPS >= got.size():
				got.append(img)
	var dir: String = out.path_join(id)
	DirAccess.make_dir_recursive_absolute(dir)
	Trail.mark("saving effects film " + id)
	var jobs: int = WorkerThreadPool.add_group_task(func(i: int) -> void: got[i].duplicate().save_jpg(dir.path_join("%03d.jpg" % i), 0.92), got.size(), 6)
	WorkerThreadPool.wait_for_group_task_completion(jobs)
	print("[scenario] film %s: %d frames" % [id, got.size()])

# ---- the deck ----
const CARDS := { # seconds, pitch, how many, how near
	"bunny": [3.0, -0.06, 9, 6.0], "debt": [3.0, -0.02, 9, 5.0], "clamp": [2.6, -0.02, 9, 5.0], "nurse": [3.0, -0.02, 9, 5.0], "bill": [2.8, 0.06, 9, 6.0],
	"moth": [4.0, -0.02, 9, 5.0], "kettle": [4.0, 0.1, 9, 5.0], "gary": [5.0, 0.06, 12, 6.0], "rent": [5.5, 0.1, 12, 7.0]}

func _card(id: String) -> void:
	if id == "mat": # what lives under it
		await _hold("pistol")
		await _crowd(6, 6.0)
		_pose(-0.12)
		await _roll("card_mat", 2.6, func() -> void:
			_kill_near(_fwd(5.0), 5.0, "boom")
			ctx.emit("cfx", {"a": "snap", "id": 1, "pid": -1, "pos": _fwd(5.0), "r": 5.0}))
		return
	await _hold("cards")
	var c: Array = CARDS[id]
	await _crowd(c[2], c[3])
	dev("card", {"l": [id], "free": true})
	_pose(c[1])
	await wait(0.3)
	if Args.has("stage-cards") and id in ["debt", "gary", "rent"]:
		await _roll("card_" + id, c[0], _stage_card.bind(id))
	else:
		await _roll("card_" + id, c[0], func() -> void: press("fire"))

## Compare the visuals independently of deck order, sacrifices and damage.
func _stage_card(id: String) -> void:
	ctx.emit("card_local", {"c": id, "trap": false, "under": false})
	ctx.emit("card", {"pid": ctx.my_id, "c": id, "i": 0, "w": 0.0, "left": 5})
	if id == "gary":
		ctx.emit("cfx", {"a": id, "pid": ctx.my_id, "pos": ctx.player.eye_pos(), "yaw": _yaw, "dir": 1, "c": 9.0, "dur": Data.row("cards", id)["dur"]})
	elif id == "rent":
		ctx.emit("cfx", {"a": id, "pid": ctx.my_id, "pos": _fwd(9.4), "yaw": _yaw, "h": 9.0, "wait": Data.row("cards", id)["wait"]})

## The picture of a death, at once; the server's word comes later, with killall.
func _kill_near(at: Vector3, r: float, how: String) -> void:
	for z: ZView in ctx.zombies.values().duplicate():
		if z.pos.distance_to(at) < r:
			ctx.emit("zdie", {"id": z.id, "ty": z.type, "pos": z.pos, "how": how, "dir": (z.pos - at).normalized()})

# ---- explosions ----
func _boom(id: String, w: String) -> void:
	await _hold("pistol")
	await _crowd(9, 6.0)
	_pose(-0.05)
	var r: float = {"grenade": 5.0, "raygun": 3.0, "voidstaff": 3.4, "goose": 5.0, "yeet": 4.5, "crossbow": 3.0, "seeker": 4.0}.get(w, 4.0)
	await _roll(id, 2.0, func() -> void:
		_kill_near(_fwd(8.0), 9.0, "boom")
		ctx.emit("boom", {"pos": _fwd(8.0) + Vector3(0, 0.6, 0), "w": w, "r": r, "by": 0}))

# ---- guns ----
const GUNS := {"pistol": [2.0, 0.06], "shotgun": [2.0, 0.06], "ak": [2.0, 1.2], "raygun": [2.0, 0.06], "voidstaff": [2.0, 0.06], "violet": [3.0, 1.9], "gust": [2.0, 0.06],
	"freezer": [2.2, 0.06], "shrink": [2.0, 0.06], "hole": [5.0, 0.06], "bees": [3.6, 0.06], "goose": [2.4, 0.06]}

func _gun(id: String) -> void:
	await _hold(id)
	await _crowd(9, 5.0)
	_pose(-0.1) # into the crowd, not over it
	await wait(0.3)
	var g: Array = GUNS.get(id, [2.0, 0.06])
	await _roll("gun_" + id, g[0], func() -> void: press("fire", g[1]))

# ---- the rest ----
func _chain() -> void:
	await _hold("pistol")
	await _crowd(9, 5.0)
	_pose(-0.02)
	await _roll("chain", 2.0, func() -> void:
		var pts: Array = [_fwd(0.6, 0.3) + Vector3(0, 1.4, 0)]
		for i: int in 7:
			pts.append(_fwd(5.0 + 1.6 * int(i / 3), (i % 3 - 1) * 1.8 + 0.4 * (i % 2)) + Vector3(0, 1.1, 0))
		ctx.emit("chain", {"pts": pts, "look": ""})) # the event the game sends, client/abilities/lightning.gd draws it

func _nuke() -> void:
	await _hold("pistol")
	await _crowd(12, 5.0)
	_pose(0.0)
	await _roll("nuke", 2.6, func() -> void:
		_kill_near(SPOT, 60.0, "nuke")
		ctx.emit("powerup", {"kind": "nuke", "by": ctx.my_id}))

func _empty(id: String, secs: float, pitch: float, kind: String, e: Dictionary) -> void:
	await _hold("pistol")
	await _crowd(0)
	_pose(pitch)
	await _roll(id, secs, func() -> void: ctx.emit(kind, e))

func _powerup() -> void:
	await _empty("powerup", 2.0, -0.2, "powerup", {"kind": "double", "by": ctx.my_id})

func _slam() -> void:
	await _empty("slam", 2.6, -0.12, "slam", {"pos": _fwd(7.0), "r": 5.0, "dur": 1.0})

func _spit() -> void:
	await _empty("spit", 2.2, -0.12, "spit", {"from": _fwd(12.0, 2.0) + Vector3(0, 1.6, 0), "to": _fwd(5.0), "dur": 0.8, "t": 0.8})

func _poweron() -> void:
	await _hold("pistol")
	await _crowd(0)
	_pose(0.0)
	await _roll("poweron", 2.2, func() -> void:
		var moments: Node = ctx.fx.get_node_or_null("Moments")
		if moments: # the lever itself is behind a wall from here
			moments.lever(_fwd(7.0))
		else:
			ctx.emit("poweron", {"by": ctx.my_id}))

## The shared pieces on their own.
func _bolt() -> void:
	await _hold("pistol")
	await _crowd(6, 6.0)
	_pose(0.04)
	await _roll("bolt", 1.6, func() -> void:
		ctx.fx.lightning(_fwd(8.0, -1.0) + Vector3(0, 7, 0), _fwd(8.0, -1.0) + Vector3(0, 0.6, 0), Color("ffd23f"), {"lead": 0.08, "hit": true, "width": 0.2})
		ctx.fx.lightning(_fwd(1.0, 0.3) + Vector3(0, 1.3, 0), _fwd(7.0, 2.0) + Vector3(0, 1.1, 0), Color("a155ff"), {"width": 0.075, "branches": 4}))

## Somebody else arrives or gets up, seven steps away.
func _pillar(id: String, c: Color) -> void:
	await _hold("pistol")
	await _crowd(0)
	_pose(-0.05)
	await _roll(id, 2.0, func() -> void: ctx.fx.pillar(_fwd(6.0), c))

func _tp() -> void:
	await _pillar("tp", Color("a155ff"))

func _revived() -> void:
	await _pillar("revived", Color("55ff99"))

func _big_death(id: String, ty: String) -> void:
	await _hold("pistol")
	await _crowd(1, 9.0, ty)
	_pose(0.12)
	await wait(2.0)
	await _roll(id, 3.6, func() -> void: _kill_near(SPOT, 60.0, "gun"))

func _boss_dies() -> void:
	await _big_death("boss_dies", "boss")

func _llama_dies() -> void:
	await _big_death("llama_dies", "llama")

func _gunbreak() -> void:
	await _hold("ak")
	await _crowd(0)
	_pose(-0.05)
	await _roll("gunbreak", 2.0, func() -> void: ctx.emit("gunbreak", {"pid": ctx.my_id, "w": "ak", "shots": 0}))

# Second pass. Keep the targets alive behind the smoke. The crowded shots deliberately bypass damage.
func _smoke(distance: float, count: int, id: String) -> void:
	await _hold("pistol")
	await _crowd(9, distance + 2.0)
	_pose(-0.06)
	await _roll(id, 2.3, func() -> void:
		for i: int in count:
			ctx.emit("boom", {"pos": _fwd(distance, (i - 1) * 1.5 if count > 1 else 0.0) + Vector3.UP * 0.6, "w": "grenade", "r": 5.0, "by": 0})
			if i < count - 1:
				await wait(0.18))

func _near() -> void:
	await _smoke(4.0, 1, "near")

func _middle() -> void:
	await _smoke(8.0, 1, "middle")

func _far() -> void:
	await _smoke(15.0, 1, "far")

func _three() -> void:
	await _smoke(8.0, 3, "three")

func _distant() -> void:
	await _empty("distant", 2.3, -0.03, "spit", {"from": _fwd(15.0, -4.0) + Vector3.UP * 1.6, "to": _fwd(15.0), "dur": 0.65})

func _burns() -> void:
	var round_before: int = ctx.G.round
	dev("calm", {"on": false})
	dev("round", {"n": 35}) # keep the walkers alive through a real shot
	dev("calm", {"on": true})
	await _hold("violet")
	await _crowd(3, 4.0)
	_pose(-0.14)
	await _roll("burns", 3.0, func() -> void:
		dev("status", {"id": "burning", "secs": 5.0})
		await wait(0.3)
		ctx.send({"t": "flame", "d": ctx.player.eye_pos().direction_to(_fwd(4.0, 1.8) + Vector3.UP)}))
	dev("calm", {"on": false})
	dev("round", {"n": round_before})
	dev("calm", {"on": true})

func _blood() -> void:
	await _hold("pistol")
	await _crowd(3, 3.0)
	_pose(-0.29)
	await _roll("blood", 3.3, func() -> void:
		_kill_near(_fwd(3.0, 0.4), 1.25, "boom")
		_kill_near(SPOT, 20.0, "gun"))

func _knife() -> void:
	await _hold("pistol")
	await _crowd(0)
	_pose(-0.13)
	await _roll("knife", 3.0, func() -> void:
		press("melee")
		await wait(0.8)
		press("slot4")
		await wait(0.8)
		press("fire"))

func _monster() -> void:
	await _hold("pistol")
	await _crowd(1, 9.0, "boss")
	_pose(0.12)
	await wait(1.0)

func _heart() -> void:
	await _monster()
	dev("spawn", {"ty": "heart", "pos": _fwd(5.0, -2.0)})
	await wait(1.4)
	await _roll("heart", 3.1, func() -> void:
		await wait(1.2)
		_kill_near(_fwd(5.0, -2.0), 1.5, "gun")
		ctx.emit("boss", {"a": "shieldoff"}))

func _scream() -> void:
	await _monster()
	await _roll("scream", 3.3, func() -> void:
		ctx.emit("boss", {"a": "scream", "wait": 0.9})
		await wait(0.9)
		for i: int in 3:
			dev("spawn", {"ty": "runner", "pos": _fwd(5.0, (i - 1) * 1.8)}))

func _rot() -> void:
	await _monster()
	await _roll("rot", 6.7, func() -> void: ctx.emit("boss", {"a": "stage", "n": 2, "dur": 6.0}))

func _death() -> void:
	await _monster()
	await _roll("death", 7.6, func() -> void:
		ctx.emit("boss", {"a": "die", "dur": 5.0})
		await wait(5.0)
		_kill_near(SPOT, 60.0, "gun"))

func _door() -> void:
	await tp(Vector3(44, 0, 60), 0.0)
	await _roll("door", 2.3, func() -> void: dev("doors"))

func _boards() -> void:
	await tp(Vector3(38, 0, 59), PI / 2)
	ctx.player.pitch = -0.13
	await _roll("boards", 2.4, func() -> void:
		ctx.emit("board", {"id": "w1", "n": 2})
		await wait(1.1)
		ctx.emit("board", {"id": "w1", "n": 6}))

func _prop(id: String) -> void:
	var it: Dictionary = ctx.grid.items[id]
	var p: Vector3 = it["pos"]
	await tp(p + Player.facing_of(it) * (2.8 if id == "portal" else 4.0))
	look_at(p + Vector3.UP * 1.1)
	await wait(0.35)

func _rune() -> void:
	var spot: Dictionary = ctx.grid.quest["runes"][5]
	await tp(spot["pos"] + Vector3.RIGHT * 3.6, PI / 2)
	ctx.player.pitch = -0.26
	ctx.G["runes"] = [spot]
	ctx.emit("g", ctx.G)
	await _roll("rune", 1.7, func() -> void: ctx.emit("rune", {"id": spot["id"], "by": ctx.my_id}))

func _quest() -> void:
	await _prop("shrine")
	await _roll("quest", 3.3, func() -> void:
		dev("quest", {"n": 2})
		await wait(1.0)
		for i: int in 4:
			ctx.emit("soul", {"from": ctx.player.pos + Vector3(-2 + i, 0, -1)})
		await wait(1.0)
		dev("quest", {"n": 3}))

func _dial() -> void:
	await _prop("dial0")
	await _roll("dial", 1.6, func() -> void: ctx.emit("dial", {"i": 0}))

func _portal() -> void:
	await _prop("portal")
	await _roll("portal", 2.4, func() -> void: dev("quest", {"n": 4}))

func _win() -> void:
	await _empty("win", 2.5, -0.06, "win", {})
