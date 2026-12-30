extends Scenario
## Exercise the real mixer against Godot's Dummy driver, without starting a server.
const Mixer := preload("res://client/audio.gd")

func needs_game() -> bool:
	return false

func run(_ctx: Ctx) -> void:
	var c := Ctx.new()
	c.camera = Camera3D.new()
	add_child(c.camera)
	c.grid = MapGrid.compile(Data.map("classic"))
	c.ground = GroundPatches.new()
	c.on("surf",c.ground.on_surf)
	c.my_id = 7
	c.G = {"phase":"lobby"}
	var mixer := Mixer.new()
	add_child(mixer)
	mixer.setup(c)
	if DisplayServer.get_name() == "headless":
		check(mixer.play("pistol") == 0 and mixer.get_child_count() == 0,"headless is silent")
		mixer._activate()
	var bad := PackedStringArray()
	var clips := 0
	for name_: String in Data.t("sounds"):
		var row := Data.row("sounds",name_)
		if row.has("alias"):
			continue
		for path: String in row.files:
			var stream: AudioStream = mixer._stream(path,row.loop)
			if stream == null or stream.get_length() < 0.01 or (row.loop and not stream.loop):
				bad.append(path)
			clips += 1
	for key in E.WEAPONS:
		if not Data.t("sounds").has(key):
			bad.append(key)
	for key: String in Data.t("spells"):
		if not key.begins_with("_"):
			for suffix in ["_cast","_loop","_impact","_end"]:
				if not Data.t("sounds").has(key+suffix):
					bad.append(key+suffix)
	for key: String in Data.t("reactions"):
		if not Data.t("sounds").has("react_"+key):
			bad.append(key)
	check(bad.is_empty(),"%d clips and game cue IDs, missing %s" % [clips,bad])
	await wait(0.14)
	check(mixer._song == "menu","menu state")
	c.G = {"phase":"play","inter":0}
	for i in 150:
		var z := ZView.new()
		z.id = i
		z.pos = Vector3(0.1*i,0,-2)
		z.state = E.ZS.ATTACK
		c.zombies[i] = z
	await wait(0.27)
	check(mixer._active.size() <= 10,"crowd of 150 used %d voices" % mixer._active.size())
	check(mixer._music.size() == 3,"combat layers remain live")
	var low := 100.0
	var high := 0.0
	for h in mixer._music:
		var v: Mixer.Voice = mixer._active.get(h)
		if v:
			var p: float = v.node.get_playback_position()
			low = minf(low,p)
			high = maxf(high,p)
	check(high > 0 and absf(high-low) < 0.024,"stem spread %.4f s" % (high-low))
	var pos := Vector3(0,0,-4)
	var h := mixer.loop("surface_fire",{"pos":pos})
	mixer.stop(h)
	var fresh := mixer.loop("surface_fire",{"pos":pos})
	mixer.stop(h)
	check(h > 0 and fresh > h and mixer._active.has(fresh),"stale handle cannot stop new stream")
	mixer.stop(fresh)
	check(mixer.play("pistol",{"pos":Vector3.ONE*99}) == 0,"distance cull")
	var shot := mixer.play("pistol")
	check(shot > 0 and mixer.play("pistol") == 0,"duplicate shot debounced")
	var index: int = mixer._last.pistol
	await wait(0.09)
	mixer.play("pistol")
	check(mixer._last.pistol != index,"variation rotation")
	for k in E.WEAPONS:
		mixer.play(k,{"pos":pos})
	check(mixer.play("rotWarn",{"pos":pos}) > 0,"threat can take a voice")
	c.emit("boss",{"a":"sweep","wait":0.1,"dur":0.7})
	c.emit("surf",{"a":"add","id":3,"kind":"live_water","pos":pos})
	c.emit("react",{"kind":"steam_bath","pos":pos})
	c.emit("case",{"pid":7})
	c.emit("cast",{"pid":7,"spell":"firewall","a":"hold"})
	c.emit("cast",{"pid":7,"spell":"firewall","a":"release"})
	c.emit("card",{"c":"gary","pid":7})
	c.emit("box",{"state":"moving","at":"box0"})
	c.emit("llama",{"a":"spawn","pos":pos})
	c.emit("round",{"special":"hound"})
	c.emit("zdie",{"by":7,"pos":pos,"ty":"walker"})
	c.G.boss = {"stage":2}
	await wait(0.23)
	check(mixer._song == "boss2" and mixer._duck > 0,"boss and sidechain")
	c.emit("surf",{"a":"end","ids":[3]})
	check(mixer._surfaces.is_empty(),"patch handles released")
	check(mixer._missing.is_empty(),"no missing sounds")
	c.dispose()
	mixer.queue_free()
	# Give the audio thread time to release streams handed to it in the last buffer.
	await wait(0.32)
