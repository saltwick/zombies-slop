extends Scenario
## --scenario=late_fire --port=8467. The second camera belongs to a WebSocket guest in its own world.

const SPOT := Vector3(52.9, 0.0, 35.7)
const YAW := 1.8
var guest := NetClient.new()
var inbox: Array[Dictionary] = []
var other: Game

func options() -> Dictionary:
	return {"map": "classic", "seed": 14, "round": 35}

func _process(dt: float) -> void:
	guest.poll(dt)

func _receive(m: Dictionary) -> void:
	if other:
		other.on_message(m)
	else:
		inbox.append(m)

func _burns(c: Ctx) -> Dictionary:
	var out: Dictionary = {}
	for z: ZView in c.zombies.values():
		out[z.id] = z.status & (1 | Snapshot.VIOLET)
	return out

func run(_c: Ctx) -> void:
	for l: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		l.visible = false
	for cmd: String in ["god", "doors", "power", "killall"]:
		dev(cmd)
	dev("calm", {"on": true})
	dev("weapon", {"w": "violet"})
	await wait(1.0)
	await tp(SPOT, YAW)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, YAW)
	var side := Vector3.RIGHT.rotated(Vector3.UP, YAW)
	var at := SPOT + forward * 4.4
	for offset: float in [-1.25, 1.25]:
		dev("spawn", {"n": 1, "ty": "walker", "pos": at + side * offset})
	await wait(1.25)
	dev("freeze", {"on": true})
	dev("slow", {"v": 0.05})
	await wait(0.4)
	var to := at + Vector3.UP
	var middle := Vector3.ZERO
	for z: ZView in ctx.zombies.values():
		middle += z.pos * 0.5
	var from := middle + Vector3.UP * 1.25 - forward * 3.05
	var focus := middle + Vector3.UP * 0.98
	camera(from, focus, 44.0)
	ctx.player.pitch = -0.1
	dev("status", {"id": "burning", "secs": 9.0})
	ctx.send({"t": "flame", "d": ctx.player.eye_pos().direction_to(to - side * 1.25)})
	check(await until(func() -> bool: return _burns(ctx).values().has(1 | Snapshot.VIOLET) and _burns(ctx).values().has(1)), "host sees both " + str(_burns(ctx)))
	await wait(0.5)
	guest.message.connect(_receive)
	guest.start_remote("ws://127.0.0.1:%d" % Args.num("port"), {"name": "Late"})
	if not await until(func() -> bool: return inbox.any(func(m: Dictionary) -> bool: return m.t == "g"), 10.0):
		check(false, "guest joined")
		guest.quit()
		return
	while inbox[0].t != "g":
		inbox.pop_front()
	var prepared := preload("res://client/game_load.gd").new()
	prepared.configure(inbox.pop_front(), guest.my_id)
	prepared.start()
	while prepared.thread.is_alive():
		await frames(1)
	prepared.join()
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = get_window().size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	other = Game.new()
	view.add_child(other)
	other.setup(guest, prepared)
	other.ctx.player.auto = true
	other.ctx.player.set_process(false)
	other.get_node("RemotePlayers").process_mode = Node.PROCESS_MODE_DISABLED
	other._add(other.ctx.world, "WorldView")
	other._add(preload("res://client/crowd/crowd.gd").new(), "Crowd")
	other._add(SpellCasting.new(), "Abilities")
	for l: CanvasLayer in view.find_children("*", "CanvasLayer", true, false):
		l.visible = false
	other.ctx.camera.look_at_from_position(from, focus)
	other.ctx.camera.fov = 44.0
	for m: Dictionary in inbox:
		other.on_message(m)
	check(not inbox.any(func(m: Dictionary) -> bool: return m.get("k") == "ignite"), "no ignite for the guest")
	await wait(1.2)
	check(_burns(ctx) == _burns(other.ctx) and _burns(ctx).size() == 2, "late guest " + str(_burns(other.ctx)))
	await shot("host")
	view.get_texture().get_image().save_png("res://.shots/late_fire/guest.png")
	shots += 1
	guest.quit()
	other.ctx.dispose()
	view.free()
	await frames(2)
