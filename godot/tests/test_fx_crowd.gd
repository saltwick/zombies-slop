extends TestCase
## Check the packed data consumed by the renderer, including the last frame after zdie.

const Crowd := preload("res://client/crowd/crowd.gd")

func test_crowd_burn_palette_and_expiry() -> void:
	await tree.process_frame
	var ctx := Ctx.new()
	var c := Crowd.new()
	tree.root.add_child(c)
	c.set_process(false)
	ctx.camera = Camera3D.new()
	c.add_child(ctx.camera)
	c.setup(ctx)
	for id: int in [1, 2]:
		var z := ZView.new()
		z.id = id
		z.seed = 255
		z.pos = Vector3(id - 1, 0, -4)
		z.status = 1
		ctx.zombies[id] = z
	ctx.zombies[2].status |= Snapshot.VIOLET
	c._process(0.02)
	var batch: Variant = c._models.walker.batches[0]
	eq(int(batch.data[19]), 0xff0001, "ordinary fire keeps its palette and seed")
	eq(int(batch.data[39]), 0xff8001, "the same instance row includes violet")
	ctx.time = 10.0
	c._refresh = true
	c._process(0.02)
	eq(int(batch.data[39]), 0xff8001, "no local timeout")
	ctx.zombies[2].status = 1
	c._refresh = true
	c._process(0.02)
	eq(int(batch.data[39]), 0xff0001, "longer ordinary burn remains")
	ctx.emit("zdie", {"id": 2, "how": "gun", "bits": 1 | Snapshot.VIOLET})
	eq(c._dead[0].style, 0xff8001, "a burning corpse keeps the gun colour")
	c.free()

func test_spit_radius_and_arrival_match_warning() -> void:
	var ctx := Ctx.new()
	var globs := BossGlobs.new()
	var danger := DangerMarks.new()
	danger.setup(ctx)
	globs.setup(ctx, danger)
	var r := float(Data.row("ai", "spit")["radius"])
	globs.spit({"from": Vector3.UP, "to": Vector3.ZERO, "dur": 1.25}, "goo", r)
	eq(danger.live[0].r, r, "warning uses sim radius")
	eq(globs._live[0].radius, r, "splash uses sim radius")
	eq(globs._live[0].secs, danger.live[0].hit - ctx.time, "flight ends with the warning")
	globs.free()
	danger.free()
