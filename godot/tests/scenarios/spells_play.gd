extends "res://tests/scenarios/spells_reel.gd"
## The twelve spells through the real keys and the real rules, with a crowd that moves. --only=fireball,ice_wall,... --ups=<names of rows under "with"> --view=me|side
## --tag=.. --fps=.. --look=dark; frames as in spells_reel. One entry may also be one of PLAYS: a spell with the glow-ups that belong to it.
## After each: did the host say it was cast?

const TWELVE: Array[String] = ["fireball", "firewall", "frost_shot", "ice_wall", "chain_lightning", "rush", "smite", "halo", "toon_trouble", "pocket_hole", "ward", "bubble"]
## name -> [spell, glow-ups, seconds the key is down, seconds of film]
const PLAYS := {
	"fireball": ["fireball", [], 0.9, 2.6], "firewall": ["firewall", [], 1.7, 4.6], "frost_shot": ["frost_shot", [], 0.08, 2.6], "slide": ["frost_shot", ["slide"], 1.8, 3.9],
	"ice_wall": ["ice_wall", [], 0.7, 4.0], "chain_lightning": ["chain_lightning", [], 0.08, 1.8], "rush": ["rush", [], 0.08, 3.0], "smite": ["smite", [], 0.3, 2.4], "halo": ["halo", [], 0.3, 3.4],
	"charged": ["fireball", ["charge", "nuke"], 1.6, 4.4], "leaping": ["firewall", ["leap"], 1.7, 6.0], "solid": ["frost_shot", ["solid", "shatter"], 0.08, 3.0], "shards": ["ice_wall", ["shards"], 0.7, 4.0],
	"ball": ["chain_lightning", ["ball"], 0.08, 5.0], "walk": ["smite", ["mark", "walk"], 0.3, 3.4], "vortex": ["pocket_hole", ["vortex"], 0.3, 4.4], "spiky": ["bubble", ["spiky"], 0.5, 4.4], "throw": ["ward", ["throw"], 2.4, 4.2],
	"piano": ["toon_trouble", ["piano"], 0.08, 4.6], "rink": ["frost_shot", ["slide", "rink"], 2.6, 5.2], "topple": ["ice_wall", ["topple"], 0.7, 4.6], "wide": ["ward", ["wide", "spikes"], 3.0, 4.2], "bump": ["rush", ["bump", "frenzy"], 0.08, 3.4],
	"toon_trouble": ["toon_trouble", [], 0.08, 3.0], "pocket_hole": ["pocket_hole", [], 0.3, 3.6], "ward": ["ward", [], 3.0, 4.2], "bubble": ["bubble", [], 0.5, 3.4],
}

const LOAD := preload("res://client/game_load.gd")
var _worst: float = 0.0

func _process(dt: float) -> void:
	_worst = maxf(_worst, dt)

func run(c: Ctx) -> void:
	dev("god")
	await wait(1.0)
	_find_room()
	at = _fwd(5.0, 2.6)
	await tp(at, yaw)
	await call("_" + Args.text("part", "play"))
	print("[scenario] spells cost %.3f ms per frame" % c.abilities.cost)

func _play() -> void:
	var side: bool = Args.text("view", "me") == "side"
	var list: PackedStringArray = PackedStringArray(PLAYS.keys()) if Args.text("only", "") == "" else Args.text("only", "").split(",")
	for n: String in list:
		var play: Array = PLAYS[n]
		var id: String = play[0]
		dev("calm", {"on": true}) # no banners and no drops in the pictures
		await until(func() -> bool: return ctx.abilities.ground.patches.is_empty(), 14.0) # nor what the last spell left
		await _crowd(12 if id in ["ward", "chain_lightning"] else 9, Args.text("ty", "walker"))
		dev("forget")
		await wait(0.1)
		dev("spell", {"id": id, "slot": 0, "with": play[1] + Array(Args.text("ups", "").split(",", false))})
		check(await until(func() -> bool: return ctx.abilities.carries(id), 3.0), "carries " + id)
		await _fresh(id)
		dev("freeze", {"on": id == "halo"})
		_aim(7.0, 0.0, {"fireball": 0.9, "frost_shot": 0.4, "chain_lightning": 1.1, "ward": 1.2, "ice_wall": 0.0}.get(id, 0.2))
		if side:
			ctx.player.free_cam = true
			camera(_fwd(-2.4, 4.0) + Vector3(0, 2.3, 0), _fwd(4.0) + Vector3(0, 1.0, 0), 72.0)
		var heard: Array[int] = [0]
		var ear: Callable = func(e: Dictionary) -> void: heard[0] += 1 if str(e.get("spell")) == id else 0
		ctx.on("cast", ear)
		var made: PackedInt64Array = LOAD.counters()
		_worst = 0.0
		await film(n, play[3], [[0.25, func() -> void: _press(n, play[2])]])
		var now: PackedInt64Array = LOAD.counters() # with an empty shader cache (XDG_DATA_HOME somewhere new) this shows what the loading page forgot
		print("[scenario] %s: pipelines surface %d draw %d specialization %d, slowest frame %.0f ms" % [n, now[2] - made[2], now[3] - made[3], now[4] - made[4], _worst * 1000.0])
		check(heard[0] > 0, "%s was cast %d times" % [n, heard[0]])
		hold("move_forward", false)
		camera(Vector3.INF)
		ctx.player.free_cam = false
		await wait(0.5)

func _press(n: String, secs: float) -> void:
	hold("cast", true)
	get_tree().create_timer(secs).timeout.connect(func() -> void: hold("cast", false))
	match {"leaping": "firewall", "throw": "ward", "wide": "ward", "rink": "slide", "bump": "rush"}.get(n, n):
		"firewall": _swing([[0.4, 0.0], [-0.45, 1.3]])
		"slide":
			_swing([[0.25, 0.9], [-0.25, 0.8], [-3.0, 0.7]]) # at the end a look back along the ice
			_nod([[0.0, 0.5], [0.10, 0.6], [-0.10, 0.8]])
		"rush":
			hold("move_forward", true)
			_swing([[0.3, 0.7], [-0.5, 0.9], [-2.4, 1.0]])
		"ward": hold("move_forward", true)
		"topple": get_tree().create_timer(2.2).timeout.connect(func() -> void: # the key once more pushes it over
			hold("cast", true)
			get_tree().create_timer(0.1).timeout.connect(func() -> void: hold("cast", false)))

## --part=where: the Fire Wall over a table, up to the ceiling and along stairs, whatever the map has of them.
func _where() -> void:
	dev("doors")
	dev("killall")
	dev("spell", {"id": "firewall", "slot": 0})
	await wait(0.3)
	for what: String in Args.text("only", "table,ceiling,stairs").split(","):
		var spot: Array = _spot(what)
		check(not spot.is_empty(), "the map has a place: " + what)
		if spot.is_empty():
			continue
		await tp(spot[0], 0.0)
		dev("killall")
		await _fresh("firewall")
		_face(spot[1])
		var along: Callable = func(k: float) -> void: _face((spot[1] as Vector3).lerp(spot[2], k))
		await film("on_" + what, 4.5, [[0.2, func() -> void: hold("cast", true)], [0.4, func() -> void: create_tween().tween_method(along, 0.0, 1.0, 1.3)], [1.8, func() -> void: hold("cast", false)],
			[2.0, func() -> void: along.call(0.5)]])

## [where I stand, where the fire begins, where it ends]
func _spot(what: String) -> Array:
	var from: Vector3 = ctx.player.pos
	for ring: int in range(0, 40):
		for a: int in 24:
			var p: Vector3 = from + Vector3(ring * 1.0, 0, 0).rotated(Vector3.UP, a * TAU / 24.0)
			p.y = ctx.grid.floor_at(p + Vector3.UP)
			if absf(p.y - from.y) > 6.0 or ctx.grid.blocked(p + Vector3(0, 0.05, 0), 0.5, 1.8, 0.1):
				continue
			for b: int in 8:
				var f := Vector3(1, 0, 0).rotated(Vector3.UP, b * TAU / 8.0)
				var t := Vector3(-f.z, 0, f.x)
				var h: float = ctx.grid.ray(p + f * 3.5 + Vector3.UP * 1.6, Vector3.DOWN, 6.0)
				if ctx.grid.ray(p + Vector3.UP * 1.6, f, 6.0) < 5.5:
					continue
				match what:
					"table":
						if h > 0.5 and h < 1.0:
							return [p, p + f * 3.5 - t * 2.4, p + f * 3.5 + t * 2.4 + Vector3.UP * (1.6 - h)]
					"ceiling":
						var up: float = ctx.grid.ray(p + f * 2.5 + Vector3.UP * 1.6, Vector3.UP, 8.0)
						if up < 3.0:
							return [p, p + f * 4.0 - t * 1.5 + Vector3.UP * (1.6 + up), p + f * 3.0 + t * 2.0 + Vector3.UP * (1.6 + up)]
					"stairs":
						var rise: bool = not ctx.grid.waters.any(func(o: Dictionary) -> bool: return (p + f * 4.0).y - 1.0 < float(o["level"]) and Rect2(o["x0"], o["z0"], o["x1"] - o["x0"] + 1, o["z1"] - o["z0"] + 1).grow(2.0).has_point(Vector2(p.x + f.x * 4.0, p.z + f.z * 4.0) / MapGrid.CELL))
						for i: int in range(2, 6):
							var d: float = ctx.grid.floor_at(p + f * (i + 1.0) + Vector3.UP * 3.0) - ctx.grid.floor_at(p + f * float(i) + Vector3.UP * 3.0)
							rise = rise and d > 0.25 and d < 1.1
						if rise:
							var q: Vector3 = p + f * 2.0
							var e: Vector3 = p + f * 6.0
							q.y = ctx.grid.floor_at(q + Vector3.UP * 3.0)
							e.y = ctx.grid.floor_at(e + Vector3.UP * 3.0)
							return [p, q, e]
	return []

## Turns me through these angles, [away from straight ahead, seconds].
func _swing(list: Array) -> void:
	var tw: Tween = create_tween()
	var now: float = 0.0
	for q: Array in list:
		tw.tween_method(func(a: float) -> void: ctx.player.yaw = yaw + a, now, float(q[0]), maxf(0.01, q[1])).set_trans(Tween.TRANS_SINE)
		now = q[0]

func _nod(list: Array) -> void:
	var tw: Tween = create_tween()
	for q: Array in list:
		tw.tween_property(ctx.player, "pitch", float(q[0]), float(q[1]))
