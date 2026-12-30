extends "res://tests/scenarios/creatures_crowd.gd"
## The same moment in both looks: changes the look of the running game (WorldLook.choose) and takes each picture twice, .shots/look_ab/<name>_today.png and _dark.png.
## tools/run.sh --dev --scenario=look_ab --map=resort --port=8271 --quality=high --res=1600x900 · --only=close,hall,.. · --looks=dark · --off: before the power is on

## name: eye, target, where a crowd stands (metres in front, sideways)
const VIEWS := {
	"hall": [Vector3(49, 1.65, 53), Vector3(29, 2.4, 43), [[6.0, -1.6], [8.0, 0.4], [11.0, -1.5], [12.0, 1.2], [15.0, -1.0], [17.0, 0.6], [20.0, -0.5]]],
	"aisle": [Vector3(56, 1.65, 50.6), Vector3(36, 1.7, 51), [[5.0, 1.3], [7.0, -1.4], [9.0, 0.2], [12.0, 1.5], [13.0, -1.0], [16.0, 0.4], [19.0, -0.9], [22.0, 0.8]]],
	"close": [Vector3(47, 1.6, 51), Vector3(37, 1.45, 51), [[1.7, -0.75], [1.9, 0.75], [2.9, 0.0], [4.4, -1.7], [4.6, 1.5]]],
	"pool": [Vector3(43, 1.65, 36.5), Vector3(42, 3.0, 14), []],
	"desk": [Vector3(41, 1.65, 54.5), Vector3(41, 2.5, 38), []],
	"up": [Vector3(47, 5.65, 39), Vector3(41, 1.5, 52), [[8.0, 0.0], [10.0, 2.0], [11.0, -3.0]]],
}

func run(_c: Ctx) -> void:
	ctx.on("snapshot", func(_s: Dictionary) -> void:
		for id: int in _own:
			ctx.zombies[id] = _own[id])
	dev("god")
	dev("freeze", {"on": true})
	if not Args.has("off"):
		dev("power")
		await wait(2.4)
	ctx.hud.visible = false
	ctx.weapons.set_process(false)
	ctx.weapons.view.visible = false
	ctx.weapons.view.set_process(false)
	ctx.player.free_cam = true
	for n: Node in ctx.crowd.get_children():
		if n is CanvasLayer:
			n.visible = false
	var looks: PackedStringArray = Args.text("looks", "today,dark").split(",")
	for v: String in VIEWS:
		if Args.has("only") and not Args.text("only").split(",").has(v):
			continue
		var eye: Vector3 = VIEWS[v][0]
		var way: Vector3 = ((VIEWS[v][1] - eye) * Vector3(1, 0, 1)).normalized()
		var side := Vector3(-way.z, 0, way.x)
		clear()
		var i: int = 0
		for p: Array in VIEWS[v][2]:
			var at: Vector3 = eye + way * p[0] + side * p[1]
			at.y = ctx.grid.floor_at(at + Vector3(0, 0.5 if v != "up" else -3.0, 0))
			var z: ZView = add(["walker", "runner", "walker", "spitter", "walker", "brute", "walker", "runner"][i % 8], at, 900 + i)
			z.seed = i * 7 + 2
			face(z, atan2(-way.x, -way.z))
			i += 1
		ctx.camera.look_at_from_position(eye, VIEWS[v][1])
		for look: String in looks:
			WorldLook.choose(1.0 if look == "dark" else 0.0, false)
			ctx.camera.look_at_from_position(eye, VIEWS[v][1])
			await wait(0.45)
			await shot("%s%s_%s" % [v, Args.text("tag"), look])
	check(ctx.world.env.ssr_enabled == (looks[-1] == "dark"), "the sky followed the last look")
