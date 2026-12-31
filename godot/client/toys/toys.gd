class_name Toys
extends Node3D
## Looks of the special weapons: deck, bin lid, noodles, flamethrower, wonder guns. One file per toy, all told what happens by the server's
## events; what I do myself is shown at once and confirmed later. This node knows where hands and eyes are and how far a shake reaches.

const LIST: Array[GDScript] = [
	preload("res://client/toys/cards_hand.gd"),
	preload("res://client/toys/card_effects.gd"),
	preload("res://client/toys/bunnies.gd"),
	preload("res://client/toys/summons.gd"),
	preload("res://client/toys/companions.gd"),
	preload("res://client/toys/gary.gd"),
	preload("res://client/toys/landlord.gd"),
	preload("res://client/toys/lid.gd"),
	preload("res://client/toys/noodle.gd"),
	preload("res://client/toys/flame.gd"),
	preload("res://client/toys/cold_ray.gd"),
	preload("res://client/toys/wonder.gd"),
]

var ctx
var list: Array[Toy] = []
var pops: Pops
var cost: float = 0.0              # ms of the last frames, smoothed, for the dev panel and the tests
var last: float = 0.0              # ms of the last frame
var watch: PackedInt64Array = []   # microseconds of each toy, counted while it has room for them (measuring only)
var _phase: String = ""

func setup(c) -> void:
	ctx = c
	_phase = str(ctx.G.get("phase", ""))
	name = "Toys"
	ToyModels.setup(ctx.world)
	pops = Pops.new()
	add_child(pops)
	pops.setup(ctx)
	for s: GDScript in LIST:
		var t: Toy = s.new()
		t.name = s.resource_path.get_file().get_basename()
		add_child(t)
		t.setup(self)
		list.append(t)
	ctx.on("phase", _on_phase)
	ctx.on("welcome", func(_e: Dictionary) -> void: reset())

func of(id: String) -> Toy:
	for t: Toy in list:
		if t.name == id:
			return t
	return null

func _on_phase(e: Dictionary) -> void:
	_phase = str(e.get("now", ""))
	if _phase != "play":
		reset()

func reset() -> void:
	for t: Toy in list:
		t.reset()

func _process(dt: float) -> void:
	if ctx != null:
		update(minf(dt, 0.05))

func update(dt: float) -> void:
	var t0: int = Time.get_ticks_usec()
	var now: String = str(ctx.G.get("phase", ""))
	if now != _phase:
		_phase = now
		reset()
	if watch.is_empty():
		for t: Toy in list:
			t.tick(dt)
	else:
		for i: int in list.size():
			var t1: int = Time.get_ticks_usec()
			list[i].tick(dt)
			watch[i] += Time.get_ticks_usec() - t1
	pops.tick(dt)
	last = (Time.get_ticks_usec() - t0) * 0.001
	cost = lerpf(cost, last, 0.05)

# ---- who is where ----
func mine(pid: int) -> bool:
	return pid == ctx.my_id

func known(pid: int) -> bool:
	return mine(pid) or ctx.players.has(pid)

func pos_of(pid: int) -> Vector3:
	if mine(pid):
		return ctx.player.pos
	var q: PView = ctx.players.get(pid)
	return q.pos if q else Vector3.ZERO

func yaw_of(pid: int) -> float:
	if mine(pid):
		return ctx.player.yaw
	var q: PView = ctx.players.get(pid)
	return q.yaw if q else 0.0

func pitch_of(pid: int) -> float:
	if mine(pid):
		return ctx.player.pitch
	var q: PView = ctx.players.get(pid)
	return q.pitch if q else 0.0

func look_of(pid: int) -> Vector3:
	var y: float = yaw_of(pid)
	var p: float = pitch_of(pid)
	return Vector3(-sin(y) * cos(p), sin(p), -cos(y) * cos(p))

func right_of(pid: int) -> Vector3:
	var y: float = yaw_of(pid)
	return Vector3(cos(y), 0.0, -sin(y))

func eye_of(pid: int) -> Vector3:
	return ctx.camera.global_position if mine(pid) and ctx.camera else pos_of(pid) + Vector3(0.0, 1.5, 0.0)

## Roughly the hand that holds things: right side, in front of the chest.
func hand_of(pid: int, side: float = 1.0) -> Vector3:
	if mine(pid) and ctx.camera:
		return ctx.camera.global_transform * Vector3(0.24 * side, -0.24, -0.55)
	var y: float = yaw_of(pid)
	return pos_of(pid) + Vector3(-sin(y) * 0.5, 1.22, -cos(y) * 0.5) + right_of(pid) * 0.2 * side

## Shakes my view when something big happens near me.
func shake(at: Vector3, amount: float, reach: float = 22.0) -> void:
	var d: float = at.distance_to(ctx.player.pos)
	if d < reach:
		ctx.player.shake(amount * (1.0 - d / reach))

func sound(key: String, at: Vector3 = Vector3.INF, vol: float = 1.0, rate: float = 1.0) -> void:
	if at.is_finite():
		ctx.sound(key, {"pos": at, "vol": vol, "rate": rate})
	else:
		ctx.sound(key, {"vol": vol, "rate": rate})

func loop(key: String, at: Vector3 = Vector3.INF, vol: float = 1.0) -> int:
	if ctx.audio and ctx.audio.has_method("loop"):
		return ctx.audio.loop(key, {"pos": at, "vol": vol} if at.is_finite() else {"vol": vol})
	return -1

func loop_at(handle: int, at: Vector3) -> void:
	if handle >= 0:
		ctx.audio.move(handle, at)

func loop_end(handle: int) -> int:
	if handle >= 0:
		ctx.audio.stop(handle, true)
	return -1

## Chunks and smoke right in front of my nose are made small: a crumb at arm's length must not cover the zombie behind it.
func fx(what: StringName, args: Array) -> void:
	if ctx.fx and ctx.fx.has_method(what):
		var size: int = 4 if what == &"burst" else (3 if what == &"smoke" else -1)
		if size > 0 and args.size() > size:
			args[size] *= clampf(ctx.camera.global_position.distance_to(args[0]) * 0.32, 0.22, 1.0)
		ctx.fx.callv(what, args)

## Free height above a spot, from the feet up.
func headroom(p: Vector3, most: float = 14.0) -> float:
	return ctx.grid.ray(p + Vector3(0.0, 0.3, 0.0), Vector3.UP, most) + 0.3 if ctx.grid else most

func floor_under(p: Vector3) -> float:
	return ctx.grid.floor_at(p + Vector3(0.0, 0.5, 0.0), p.y) if ctx.grid else 0.0

func _exit_tree() -> void:
	ToyModels.forget()
