extends Scenario
## Exercise the client on an actual map. No audio device needed with --headless.
func options() -> Dictionary:
	return {"map":"classic","seed":11}

func run(c: Ctx) -> void:
	var audio: Variant = c.audio
	check(audio != null,"game installed audio")
	if audio == null:
		return
	if DisplayServer.get_name() == "headless":
		audio._activate()
	await wait(0.25)
	check(audio._ambience > 0 and audio._zone != "","map bed " + audio._zone)
	check(audio._music.size() > 0,"playing music")
	var here := c.player.pos
	var h: int = audio.loop("surface_ice",{"pos":here+Vector3.RIGHT*2.0})
	await wait(0.23)
	var v: Variant = audio._active.get(h)
	check(v != null,"nearby surface is audible")
	if v:
		# The spawn depends on the map layout. Find a real wall within the falloff radius.
		var ear := c.camera.global_position
		var wall := INF
		var dir := Vector3.RIGHT
		for i in 16:
			var d := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.0)
			var r := c.grid.ray(ear,d,16.0)
			if r < wall:
				wall = r
				dir = d
		audio.move(h,ear+dir*(wall+1.4)-Vector3.UP*0.25)
		await wait(0.42)
		check(wall < 16 and v.node.bus == "Occluded SFX","wall at %.1f m, bus %s" % [wall,v.node.bus])
		audio.move(h,ear+dir*minf(wall*0.5,2.0))
		await wait(0.36)
		check(v.node.bus == "SFX","clear line restores highs")
		audio.stop(h,true)
	c.sound("jump")
	c.sound("step")
	c.sound("pin")
	c.sound("throw")
	c.sound("knifeDraw")
	c.sound("gun_mag_in")
	c.sound("gun_bolt_home")
	c.sound("ui_click")
	await press("fire")
	await wait(0.42)
	await press("reload")
	await wait(1.82)
	check(audio._missing.is_empty(),"no unresolved animation sound")
	check(not audio._active.has(h),"surface faded out")
	check(audio._active.size() < 24,"bounded voices")
	c.audio = null
	audio.queue_free()
	await wait(0.38)
