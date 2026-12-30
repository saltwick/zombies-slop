extends Scenario
## Teammates in every pose, as a player sees them. Bodies of my own that the server does not know: --only=poses|moves|cost.

var _own: Dictionary[int, PView] = {}
var _speed: Dictionary[int, Vector3] = {}
var _keep: Dictionary[int, Callable] = {}

func options() -> Dictionary:
	return {"map": "classic", "seed": 5}

func part(id: String) -> bool:
	return not Args.has("only") or Args.text("only") == id

func add(i: int, at: Vector3, yaw: float, weapon: String = "ak") -> PView:
	var q := PView.new()
	q.id = 200 + i
	q.pos = at
	q.p0 = at
	q.p1 = at
	q.yaw = yaw
	q.y0 = yaw
	q.y1 = yaw
	q.weapon = weapon if Data.t("weapons").has(weapon) else "pistol"
	_own[q.id] = q
	return q

func clear() -> void:
	for id: int in _own:
		ctx.emit("player_gone", {"q": _own[id]})
		ctx.players.erase(id)
	_own.clear()
	_speed.clear()
	_keep.clear()

func flag(q: PView, names: Array) -> void:
	q.flags = 0
	for n: String in names:
		q.flags |= int(E.F[n])

## Sits right behind EntitySync: the sync forgets whom the server does not list, so my people are only there in between.
class Feed extends Node:
	var fn: Callable
	func _process(dt: float) -> void:
		fn.call(dt)

func _feed(dt: float) -> void:
	for id: int in _own:
		ctx.players[id] = _own[id]
		_sync._move_player(_own[id], 1.0, dt)

var _sync: EntitySync

func _process(dt: float) -> void:
	if ctx:
		for id: int in _own:
			ctx.players.erase(id)
	for id: int in _speed:
		_own[id].p1 += _speed[id] * dt
		_own[id].p0 = _own[id].p1
	for id: int in _keep:
		_keep[id].call(_own[id])

func run(_c: Ctx) -> void:
	process_priority = -100
	for n: Node in get_tree().root.find_children("*", "", true, false):
		if n is EntitySync:
			_sync = n
	var f := Feed.new()
	f.fn = _feed
	_sync.add_sibling(f)
	dev("god")
	dev("freeze", {"on": true})
	await wait(0.6)
	var here: Vector3 = ctx.player.pos + Vector3(0.6, 0.0, 2.2)
	here.y = ctx.grid.floor_at(here)
	if ctx.hud:
		ctx.hud.visible = false
	if ctx.weapons:
		ctx.weapons.set_process(false)
		ctx.weapons.view.visible = false
		ctx.weapons.view.set_process(false)
	ctx.player.free_cam = true
	if part("poses"):
		await poses(here)
	if part("moves"):
		await moves(here)
	if part("cost"):
		await cost(here)

func film(at: Vector3, far: float = 3.6, high: float = 1.5) -> void:
	ctx.camera.look_at_from_position(at + Vector3(0.0, high, -far), at + Vector3(0.0, 0.85, 0.0))

func poses(at: Vector3) -> void:
	var sets: Dictionary = {
		"a": [["idle", []], ["ads", ["ADS"]], ["reload", ["RELOAD"]], ["up", []], ["lowlook", []], ["down", ["DOWN"]]],
		"b": [["wave", []], ["point", []], ["honk", []], ["dance", []], ["dance", []], ["victory", []]],
		"c": [["slash", []], ["throw", []], ["cast_throw", []], ["cast_push", []], ["fists", []], ["block", ["BLOCK"]]],
		"d": [["slide", ["SLIDE"]], ["air", ["AIR"]], ["revive", []], ["sit", ["SIT"]], ["ride", []], ["dead", []]],
	}
	for s: String in sets:
		clear()
		var rows: Array = sets[s]
		for i: int in rows.size():
			var what: String = rows[i][0]
			var q: PView = add(i, at + Vector3((2.5 - i) * 1.15, 0.0, 0.0), 0.0, ["ak", "pistol", "shotgun", "smg", "sniper", "lmg"][i] if what != "block" else "shield")
			q.t0 = {"up": 0.9, "lowlook": -0.8}.get(what, 0.0)
			q.t1 = q.t0
			flag(q, rows[i][1])
			q.ride = 1.0 if what == "ride" else 0.0
			q.bank = 0.25
			q.hands = PView.H.FISTS if what == "fists" else PView.H.GUN
			q.punch_r = 1.0
		await frames(4)
		for q: PView in _own.values():
			(q.body as RemotePlayer)._row = {"name": "Mate %d" % q.id, "color": q.id % 8, "hp": 80, "maxHp": 100, "rev": 0.6, "bleed": 30.0, "knife": "karambit"}
			(q.body as RemotePlayer)._dress()
			(q.body as RemotePlayer)._row_t = 99.0
		film(at)
		await wait(0.4)
		for i: int in rows.size():
			var q: PView = _own[200 + i]
			var what: String = rows[i][0]
			if what in ["wave", "point", "honk", "dance", "victory"]:
				q.emote = what
				q.emote_t = 5.0
			match what:
				"slash": q.slash_t = 0.4
				"throw": ctx.emit("nade", {"pid": q.id})
				"cast_throw", "cast_push":
					q.cast = what.trim_prefix("cast_")
					_keep[q.id] = func(v: PView) -> void: v.cast_t = 0.22
				"revive": _keep[q.id] = func(v: PView) -> void:
					if v.body: (v.body as RemotePlayer).body.reviving = true
				"dead": flag(q, ["DEAD"])
		for k: int in 3:
			await wait(0.17)
			await shot("pose_%s%d" % [s, k])
		if s == "d":
			await wait(1.0)
			await shot("pose_d3")

## Everybody walks the same way, the camera goes along. Yaw differs, so legs and look part.
func moves(at: Vector3) -> void:
	for mode: Array in [["walk", 2.2], ["run", 5.0]]:
		clear()
		for i: int in 6:
			var q: PView = add(i, at + Vector3((2.5 - i) * 1.2 + 2.5, 0.0, 0.0), [0.0, 0.8, 1.57, -0.8, -1.57, PI][i])
			_speed[q.id] = Vector3(0.0, 0.0, -float(mode[1])) if Args.has("deep") else Vector3(-float(mode[1]) * 0.5, 0, -float(mode[1]) * 0.86)
			if i == 0 and mode[0] == "run":
				flag(q, ["SPRINT"])
		for k: int in 4:
			await wait(0.13)
			film(_own[202].pos + Vector3(-0.6, 0, 0), 4.2)
			await frames(1)
			await shot("move_%s%d" % [mode[0], k])

## Script time of seven bodies running and shooting around me, everybody on screen.
func cost(at: Vector3) -> void:
	clear()
	for i: int in 7:
		var q: PView = add(i, at + Vector3((i - 3) * 1.0, 0.0, -0.5 + i * 1.1), 0.6 * i)
		q.t0 = 0.3
		q.t1 = 0.3
		_speed[q.id] = Vector3(sin(i), 0.0, cos(i)) * 0.01
		_keep[q.id] = func(v: PView) -> void: v.vel = Vector3(3.0, 0.0, 3.0)
	film(at, 5.0)
	await wait(1.0)
	var node: Node = get_tree().root.find_child("RemotePlayers", true, false)
	var sum: float = 0.0
	var most: float = 0.0
	var n: int = 0
	var end: int = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		if node:
			sum += node.cost
			most = maxf(most, node.cost)
			n += 1
	check(node != null and sum / maxi(1, n) < 0.45, "seven bodies cost %.3f ms per frame, at most %.3f (%d frames)" % [sum / maxi(1, n), most, n])
