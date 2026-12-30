extends Scenario
## The crowd at work in the real game: a camera waits for one of them to walk, vault, climb, drop, attack or die and films it from the side.
## Frames go to .shots/creatures_play/<clip>_NN.jpg.

const WANT := {"walk": 0, "run": 0, "vault": 0, "climb": 0, "fall": 0, "attack": 0}
const FRAMES := 8
var _pics: Dictionary = {}

func options() -> Dictionary:
	return {"map": Args.text("map", "classic"), "seed": 5}

func run(_c: Ctx) -> void:
	dev("god")
	dev("power")
	dev("doors")
	await wait(0.6)
	ctx.hud.visible = false
	ctx.weapons.set_process(false)
	ctx.weapons.view.visible = false
	ctx.weapons.view.set_process(false)
	ctx.player.free_cam = true
	var steep: Dictionary = {}
	for l: Dictionary in ctx.grid.links: # at the top of the highest way that only they take
		print("[scenario] link %s %s > %s" % [l["kind"], l["from"], l["to"]])
		if str(l.get("who", "all")) != "players" and (steep.is_empty() or absf(l["to"].y - l["from"].y) > absf(steep["to"].y - steep["from"].y)):
			steep = l
	if not steep.is_empty():
		await tp(ctx.grid.free_spot(steep["to"] if steep["to"].y > steep["from"].y or Args.has("low") else steep["from"], 0.4))
	dev("spawn", {"n": 26, "ty": "walker"})
	dev("spawn", {"n": 14, "ty": "runner"})
	var open: Dictionary = WANT.duplicate()
	var end: int = Time.get_ticks_msec() + 50000
	while not open.is_empty() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
		for z: ZView in ctx.zombies.values():
			if z.view == null:
				continue
			var clip: String = ctx.crowd.CLIPS[z.view.clip]
			if clip.trim_suffix("2") in open and z.view.phase < 0.3 and room(z, clip):
				open.erase(clip.trim_suffix("2"))
				await film(z, clip.trim_suffix("2"))
				break
	for id: String in open:
		check(false, "saw a " + id)
	for z: ZView in ctx.zombies.values():
		if z.state == E.ZS.CHASE and ctx.grid.ray(z.pos + Vector3.UP, Vector3(cos(z.yaw), 0, -sin(z.yaw)), 5.0) > 3.6:
			eye(z)
			film(z, "die")
			await wait(0.15)
			dev("killall")
			await wait(2.0)
			break
	var dir: String = ProjectSettings.globalize_path("res://.shots/creatures_play")
	DirAccess.make_dir_recursive_absolute(dir)
	for id: String in _pics:
		check(_pics[id].size() == FRAMES, "%s: %d frames" % [id, _pics[id].size()])
		for i: int in _pics[id].size():
			FileAccess.open(dir.path_join("%s_%02d.jpg" % [id, i]), FileAccess.WRITE).store_buffer(_pics[id][i])

## Nobody in the way and no wall in the lens: only then is it worth a film. What is rare is always taken.
func room(z: ZView, clip: String) -> bool:
	if clip in ["climb", "fall"]:
		return true
	if ctx.grid.room_at(z.pos) == "":
		return false
	var side := Vector3(cos(z.yaw), 0.0, -sin(z.yaw))
	var from: Vector3 = z.pos + Vector3.UP * 1.2
	return maxf(ctx.grid.ray(from, side, 4.0), ctx.grid.ray(from, -side, 4.0)) > (3.6 if clip != "vault" else 1.8)

## The side with more room.
func eye(z: ZView) -> void:
	var side := Vector3(cos(z.yaw), 0.0, -sin(z.yaw))
	var from: Vector3 = z.pos + Vector3.UP * 1.2
	if ctx.grid.ray(from, side, 4.0) < ctx.grid.ray(from, -side, 4.0):
		side = -side
	var ahead := Vector3(sin(z.yaw), 0.0, cos(z.yaw))
	camera(from + side * minf(3.6, ctx.grid.ray(from, side, 4.0) - 0.25) + ahead * 0.6, from + ahead * 0.6 - Vector3.UP * 0.2, 75.0)

func film(z: ZView, id: String) -> void:
	eye(z)
	_pics[id] = []
	for i: int in FRAMES:
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.resize(640, 360)
		_pics[id].append(img.save_jpg_to_buffer(0.88))
		await get_tree().create_timer(0.11 if id != "die" else 0.2).timeout
