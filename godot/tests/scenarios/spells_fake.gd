extends "res://tests/scenarios/spells_reel.gd"
## The pictures of the spells without the sim's word: plays the events of docs/MAGIC.md "Events for the view" by hand, so a look can be made and checked
## however far the rules are. --only=ball,charge,nuke,breath,wall,... --view=me|side --tag=.. --look=dark. Same frames as spells_reel.

const PLAY: Array[String] = ["ball", "charge", "nuke", "breath", "shatter", "wall", "wall_fall", "chain", "spark", "ball_lightning", "rush", "beam", "halo", "save",
	"slide", "anvil", "mallet", "fizzle", "piano", "big_anvil", "hole", "vortex", "ward", "ward_burst", "ward_throw", "bubble", "spiky"]

var _id: int = 900000
var _show: SpellShow

func run(c: Ctx) -> void:
	dev("god")
	await wait(1.0)
	_find_room()
	at = _fwd(5.0, 2.6)
	await tp(at, yaw)
	var side: bool = Args.text("view", "me") == "side"
	var only: String = Args.text("only", "")
	for n: String in (PLAY if only == "" else Array(only.split(","))):
		if n in ["ball", "charge", "nuke", "shatter", "chain", "spark", "beam", "anvil", "mallet", "piano", "vortex", "hole", "big_anvil", "wall_fall", "ball_lightning", "ward", "ward_burst", "ward_throw", "halo", "bubble", "spiky"]:
			await _crowd(9)
		else:
			await _crowd(0)
		dev("freeze", {"on": true})
		_aim(7.0, 0.0, 0.5)
		if n.begins_with("ward"): # right up to where the wall will stand
			await tp(at + (_fwd(1.0) - at) * 2.6, yaw)
		elif ctx.player.pos.distance_to(at) > 0.5:
			await tp(at, yaw)
		if side:
			ctx.player.free_cam = true
			camera(_fwd(-2.2, 4.2) + Vector3(0, 2.4, 0), _fwd(4.5) + Vector3(0, 1.0, 0), 72.0)
		await call("_play_" + n)
		_show = null
		hold("move_forward", false)
		camera(Vector3.INF)
		ctx.player.free_cam = false
		ctx.abilities.running = null
		await wait(0.8)
	print("[scenario] spells cost %.3f ms per frame" % c.abilities.cost)

## As if I had pressed the key and the sim had said yes.
func _cast_(id: String, school: String, row: Dictionary = {}, hands: bool = true) -> SpellShow:
	var s := SpellShow.new()
	_id += 1
	s.id = _id
	s.pid = ctx.my_id
	s.mine = true
	s.spell = id
	s.school = school
	s.row = Data.row("spells", id).duplicate()
	s.row.merge(row, true)
	s.o = ctx.abilities.eye()
	s.d = ctx.abilities.look()
	s.at = row.get("at", Vector3.INF)
	ctx.abilities._shows[s.id] = s
	if hands:
		ctx.abilities.hand.cast(id)
	ctx.abilities.schools[school].begin(s)
	_show = s
	return s

func _say(e: Dictionary, k: String = "spell") -> void:
	if _show and not e.has("id"):
		e["id"] = _show.id
		e["spell"] = _show.spell
	e["pid"] = e.get("pid", ctx.my_id)
	ctx.emit(k, e)

func _spot(m: float, side: float = 0.0) -> Vector3:
	var p: Vector3 = _fwd(m, side)
	p.y = ctx.grid.floor_at(p + Vector3.UP * 0.8)
	return p

func _play_ball() -> void:
	await film("ball", 2.2, [[0.25, func() -> void: _cast_("fireball", "fire")]])

func _charged(n: String, secs: float, nuke: bool, r: float) -> void:
	await film(n, secs + 3.0, [[0.25, func() -> void: _cast_("fireball", "fire", {"charge": secs})],
		[0.3 + secs, func() -> void:
			_show.bag["nuke"] = nuke
			_show.row["r"] = r
			ctx.abilities.schools["fire"].heard(_show, {"a": "let_go"})]])

func _play_charge() -> void:
	await _charged("charge", 1.3, false, 6.4)

func _play_nuke() -> void:
	await _charged("nuke", 1.8, true, 9.0)

func _play_breath() -> void:
	_aim(7.0, 0.0, 0.2)
	await film("breath", 3.4, [[0.25, func() -> void: _cast_("frost_shot", "ice")],
		[0.32, func() -> void:
			var pts: Array = []
			for i: int in 12:
				pts.append(_spot(1.0 + i))
			_say({"a": "land", "pos": pts[0], "pts": pts, "width": 3.5, "secs": 0.5, "solid": false})
			for i: int in 3:
				ctx.emit("surf", {"a": "add", "id": 70000 + _id * 4 + i, "kind": "ice", "pos": _spot(1.0 + 11.0 * (i + 0.5) / 3.0), "r": 1.75, "len": 11.0 / 3.0, "yaw": yaw, "ttl": 9.0, "strip": {"id": 1, "i": i, "n": 3, "wide": 3.5}})]])

## The breath, and then, the key still down, the ribbon.
func _play_slide() -> void:
	_aim(7.0, 0.0, 0.2)
	await film("slide", 4.4, [[0.25, func() -> void: _cast_("frost_shot", "ice"); ctx.abilities.input._slide = _show; ctx.abilities.input.key = "cast"],
		[0.32, func() -> void:
			var pts: Array = []
			for i: int in 8:
				pts.append(_spot(1.0 + i))
			_say({"a": "land", "pos": pts[0], "pts": pts, "width": 3.5, "secs": 0.45, "solid": false})],
		[0.78, func() -> void: _say({"a": "start", "dur": 3.0, "stay": 0.0}, "ice")],
		[1.3, func() -> void: _turn(26.0, 1.4)]])
	ctx.abilities.input._slide = null
	ctx.abilities.input.key = ""

func _turn(deg: float, secs: float) -> void:
	create_tween().tween_property(ctx.player, "yaw", ctx.player.yaw + deg_to_rad(deg), secs)

func _play_shatter() -> void:
	await film("shatter", 1.8, [[0.3, func() -> void:
		_show = SpellShow.new()
		_say({"a": "shards", "pos": _spot(6.0), "r": 2.6, "id": 1, "spell": "frost_shot"})]])

func _blocks(m: float, h: float = 3.0) -> Array:
	var out: Array = []
	for i: int in 5:
		out.append({"i": i, "pos": _spot(m, (i - 2) * 1.4), "w": 1.4, "h": h, "y": 0.1, "hp": 100.0})
	return out

func _play_wall() -> void:
	var id: int = 8000 + _id
	var cues: Array = [[1.1, func() -> void:
		_cast_("frost_shot", "ice", {"len": 0.0})
		ctx.emit("wall", {"a": "add", "id": id, "pid": ctx.my_id, "yaw": yaw, "rise": 0.5, "ttl": 12.0, "thick": 0.8, "spikes": false, "blocks": _blocks(5.0)})]]
	for i: int in 60:
		cues.push_front([1.0 - i * 0.016, func() -> void: ctx.abilities.schools["ice"].wall.preview(_blocks(5.0), yaw, 0.8, i > 30)])
	for i: int in 7:
		cues.append([2.4 + i * 0.22, func() -> void: ctx.emit("wall", {"a": "hit", "id": id, "i": 2, "k": 1.0 - (i + 1) / 8.0})])
	cues.append([4.0, func() -> void: ctx.emit("wall", {"a": "break", "id": id, "i": 2, "how": "hit"})])
	cues.append([4.6, func() -> void: ctx.emit("wall", {"a": "break", "id": id, "i": 1, "how": "melt"})])
	for i: int in [0, 3, 4]:
		cues.append([5.3, func() -> void: ctx.emit("wall", {"a": "break", "id": id, "i": i, "how": "end"})])
	await film("wall", 6.4, cues)

func _play_wall_fall() -> void:
	var id: int = 8000 + _id
	var cues: Array = [[0.2, func() -> void: ctx.emit("wall", {"a": "add", "id": id, "pid": ctx.my_id, "yaw": yaw, "rise": 0.5, "ttl": 12.0, "thick": 0.8, "spikes": true, "blocks": _blocks(4.0)})],
		[1.5, func() -> void: ctx.emit("wall", {"a": "fall", "id": id, "dir": _fwd(1.0) - at, "secs": 0.8, "len": 3.0})]]
	for i: int in 5:
		cues.append([2.3, func() -> void: ctx.emit("wall", {"a": "break", "id": id, "i": i, "how": "fall"})])
	await film("wall_fall", 3.6, cues)

## The middle of the nearest frozen zombies, from the front to the back.
func _targets(n: int) -> Array:
	var all: Array = ctx.zombies.values()
	all.sort_custom(func(a: ZView, b: ZView) -> bool: return a.pos.distance_to(at) < b.pos.distance_to(at))
	return all.slice(0, n).map(func(z: ZView) -> Vector3: return z.pos + Vector3.UP * z.height * 0.6)

func _play_chain() -> void:
	await film("chain", 1.8, [[0.3, func() -> void:
		_cast_("chain_lightning", "lightning")
		var pts: Array = [ctx.abilities.eye()]
		pts.append_array(_targets(6))
		ctx.emit("chain", {"pts": pts, "look": "", "by": ctx.my_id})]])

func _play_spark() -> void:
	var cues: Array = []
	for i: int in 4:
		cues.append([0.3 + i * 0.3, func() -> void:
			var t: Array = _targets(9)
			t.shuffle()
			ctx.emit("chain", {"pts": t.slice(0, 3), "look": "spark", "by": ctx.my_id})])
	await film("spark", 1.8, cues)

func _play_ball_lightning() -> void:
	var t: Array = _targets(9)
	var places: Array = [_spot(4.0, -2.5) + Vector3.UP * 1.2, t[0], _spot(5.0, 2.2) + Vector3.UP * 1.3, t[4], _spot(8.0, -1.0) + Vector3.UP * 1.2]
	var cues: Array = [[0.2, func() -> void:
		_cast_("chain_lightning", "lightning")
		_say({"a": "ball", "pos": places[0], "secs": 6.0})]]
	for i: int in 4:
		cues.append([1.0 + i * 0.8, func() -> void: _say({"a": "hop", "from": places[i], "to": places[i + 1], "secs": 0.35, "z": 0})])
		cues.append([1.5 + i * 0.8, func() -> void: ctx.emit("chain", {"pts": [places[i + 1], t[(i * 2 + 1) % 9], t[(i * 3 + 2) % 9]], "look": "ball", "by": ctx.my_id})])
	cues.append([4.4, func() -> void: _say({"a": "end", "pos": places[4]})])
	await film("ball_lightning", 5.0, cues)

func _play_rush() -> void:
	var cues: Array = [[0.3, func() -> void:
		_cast_("rush", "lightning")
		_say({"a": "land", "pos": ctx.player.pos, "r": 8.0, "secs": 2.6, "pids": [ctx.my_id]})],
		[0.6, func() -> void: hold("move_forward", true)],
		[2.2, func() -> void: hold("move_forward", false)],
		[1.6, func() -> void: _say({"a": "bump", "z": 1, "pos": _spot(3.0, 0.5)})]]
	await film("rush", 3.4, cues)
	await tp(at, yaw)

func _play_beam() -> void:
	var cues: Array = [[0.2, func() -> void:
		_cast_("smite", "holy", {"at": _spot(6.5), "delay": 0.6, "r": 3.0})
		_say({"a": "tell", "pos": _spot(6.5), "r": 3.0, "secs": 0.6, "top": 6.0, "step": 0})],
		[0.8, func() -> void: _say({"a": "land", "pos": _spot(6.5), "r": 3.0, "top": _spot(6.5).y + ctx.grid.ray(_spot(6.5) + Vector3.UP * 0.5, Vector3.UP, 14.0) + 0.5, "step": 0})]]
	for i: int in 3:
		var p: Vector3 = _spot(6.5 + [3.0, 0.0, 0.0][i], [0.0, 3.4, -3.4][i])
		cues.append([1.1 + i * 0.25, func() -> void: _say({"a": "tell", "id": 77000 + i, "spell": "smite", "pos": p, "r": 2.0, "secs": 0.4, "top": p.y + 5.0, "step": i + 1})])
		cues.append([1.5 + i * 0.25, func() -> void: _say({"a": "land", "id": 77000 + i, "spell": "smite", "pos": p, "r": 2.0, "top": p.y + 5.0, "step": i + 1})])
	await film("beam", 3.8, cues)

func _halo(n: String, save: bool) -> void:
	var id: int = 78000 + _id
	await film(n, 4.4, [[0.2, func() -> void: _cast_("halo", "holy", {"at": _spot(4.5)})],
		[0.48, func() -> void:
			_say({"a": "land", "pos": _spot(4.5), "r": 3.2})
			ctx.emit("surf", {"a": "add", "id": id, "kind": "holy", "pos": _spot(4.5), "r": 3.2, "ttl": 3.4, "by": ctx.my_id, "save": save})],
		[1.6, func() -> void:
			if save:
				ctx.emit("angel", {"a": "save", "pid": ctx.my_id, "by": ctx.my_id, "secs": 0.0, "pos": _spot(3.5), "from": _spot(4.5)})]])

func _play_halo() -> void:
	await _halo("halo", false)

func _play_save() -> void:
	await _halo("save", true)

func _toon(n: String, what: String, secs: float, end: float, r: float = 3.0) -> void:
	var row: Dictionary = {"what": what, "secs": secs, "r": r, "yaw": yaw, "pos": _spot(6.5), "height": 6.0}
	if what == "mallet":
		row.merge({"pos": ctx.player.pos, "len": 5.0, "width": 4.0}, true)
	var cues: Array = [[0.25, func() -> void: _cast_("toon_trouble", "toon", {"r": r})],
		[0.31, func() -> void: _say(row.merged({"a": "roll"}))]]
	if what == "fizzle":
		cues.append([0.31 + secs, func() -> void: _say({"a": "end", "what": "fizzle", "back": 0.0})])
	else:
		cues.append([0.31 + secs, func() -> void: _say(row.merged({"a": "land", "n": 5}))])
	if what == "piano":
		cues.append([0.32 + secs, func() -> void:
			var keys: Array = []
			for i: int in 14:
				keys.append(SpellsLuckLike.bounce(ctx.grid, row["pos"] + Vector3.UP * 0.7, TAU * i / 14.0, 16.0))
			_say({"a": "keys", "keys": keys, "speed": 13.0})])
	await film(n, end, cues)

## The way of a key as the sim makes it.
class SpellsLuckLike:
	static func bounce(grid: MapGrid, from: Vector3, turn: float, most: float) -> Array:
		var out: Array = [from]
		var dir := Vector3(sin(turn), 0.0, cos(turn))
		while most > 0.3 and out.size() < 12:
			var hit: Dictionary = grid.ray_hit(from, dir, most)
			var l: float = maxf(0.0, float(hit["dist"]) - 0.12) if not hit.is_empty() else most
			from += dir * l
			most -= maxf(l, 0.3)
			out.append(from)
			if hit.is_empty():
				break
			var n := Vector3((hit["normal"] as Vector3).x, 0.0, (hit["normal"] as Vector3).z)
			dir = dir.bounce(n.normalized()) if n.length_squared() > 0.01 else -dir
		return out

func _play_anvil() -> void:
	await _toon("anvil", "anvil", 0.7, 2.6)

func _play_mallet() -> void:
	await _toon("mallet", "mallet", 0.45, 2.2)

func _play_fizzle() -> void:
	await _toon("fizzle", "fizzle", 1.2, 2.2)

func _play_piano() -> void:
	await _toon("piano", "piano", 0.7, 3.6, 4.5)

func _play_big_anvil() -> void:
	await _toon("big_anvil", "anvil", 0.7, 2.6, 5.5)

func _hole(n: String, pull: float) -> void:
	var id: int = 79000 + _id
	await film(n, 3.6, [[0.2, func() -> void:
		_cast_("pocket_hole", "toon", {"at": _spot(6.0)})
		var row: Dictionary = {"a": "add", "id": id, "kind": "hole", "pos": _spot(6.0), "r": 1.7, "ttl": 3.0, "by": ctx.my_id, "exit": _spot(4.0, -3.0)}
		if pull > 0.0:
			row["pull"] = pull
		ctx.emit("surf", row)]])

func _play_hole() -> void:
	await _hole("hole", 0.0)

func _play_vortex() -> void:
	await _hole("vortex", 7.0)

func _ward(n: String, end: String, spikes: bool = false, most: float = 0.9) -> void:
	var row: Dictionary = {"width": 5.0, "height": 3.0, "front": 1.5}
	if spikes:
		row["spikes"] = true
	if end == "throw":
		row["throw_v"] = 9.0
	var cues: Array = [[0.2, func() -> void: _cast_("ward", "shield", row)]]
	var g: Array = [0.0]
	for i: int in 46: # they come nearer and lean on it
		cues.append([0.3 + i * 0.06, func() -> void:
			g[0] = clampf((i - 6) / 26.0, 0.0, 1.0) * most
			_say({"yaw": yaw, "k": g[0], "load": g[0] * 24.0, "n": 6, "v": 0.0}, "ward")])
	for i: int in 3:
		cues.append([1.3 + i * 0.45, func() -> void: _say({"a": "block", "from": _spot(3.0, i - 1.0) + Vector3.UP * 1.4, "n": 1})])
	cues.append([3.2, func() -> void:
		if end != "let_go":
			_say({"a": end, "pos": ctx.player.pos, "yaw": yaw, "k": g[0], "n": 5})
		_say({"a": "end", "how": end})])
	await film(n, 4.0, cues)

func _play_ward() -> void:
	await _ward("ward", "let_go")

func _play_ward_burst() -> void:
	await _ward("ward_burst", "burst", false, 1.0)

func _play_ward_throw() -> void:
	await _ward("ward_throw", "throw", true)

func _bubble(n: String, spikes: bool) -> void:
	var id: int = 80000 + _id
	var cues: Array = [[0.2, func() -> void:
		_cast_("bubble", "shield", {})
		ctx.emit("surf", {"a": "add", "id": id, "kind": "bubble", "pos": _spot(4.5), "r": 3.0, "ttl": 3.4, "by": ctx.my_id, "hits": 16, "spikes": spikes})]]
	for i: int in 9:
		cues.append([1.0 + i * 0.25, func() -> void:
			var a: float = i * 1.9
			ctx.emit("dome", {"id": id, "hits": 15 - i, "pos": _spot(4.5) + Vector3(cos(a) * 3.0, 1.3, sin(a) * 3.0)})
			if spikes:
				_say({"a": "sting", "z": 1, "pos": _spot(4.5) + Vector3(cos(a) * 3.3, 0.0, sin(a) * 3.3)})])
	cues.append([3.5, func() -> void: ctx.emit("surf", {"a": "end", "ids": [id], "how": "pop"})])
	await film(n, 4.2, cues)

func _play_bubble() -> void:
	await _bubble("bubble", false)

func _play_spiky() -> void:
	await _bubble("spiky", true)
