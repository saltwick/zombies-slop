extends "res://tests/scenarios/creatures_crowd.gd"
## Can you read a fight here? The real crowd at 8, 14 and 20 m in front of given views, then the same with everybody just hit. HUD off, power on.
## --map=resort --views=x,y,z/x,y,z+.. (eye / target) --quality=low|high --tag=NAME · --old: rim and flash as they were before the art pass, to compare.

func run(_c: Ctx) -> void:
	ctx.on("snapshot", func(_s: Dictionary) -> void:
		for id: int in _own:
			ctx.zombies[id] = _own[id])
	dev("god")
	dev("power")
	dev("freeze", {"on": true})
	await wait(2.6)
	ctx.hud.visible = false
	ctx.weapons.set_process(false)
	ctx.weapons.view.visible = false
	ctx.weapons.view.set_process(false)
	ctx.player.free_cam = true
	var crowd: Node = null
	for n: Node in get_tree().root.find_children("*", "", true, false):
		if n.get_script() and str(n.get_script().resource_path).ends_with("client/crowd/crowd.gd"):
			crowd = n
	if Args.has("old"):
		var made: Dictionary = {}
		for m: ShaderMaterial in crowd._materials:
			if not made.has(m.shader):
				var s := Shader.new()
				s.code = m.shader.code.replace("figure_light(c, dot(normalize(NORMAL),VIEW), length(VERTEX))", "rim * vec3(0.09,0.18,0.25)").replace("(c*0.7 + vec3(0.95,0.62,0.42)*rim)*effects.x", "vec3(1.35,0.6,0.38)*effects.x")
				made[m.shader] = s
			m.shader = made[m.shader]
	var k: int = 0
	for v: String in Args.text("views").split("+", false):
		var p: Array = Array(v.split("/")).map(func(t: String) -> Vector3: return Vector3(float(t.get_slice(",", 0)), float(t.get_slice(",", 1)), float(t.get_slice(",", 2))))
		clear()
		var way: Vector3 = ((p[1] - p[0]) * Vector3(1, 0, 1)).normalized()
		var side := Vector3(-way.z, 0, way.x)
		var i: int = 0
		for far: float in [8.0, 14.0, 20.0]:
			for x: float in {8.0: [-0.34, 0.34], 14.0: [-0.2, -0.08, 0.2], 20.0: [-0.03, 0.02, 0.07, 0.12]}[far]:
				var at: Vector3 = p[0] + way * far + side * x * far
				at.y = ctx.grid.floor_at(at + Vector3(0, 0.5, 0))
				if ctx.grid.node_at(at) >= 0:
					var z: ZView = add(["walker", "runner", "walker", "spitter", "brute"][i % 5], at, 900 + i)
					z.seed = i * 5
					face(z, atan2(-way.x, -way.z))
				i += 1
		ctx.camera.look_at_from_position(p[0], p[1])
		await wait(0.9)
		await shot("fight_%s_%d" % [Args.text("tag"), k])
		for z: ZView in mine():
			if z.view:
				z.view.flash = 1.0
		await frames(1)
		await shot("fight_%s_%d_hit" % [Args.text("tag"), k])
		k += 1
