class_name Scenario
extends Node
## Base of tests/scenarios/NAME.gd: `extends Scenario`, `func run(ctx: Ctx) -> void`. Started with --scenario=NAME, plays the real game and quits.
## Pictures land in .shots/NAME/. Everything that waits must be awaited.

var ctx: Ctx
var scenario: String = ""
var shots: int = 0
var fails: PackedStringArray = []

## What to host before run() starts: map, difficulty, seed, bots, round. Command line arguments win.
func options() -> Dictionary:
	return {}

## False: run(null) is called in the main menu instead of a running game.
func needs_game() -> bool:
	return true

func run(_ctx: Ctx) -> void:
	pass

# ---- tools ----
## Saves what is on screen as .shots/NAME/<name>.png.
func shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("[scenario] headless, no picture: ", shot_name)
		return
	await RenderingServer.frame_post_draw
	var dir: String = ProjectSettings.globalize_path("res://.shots/" + scenario)
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir.path_join(shot_name + ".png"))
	shots += 1
	print("[scenario] picture ", dir.path_join(shot_name + ".png"))

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame

## Waits until fn() is true. False after `most` seconds.
func until(fn: Callable, most: float = 5.0) -> bool:
	var end: int = Time.get_ticks_msec() + int(most * 1000.0)
	while Time.get_ticks_msec() < end:
		if fn.call():
			return true
		await get_tree().process_frame
	return false

## Dev command to the server, see the sim's dev(): dev("points"), dev("spawn", {"n": 20, "ty": "runner"}).
func dev(cmd: String, opts: Dictionary = {}) -> void:
	ctx.send(opts.merged({"t": "dev", "cmd": cmd}, true))

func look_at(target: Vector3) -> void:
	var d: Vector3 = target - ctx.player.eye_pos()
	ctx.player.yaw = atan2(-d.x, -d.z)
	ctx.player.pitch = atan2(d.y, Vector2(d.x, d.z).length())

## Moves me. The server hears it with the next position packet.
func tp(pos: Vector3, yaw: float = INF) -> void:
	ctx.player.teleport(pos, yaw, 0.0)
	await wait(0.12)

## Holds an action (see core/controls.gd) as if a key was pressed.
func press(action: String, seconds: float = 0.05) -> void:
	hold(action, true)
	await wait(seconds)
	hold(action, false)

func hold(action: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = on
	Input.parse_input_event(e)

var _cam: Camera3D

## A camera of my own: for looking at the player or a prop from outside, the game goes on as usual. camera(Vector3.INF) gives the view back.
func camera(from: Vector3, at: Vector3 = Vector3.ZERO, fov: float = 60.0) -> void:
	if not from.is_finite():
		ctx.camera.current = true
		return
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 260.0
		add_child(_cam)
	_cam.look_at_from_position(from, at)
	_cam.fov = fov
	_cam.current = true

func check(ok: bool, what: String) -> void:
	print("[scenario] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails.append(what)
