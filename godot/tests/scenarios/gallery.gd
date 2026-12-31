extends "res://tests/scenarios/effects_ab.gd"
## tools/gallery.sh starts this scenario. Inherit the existing staging and replace its silent recorder.
var recorder := AudioEffectRecord.new()
var take: String
var lag: float
var drop: Dictionary = {}
var fake_hp := -1
var subject: ZView
var charge_target := Vector3.INF
var furious := false
var floor_id := 9900
var hud: Array[CanvasLayer] = []

func run(_c: Ctx) -> void:
	out = ProjectSettings.globalize_path("res://.shots/gallery/.raw")
	for l: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not ctx.fx.is_ancestor_of(l) and not l is DiveOverlay and l.visible:
			if not l.get_script() or not l.get_script().resource_path.ends_with("perf_overlay.gd"):
				hud.append(l)
			l.visible = false
	Settings.values.vol_music = 0.0
	Settings.values.fov = 92.0
	Settings.values.flashes = 1.0
	Settings.changed.emit("vol_music")
	AudioServer.add_bus_effect(0, recorder)
	for c: String in ["god","points","doors","power","killall"]:
		if c == "power" and "poweron" in Args.text("only").split(","):
			continue
		if c not in Args.text("only").split(",") and not (c == "doors" and "door" in Args.text("only")):
			dev(c)
	dev("calm", {"on":true})
	dev("points",{"n":60000})
	await wait(1.4)
	ctx._handlers["g"].push_front(func(_e: Dictionary) -> void:
		if not drop.is_empty() and not ctx.G.drops.has(drop):
			ctx.G.drops.append(drop)
		if fake_hp >= 0:
			ctx.me["hp"] = fake_hp)
	# Mirror movement into both interpolation endpoints after each snapshot.
	ctx.on("snapshot",func(_e: Dictionary) -> void:
		if not subject:
			return
		subject.y0 = YAW
		subject.y1 = YAW
		if charge_target.is_finite():
			subject.p0 = charge_target
			subject.p1 = charge_target
		if furious:
			subject.hp = 20)
	for id: String in Args.text("only").split(","):
		take = id + ("_dark" if Args.text("look") == "dark" else "")
		for attempt: int in 3:
			lag = 0.0
			await _stage(id)
			if lag < 0.078 or id in ["door","poweron","quest","portal","descent","win","hud_level"] or key_once(id):
				break
			print("Retaking ",take," after ",lag," gap")
			await wait(4.2 if id in ["gun_bees","signature_bees"] else 0.5)

func key_once(id: String) -> bool:
	return id.begins_with("machine_") or id.begins_with("ride_")

func _stage(id: String) -> void:
	var key := id.get_slice("_",0)
	var item := id.trim_prefix(key + "_")
	match key:
		"boss","llama": await _creature(key,item)
		"ride": await _ride(item)
		"mate": await _mate(item)
		"machine": await _machine(item)
		"pet": await _pet(item)
		"enemy": await _enemy(item)
		"blip": await _teleport(item)
		"signature": await _signature(item)
		"stress":
			if item.begins_with("play_"):
				await _play_stress(item == "play_on")
			else:
				await _stress(item == "on")
		"gun": await _weapon(item)
		"spell","glow": await _magic(item,key == "glow")
		"boom": await _boom(id,item)
		"card": await _play_card(item)
		"status","death","surface","react": await _target(key,item)
		"knife","glove","drink","gum","drop","hud": await _gear(key,item)
		_: await call("_"+id)

func _crowd(n: int, near: float = 5.0, ty: String = "walker") -> void:
	dev("killall")
	await tp(SPOT, YAW)
	dev("slow",{"v":2.0})
	dev("freeze", {"on":false})
	for i: int in n:
		dev("spawn", {"n":1,"ty":ty,"pos":_fwd(near + 1.45 * int(i/3), [0,-1.45,1.45][i%3])})
	await wait(0.58 if n else 0.10)
	dev("slow",{"v":1.0})
	dev("freeze", {"on":true})
	await wait(0.2)
	if n:
		check(ctx.zombies.size() > 0,"crowd for " + take)

func _weapon(w: String) -> void:
	ctx.abilities.reset()
	await _hold(w)
	await _crowd(9, 3.8 if w == "blade" else 6.1)
	_pose(-0.09)
	if w == "cards":
		dev("card", {"l":["bunny"],"free":true})
	await wait(0.21)
	var dur: float = {"freezer":4.4,"hole":4.8,"bees":3.6,"violet":3.2,"yeet":3.3,"seeker":3.5,"shield":3.6}.get(w,2.2)
	var firing: float = {"freezer":3.55,"seeker":1.55,"violet":1.9,"yeet":0.4}.get(w,0.92 if Data.row("weapons",w).auto else 0.08)
	await _roll(take,dur,func() -> void:
		if w == "shield":
			await press("ads",0.65)
			await wait(0.2)
		await press("fire", firing)
		if w == "yeet":
			await wait(0.2)
			press("reload"))

func _roll(_id: String, secs: float, go: Callable) -> void:
	var dir := out.path_join(take)
	if FileAccess.file_exists(dir.path_join("seen")):
		DirAccess.remove_absolute(dir.path_join("seen"))
	DirAccess.make_dir_recursive_absolute(dir)
	FileAccess.open(dir.path_join("recording"),FileAccess.WRITE).close()
	var times: Array[float] = []
	var jobs: Array[int] = []
	var keys := {}
	var serial: int = ctx.audio._serial
	var duration := maxf(2.2,secs)
	await RenderingServer.frame_post_draw
	recorder.set_recording_active(true)
	var start := Time.get_ticks_usec()
	var gone := false
	while true:
		var t := (Time.get_ticks_usec()-start)*0.000001
		if t >= duration:
			break
		if fake_hp >= 0:
			ctx.me["hp"] = fake_hp
		if t >= times.size()/FPS:
			var img := get_viewport().get_texture().get_image()
			var file := dir.path_join("%04d.jpg" % times.size())
			if times.size():
				lag = maxf(lag,t-times.back())
			times.append(t)
			jobs.append(WorkerThreadPool.add_task(func() -> void: img.save_jpg(file,0.95)))
		if not gone and t >= 0.30:
			gone = true
			go.call()
		if ctx.audio._serial != serial:
			for h: int in ctx.audio._active:
				if h > serial:
					keys[ctx.audio._active[h].key] = true
			serial = ctx.audio._serial
		await RenderingServer.frame_post_draw
	recorder.set_recording_active(false)
	var wav := recorder.get_recording()
	if absf(duration-wav.get_length())>0.10:
		lag = 1.0
	wav.save_to_wav(dir.path_join("audio.wav"))
	for j: int in jobs:
		WorkerThreadPool.wait_for_task_completion(j)
	var meta := FileAccess.open(dir.path_join("take.json"),FileAccess.WRITE)
	meta.store_string(JSON.stringify({"times":times,"duration":duration,"sounds":keys.keys()}))
	meta.close()
	DirAccess.remove_absolute(dir.path_join("recording"))
	print("SAVED ",take," frames=",times.size()," audio=",wav.get_length())

func _hold(id: String, pap: bool = false) -> void:
	if ctx.weapons.current != id:
		dev("weapon", {"w":id,"tier":3,"pap":pap})
		check(await until(func() -> bool: return ctx.weapons.current == id, 3.0),"got "+id)

func _magic(name_: String, upgraded: bool) -> void:
	ctx.abilities.reset()
	var up := name_ if upgraded else ""
	var id: String = Data.row("glowups",up).spell if upgraded else name_
	var luck := {"mallet":"mallet","fizzle":"fizzle"}.get(id,"anvil") as String
	if id in ["mallet","fizzle"]:
		id = "toon_trouble"
	dev("forget")
	dev("rest")
	ctx.player.mana = ctx.player.max_mana
	ctx.abilities.cds.clear()
	await _hold("golden" if up in ["ice_shatter","fire_burst"] else ("minigun" if up == "ice_wall_shards" else "pistol"))
	if id != "blip":
		dev("spell", {"id":id,"slot":0,"luck":luck})
		if upgraded:
			dev("glow",{"id":up})
	await _crowd(12 if up != "hole_heavy" else 4,7.5 if id not in ["ward","bubble","frost_shot"] else 6.3,"brute" if up == "hole_heavy" else "walker")
	if id != "blip":
		check(ctx.abilities.carries(id),"learned "+id)
		ctx.abilities.select("x",id)
	dev("freeze",{"on":id not in ["ward","bubble","pocket_hole","firewall"]})
	var target: float = {"fireball":1.05,"chain_lightning":1.2,"frost_shot":0.1,"ice_wall":0.0}.get(id,0.18)
	look_at(_fwd(6.3)+Vector3.UP*target)
	if up == "chain_bullets":
		# The arcs run across their chests. Frame the first row from the side
		# so it is possible to follow both jumps away from the hit.
		camera(_fwd(3.1,-1.4)+Vector3.UP*1.45,_fwd(6.5)+Vector3.UP*1.05,40)
	if up in ["ice_slide","ice_rink"]:
		_pose(0.09)
	if up == "ice_rink":
		camera(_fwd(-1.6,2.1)+Vector3.UP*2.4,_fwd(5)+Vector3.UP*1.0,65)
	if id == "bubble" and up != "hamster":
		camera(_fwd(-2.2,3.2)+Vector3.UP*2.2,_fwd(3.0)+Vector3.UP,65.0)
	await wait(0.18)
	var secs: float = {"firewall":3.7,"ice_wall":3.4,"pocket_hole":4.1,"ward":3.5,"bubble":3.2,"halo":3.0,"toon_trouble":3.1}.get(id,2.6)
	secs = {"fireball_charge":3.6,"fireball_nuke":4.8,"chain_ball":4.0,"beam_walk":3.4,"ice_wall_shards":4.1,"ice_slide":3.1,"ice_rink":3.1,"toon_piano":4.0}.get(up,secs)
	var length: float = {"firewall":1.48,"ice_wall":0.52,"ward":1.95,"bubble":0.28}.get(id,0.1)
	length = {"fireball_charge":1.34,"fireball_nuke":2.56,"ice_slide":1.9,"ice_rink":1.9}.get(up,length)
	await _roll(take,secs,func() -> void:
		if id == "blip":
			await press("blip",0.68)
			return
		if up == "chain_bullets":
			for i: int in 4:
				await press("fire")
				await wait(0.38)
			return
		if id == "firewall":
			create_tween().tween_method(func(k: float) -> void: ctx.player.yaw = YAW+k,0.48,-0.48,1.25)
		if id == "ward" or up == "hamster":
			press("move_forward",1.3)
		await press("cast",length)
		if up == "ice_wall_topple":
			await wait(0.9)
			press("cast")
		if up in ["ice_wall_shards","ice_shatter","fire_burst","halo_choir"]:
			await wait(0.74)
			_pose(-0.1)
			press("fire",1.65 if up == "ice_wall_shards" else 0.12))
	camera(Vector3.INF)
	hold("move_forward",false)
	hold("fire",false)
	# These survive the cast and keep hurting the next group even if the
	# player forgets the spell. Let the host finish them between takes.
	if id == "firewall" or up == "chain_ball":
		var row := Data.row("spells",id)
		var life := float(row.ttl if id == "firewall" else row["with"].ball.ball_secs)
		await wait(maxf(0.0,life + length + 0.6 - secs))

func _play_card(id: String) -> void:
	await _hold("cards")
	await _crowd(9,7.6)
	if id == "bunny":
		camera(_fwd(-1.35,2.4)+Vector3.UP*1.6,_fwd(3.7)+Vector3.UP*0.6,53)
		dev("freeze",{"on":false})
	elif id == "fusion":
		look_at(_fwd(3.7))
		await wait(0.2)
		camera(_fwd(0.1,2.1)+Vector3.UP*1.55,_fwd(3.7)+Vector3.UP*1.15,44)
	elif id == "nurse":
		camera(_fwd(-0.65,3.0)+Vector3.UP*1.4,_fwd(2.5)+Vector3.UP*0.9,66)
	dev("card", {"l":[id],"free":true})
	look_at(_fwd(4.3) if id in ["monitor","mat","clamp"] else _fwd(8)+Vector3.UP*1.25)
	await wait(0.54)
	var secs: float = {"rent":6.8,"moth":4.1,"kettle":4.2,"gary":4.2,"fusion":4.0}.get(id,3.4)
	await _roll(take,secs,func() -> void:
		if id in ["clamp","mat","monitor","kettle","gary","moth","rent"]:
			dev("freeze",{"on":false})
		if id == "rent":
			await press("fire")
			await wait(0.76)
			await press("fire")
			await wait(0.76)
		await press("fire")
		if id == "nurse":
			await wait(0.62)
			dev("killall"))
	camera(Vector3.INF)
	# Putting the deck away prevents a tray from covering the next effect.
	await _hold("pistol")
	if id in ["moth","kettle","fusion","monitor","gary","bunny"] and "card_"+id != Args.text("only").split(",")[-1]:
		dev("slow",{"v":2.0})
		await wait({"gary":1.3,"bunny":12.0,"fusion":22.0}.get(id,7.5))
		dev("slow",{"v":1.0})

func _patch(kind: String, at: Vector3, r: float, action: String = "add") -> void:
	if action == "add":
		floor_id += 1
	ctx.emit("surf",{"a":action,"id":floor_id,"pos":at,"kind":kind,"r":r,"ttl":3.6,"by":ctx.my_id})

func _violet_death(dies: bool) -> void:
	await _hold("violet")
	await _crowd(3,5.8,"walker" if dies else "brute")
	if ctx.zombies.is_empty():
		return
	var z: ZView = ctx.zombies.values()[0]
	var focus := z.pos + Vector3.UP*1.1
	look_at(focus)
	camera(focus+Vector3(sin(YAW),0.10,cos(YAW))*3.6,focus,45)
	await wait(0.25)
	await _roll(take,3.1,func() -> void:
		await press("fire",0.08)
		check(await until(func() -> bool: return (z.status & Snapshot.VIOLET)!=0,0.7),"host marked violet fire")
		if dies:
			await wait(0.25)
			press("fire",1.55))
	camera(Vector3.INF)

func _target(key: String, id: String) -> void:
	if id in ["flame","violet"]:
		await _violet_death(key=="death")
		return
	await _hold("pistol")
	var floor_effect := key in ["surface","react"]
	if not floor_effect or ctx.zombies.size() != 3 or ctx.zombies.values()[0].pos.distance_to(_fwd(4.8)) > 2.5 or ctx.zombies.values()[0].status:
		await _crowd(3,6.5 if floor_effect else 5.0)
	_pose(-0.29 if floor_effect else -0.31)
	if not floor_effect:
		camera(_fwd(0.15,-0.7)+Vector3.UP*1.45,_fwd(3.5)+Vector3.UP*0.78,48.0)
	if id in ["tiny","stomp","pinned"] and not ctx.zombies.is_empty():
		var middle: Vector3 = ctx.zombies.values()[0].pos
		var eye := middle+Vector3(sin(YAW),0.0,cos(YAW))*2.13
		camera(eye+Vector3.UP*0.74,middle+Vector3.UP*(0.67 if id=="pinned" else 0.37),42)
	var pos := _fwd(4.5)
	var r := 2.1
	var reaction := Data.row("reactions",id)
	var first := floor_id+1
	if key == "react":
		if reaction.when == "surface":
			_patch(reaction.b,pos,r)
		elif id == "speed_ball":
			_patch("bubble",pos,r)
		else:
			dev("status",{"id":reaction.b,"secs":3.6})
		await wait(0.55)
	if key == "death" and id in ["ice","flatten","stomp","burn"]:
		dev("status", {"id":{"ice":"frozen","flatten":"flattened","stomp":"tiny","burn":"burning"}[id],"secs":4})
		await wait(0.4)
	await _roll(take,2.35,func() -> void:
		match key:
			"death":
				if id == "fling":
					for z: ZView in ctx.zombies.values().duplicate():
						ctx.emit("zdie",{"id":z.id,"ty":z.type,"how":"gun","gum":1.2,"pos":z.pos,"dir":(z.pos-SPOT).normalized()})
				else:
					_kill_near(SPOT,22,id)
			"status":
				dev("status",{"id":id,"secs":3.0})
				if id == "pinned":
					var ids := []
					for zid: int in ctx.zombies:
						ids.append([zid,2.7])
					ctx.emit("cfx",{"a":"clamp","pos":_fwd(3.5),"ids":ids})
				if id == "pulled":
					var p := _fwd(3.5,1.2)
					_patch("hole",p,1.5)
					await wait(0.55)
					for z: ZView in ctx.zombies.values().duplicate():
						ctx.emit("fall",{"id":z.id,"pos":p,"surf":floor_id,"r":1.5})
				if id in ["blinded","tripped","dancing","pinned"]:
					dev("freeze",{"on":false})
			"surface":
				_patch(id,pos,r)
			"react":
				ctx.emit("react",{"kind":id,"by":ctx.my_id,"r":r,"pos":pos})
				if reaction.has("morph"):
					_patch(reaction.morph,pos,r*float(reaction.get("grow",1.0)),"morph")
				if reaction.has("ends"):
					ctx.emit("surf",{"a":"end","ids":[floor_id]})
				for extra: Dictionary in reaction.get("result",[]):
					_patch(extra.kind,pos,r*float(extra.get("grow",1.0)))
				for status: Array in reaction.get("burst",{}).get("statuses",[]):
					dev("status",{"id":status[0],"secs":status[1]})
				if id.begins_with("shatter"):
					_kill_near(SPOT,22,"ice")
				if id == "paper_planes":
					_kill_near(SPOT,22,"gust")
				if id == "overcharge":
					var pts := [_fwd(0.4,0.3)+Vector3.UP]
					for z: ZView in ctx.zombies.values():
						pts.append(z.pos+Vector3.UP)
					ctx.emit("chain",{"pts":pts,"look":"spark"})
		return)
	camera(Vector3.INF)
	if floor_id >= first:
		ctx.emit("surf",{"a":"end","ids":range(first,floor_id+1)})
		await wait(0.34)

func _hud(on: bool) -> void:
	for layer: CanvasLayer in hud:
		if is_instance_valid(layer):
			layer.visible = on

func _gear(key: String, id: String) -> void:
	await _hold("pistol")
	await _crowd(6 if key == "gum" and id != "rocket" else 0,5.4)
	_pose(-0.1)
	if key == "glove":
		dev("gloves",{"w":id})
		await wait(0.25)
	if key == "knife":
		if ctx.weapons.knife_out:
			await press("slot1")
			await wait(0.45)
		dev("knife",{"w":id})
		await wait(0.28)
	if key == "gum":
		if id=="rocket":
			for i: int in 36:
				var d := Vector3.FORWARD.rotated(Vector3.UP,i*PI/18)
				var plan := GumRules.rocket_plan(ctx.grid,ctx.player.eye_pos(),d,ctx.player.pos.y)
				if not plan.is_empty() and plan.dist > 6:
					look_at(plan.at)
					break
		dev("gum",{"n":1,"v":15})
		await wait(1.25)
	if key == "drop":
		_pose(-0.32)
	if key == "hud":
		if id in ["points","hit"]:
			await _crowd(12,6.1)
			_pose(-0.09)
		_hud(true)
		ctx.hud.part("HudBanner").clear()
	await _roll(take,{"knife":3.8,"glove":2.6,"gum":2.7,"drop":3.3,"hud":3.1}.get(key,2.25),func() -> void:
		match key:
			"knife":
				await press("slot4")
				await wait(0.62)
				await press("inspect")
				await wait(1.8)
				press("fire")
			"glove": press("inspect")
			"drink": ctx.emit("bar",{"pid":ctx.my_id,"drink":id})
			"gum":
				# Noodle reads these trigger fields while Weapons.press blocks them with full hands.
				if id in ["rocket","bazooka"]:
					ctx.weapons.right = true
				else:
					ctx.weapons.held = true
					ctx.weapons.clicked = 0.1
				await wait(1.45 if id == "gatling" else 0.12)
				ctx.weapons.held = false
				ctx.weapons.right = false
			"drop":
				drop = {"id":9910,"kind":id,"pos":_fwd(2.7),"t":8.0,"n":500,"w":"ak","tier":3,"from":_fwd(4.0)+Vector3.UP,"air":0.52,"fly":0.52}
				ctx.emit("g",ctx.G)
				await wait(1.45)
				drop = {}
				if id == "gun":
					dev("give",{"w":"ak","tier":3})
				elif id == "points":
					dev("points",{"n":500})
				else:
					dev("drop",{"kind":id})
			"hud":
				match id:
					"hurt","low":
						fake_hp = 12 if id == "low" else 64
						ctx.emit("dmg",{"pid":ctx.my_id,"from":_fwd(2,-3),"amt":100-fake_hp})
					"hit":
						_pose(-0.18)
						await press("fire")
						ctx.hud.hitmarker(false,false)
						await wait(0.48)
						_pose(-0.09)
						await press("fire")
						ctx.hud.hitmarker(true,true)
					"level":
						dev("glow",{})
						await wait(0.28)
						ctx.hud.glow.open = true
					"round": ctx.emit("round",{"n":7})
					"hounds": ctx.emit("round",{"n":7,"special":"hound"})
					"roundend": ctx.emit("roundend",{})
					"streak":
						for i: int in 5:
							ctx.emit("zdie",{"ty":"walker","id":9101+i,"by":ctx.my_id,"pos":_fwd(5+i),"how":"gun"})
							await wait(0.14)
					"deny": ctx.abilities.deny("spells.no_mana","fireball")
					"points":
						await press("fire")
						await wait(0.35)
						ctx.emit("pts",{"pid":ctx.my_id,"n":500})
					"down":
						ctx.emit("down",{"pid":201})
						await wait(1.1)
						ctx.emit("revived",{"pid":201,"by":ctx.my_id})
					"join":
						ctx.emit("join",{"pid":201,"name":"Pip"})
						await wait(0.35)
						ctx.emit("chat",{"pid":ctx.my_id,"m":"Hello!"})
						await wait(1.25)
						ctx.emit("leave",{"pid":201,"name":"Pip"})
					"chair":
						ctx.emit("chair",{"pid":ctx.my_id,"on":true})
						await wait(1.35)
						ctx.emit("chair",{"pid":ctx.my_id,"on":false})
					"learn":
						ctx.emit("learn",{"kind":"spell","pid":ctx.my_id,"up":"fireball","school":"fire","swap":"ward"})
						await wait(0.3)
						ctx.emit("loot",{"pid":ctx.my_id,"w":"ak","kind":"gun"})
					"quest": ctx.emit("quest",{"key":"quest_hint_boss","step":5})
		return)
	fake_hp = -1
	_hud(false)
	if key == "knife":
		await press("slot1")
		await wait(0.46)
	if key == "gum" or id == "gum":
		dev("gum",{"n":0})
		await wait(0.4)

func _grenade() -> void:
	dev("grenades")
	ctx.abilities.reset()
	await _hold("pistol")
	await _crowd(12,9.2)
	_pose(-0.26)
	await _roll(take,3.5,func() -> void:
		press("grenade",float(Data.row("combat","grenade").fuse)*0.51))

func _creature(ty: String, id: String) -> void:
	await _hold("pistol")
	var big := ty == "boss"
	var dist := 10.5 if big else 9.5
	if id in ["charge","sweep","rain","pull"]:
		dist += 2.1
	await _crowd(1,dist,ty)
	var z: ZView
	for other: ZView in ctx.zombies.values():
		if other.type == ty:
			z = other
	if not z:
		check(false,"missing "+ty)
		return
	subject = z
	var p := z.pos
	var stage := 3 if id in ["sweep","rain","pull","rage","die"] else (2 if id in ["charge","slamwall","stage3"] else 1)
	if big:
		for node: Node in get_tree().root.find_children("*","",true,false):
			if node is BossView and node.rot:
				node.rot.stage = stage
				node.rot.rig.show_body(stage-1)
	if big and id != "rise":
		for view: Node in get_tree().root.find_children("*","",true,false):
			if view is BossView and view.rot:
				view.rot.hold(RotBody.IDLE[stage-1],0.15,1.0,0.0)
				view.rot._hole.visible = false
				view.rot._hole_until = 0.0
	if id in ["shieldoff","blocked","hearts"]:
		dev("spawn",{"ty":"heart","pos":_fwd(6.8,-2.4)})
		await wait(0.8)
	look_at(p+Vector3.UP*(2.9 if big else 1.55))
	await wait(0.66)
	var secs: float = {"stage2":6.85,"stage3":6.85,"die":7.5,"rise":5.3,"rain":4.9,"pull":4.75,"sweep":6.6,"charge":3.5}.get(id,3.1)
	await _roll(take,secs,func() -> void:
		var action: String = {"stage2":"stage","stage3":"stage","circles":"stomp"}.get(id,id)
		var at := _fwd(3.1)
		var delay: float = {"sweep":1.3,"pull":1.1,"rain":0.5}.get(id,0.85)
		var e := {"id":z.id,"a":action,"pos":p if big else at,"dir":(at-p).normalized(),"by":ctx.my_id,
			"dur":{"rise":4.0,"die":5.0,"pull":3.4,"slamwall":2.2}.get(id,6.0),"wait":delay,"n":2 if id=="stage2" else 3,
			"v":11,"len":24 if id=="sweep" else p.distance_to(at),"ang":0.0,"w":0.65,"r":22.0}
		if id == "shieldoff":
			_kill_near(_fwd(6.8,-2.4),1.9,"gun")
		if id == "burst":
			_kill_near(p,3.0,"gun")
			return
		if id == "rage" and not big:
			furious = true
			return
		ctx.emit(ty,e)
		if id == "charge":
			await wait(delay)
			var dest := _fwd(2.9,-1.35)
			var t0 := ctx.time
			while ctx.time-t0 < 1.55:
				charge_target = p.lerp(dest,minf(1.0,(ctx.time-t0)*16.0/p.distance_to(dest)))
				z.p0 = charge_target
				z.p1 = charge_target
				await get_tree().process_frame
		if id == "die":
			await wait(5.0)
			_kill_near(p,3.0,"gun")
		if id == "scream":
			await wait(delay)
			ctx.emit("drain",{"pid":ctx.my_id,"n":40})
			for i: int in 3:
				dev("spawn",{"ty":"runner","pos":_fwd(6.1,(i-1)*1.8)})
		if id in ["throw","spit"]:
			await wait(0.63)
			for i: int in 3:
				ctx.emit("spit",{"id":z.id,"from":p+Vector3.UP*(4.8 if big else 2.1),"to":_fwd(4.2,(i-1)*1.65),"dur":0.78,"t":0.78})
				await wait(0.21)
		if id in ["rain","circles","stomp"]:
			for i: int in (9 if id=="rain" else (2 if id=="circles" else 1)):
				ctx.emit("slam",{"pos":_fwd(5.3+i%3*1.2,(i%3-1)*2.3),"r":3.0,"dur":1.15})
				await wait(0.22 if id == "rain" else 0.65))
	subject = null
	charge_target = Vector3.INF
	furious = false

func _stress(on: bool) -> void:
	Settings.values.flashes = 1.0 if on else 0.0
	Settings.changed.emit("flashes")
	await _crowd(18,5.3)
	dev("spawn",{"ty":"boss","pos":_fwd(10.5)})
	await wait(0.8)
	_pose(0.03)
	await _roll(take,4.0,func() -> void:
		ctx.emit("boss",{"a":"wave","pos":_fwd(10.5),"r":24,"v":11,"wait":0.5})
		ctx.emit("boss",{"a":"scream","wait":0.6})
		var pts := [ctx.player.eye_pos()]
		for z: ZView in ctx.zombies.values():
			pts.append(z.pos+Vector3.UP)
		for i: int in 7:
			var p := _fwd(3.3+i%3,(i%3-1)*1.6)
			ctx.emit("boom",{"pos":p+Vector3.UP*0.55,"r":5,"w":"grenade","by":0})
			ctx.emit("chain",{"pts":pts,"look":"storm"})
			ctx.emit("spell",{"spell":"smite","a":"land","pid":ctx.my_id,"pos":p,"r":3.2,"top":12.0})
			if i == 3:
				ctx.emit("powerup",{"kind":"nuke","by":ctx.my_id})
				_kill_near(SPOT,9.5,"nuke")
			await wait(0.16))
	Settings.values.flashes = 1.0
	Settings.changed.emit("flashes")

# Four players' effects with the normal spell delays and cooldowns. The camera
# player fires the rifle. The other three contribute a chain, a wall and a beam.
func _play_stress(on: bool) -> void:
	Settings.values.flashes = 1.0 if on else 0.0
	Settings.changed.emit("flashes")
	await _hold("rifle")
	await _crowd(21,6.3,"brute")
	_pose(-0.08)
	await wait(0.45)
	floor_id += 1
	var wall := floor_id
	await _roll(take,5.0,func() -> void:
		var start := ctx.time
		for i: int in 22:
			while ctx.time-start < i*0.2:
				await get_tree().process_frame
			if i%2 == 0:
				_pose(-0.08)
				press("fire")
			if i%5 == 2:
				ctx.emit("boom",{"pos":_fwd(5.2,(1-i%3)*1.6)+Vector3.UP*0.32,"r":5.0,"w":"grenade","by":2})
			if i%6 == 1:
				var pts: Array = [_fwd(0.7,-1.3)+Vector3.UP*1.45]
				for z: ZView in ctx.zombies.values().slice(0,7):
					pts.append(z.pos+Vector3.UP*1.3)
				if pts.size()>1:
					ctx.emit("chain",{"pts":pts,"look":""})
			if i%10 in [0,3] and i<20:
				ctx.emit("spell",{"spell":"smite","a":"tell" if i%10==0 else "land","pid":3,"pos":_fwd(5.8,1.0),"r":3.0,"top":12.0,"secs":0.6})
			if i<5:
				var length := (i+1)*1.6
				ctx.emit("surf",{"a":"add","id":wall,"kind":"fire","by":4,"pos":_fwd(6.7,-4.0+length*0.5),"r":0.8,"len":length,"yaw":YAW+PI*0.5,"ttl":6.0}))
	ctx.emit("surf",{"a":"end","ids":[wall]})
	Settings.values.flashes = 1.0
	Settings.changed.emit("flashes")

func _ride(id: String) -> void:
	dev("killall")
	dev("freeze",{"on":false})
	var secs := 4.6
	match id:
		"pump":
			await tp(Vector3(33.6,-4,47),PI*0.5)
			look_at(Vector3(32,-2.6,47))
		"boiler":
			await tp(Vector3(42.7,-4,47),PI*0.5)
			look_at(Vector3(40.6,-2.6,47))
		"wave","steam":
			secs = 7.6
			dev("pumps",{"on":true})
			dev("surge",{"id":id})
			var wave := id == "wave"
			await tp(Vector3(46,0,27) if wave else Vector3(14.4,4,47.4))
			look_at(Vector3(44,1.8,8) if wave else Vector3(7,5.2,53))
			for i: int in (18 if wave else 9):
				var p := Vector3(33+(i%8)*2.25,0,19+int(i/8)*1.6) if wave else Vector3(5.6+i%3*1.5,4,51.4+int(i/3)*1.2)
				dev("spawn",{"ty":"walker","pos":p})
			await wait(1.1)
			dev("freeze",{"on":true})
			if not wave:
				camera(Vector3(9.42,5.85,50.6),Vector3(6.5,5.1,54),70)
		"slide":
			await tp(Vector3(17,8,24.2),0.0)
			ctx.player.pitch = -0.08
			secs = 7.9
		"splash":
			await tp(Vector3(40.5,0.0,16.0))
			camera(Vector3(40.5,1.75,16.0),Vector3(33,0.8,19),58)
			secs = 3.2
		"board":
			await tp(Vector3(30.5,4,9),-PI*0.5)
			ctx.player.pitch = -0.28
		"river":
			await tp(Vector3(8,0,13),0.0)
			look_at(Vector3(9,-0.4,6))
		"lift":
			await tp(Vector3(33.25,0,54),PI*0.5)
			ctx.player.pitch = -0.55
			secs = 3.2
		"slots","jackpot":
			await tp(Vector3(23.1,0,40.7),0.0)
			look_at(Vector3(23,1.45,38.6))
			if id == "jackpot":
				dev("jackpot")
				secs = 7.8
	await wait(0.55)
	await _roll(take,secs,func() -> void:
		match id:
			"pump","boiler": press("interact",3.6)
			"splash":
				ctx.emit("slide",{"id":"big_slide","n":3})
				await wait(0.6)
				ctx.emit("slide",{"id":"big_slide","n":2})
			"wave","steam": dev("surge",{"id":id,"go":true})
			"slots","jackpot":
				press("interact")
				if id=="jackpot":
					await wait(3.1)
					press("move_back",0.55)
			"slide":
				hold("move_forward",true)
				check(await until(func() -> bool: return ctx.player.mover.tube.riding(),3.0),"entered the slide")
				hold("move_forward",false)
			"board":
				press("move_forward",2.5)
				await until(func() -> bool: return ctx.player.pos.x > 34.8,2)
				press("jump")
			"lift","river": press("move_forward",1.1 if id=="lift" else 0.72)
		return)
	camera(Vector3.INF)

func _machine(id: String) -> void:
	dev("killall")
	await _hold("pistol")
	var box := id == "box"
	var luggage := id in ["case","knife","gloves"]
	var key: String = ctx.G.box.at if box else ("case0" if luggage else id)
	if not ctx.grid.items.has(key):
		check(false,"missing station "+id)
		return
	var it: Dictionary = ctx.grid.items[key]
	var f: Vector3 = Player.facing_of(it)
	var p: Vector3 = it.pos
	if luggage:
		dev(id,{"w":{"case":"minigun","knife":"falchion","gloves":"bloodhound"}[id],"tier":3,"next":true})
		await tp(it.stand+f*0.70)
		look_at(p+Vector3.UP*0.6)
		_hud(true)
	elif id in ["goose","toilet"]:
		_hud(true)
		await tp(p+f*(1.85 if id=="goose" else 1.6))
		look_at(p+Vector3.UP*(1.25 if id=="goose" else 0.75))
	elif box:
		dev("box",{"w":"raygun","tier":3})
		await tp(p+f*1.75)
		look_at(p+Vector3.UP*1.2)
	else:
		await tp(p+f*2.4)
		look_at(p+Vector3.UP*1.32)
		if id == "perk_jug":
			camera(p+f*2.36+Vector3.UP*1.7,p+Vector3.UP*1.27,87)
	await wait(0.54)
	if id in ["goose","toilet"]:
		# Clear announcements from opening the doors and turning the power on.
		ctx.hud.part("HudBanner").clear()
		ctx.hud.part("HudFeed")._rows.clear()
		ctx.hud.part("HudFeed").queue_redraw()
	var duration := 7.8 if luggage else (5.6 if box else 3.15)
	if id == "goose":
		duration = 5.6
	await _roll(take,duration,func() -> void:
		if id in ["goose","toilet"]:
			await wait(0.36)
			for i in (3 if id == "goose" else 1):
				await press("interact")
				await wait(0.87)
			if id == "goose":
				check(ctx.G.goose == 3, "three bribes")
				print("Goose reward ",ctx.weapons.current)
		elif id in ["altar_a","bench0"]:
			ctx.emit("spot_press",{"id":key,"i":0})
			await wait(0.18)
			ctx.emit("spot",{"id":key,"i":0,"pid":ctx.my_id})
		else:
			await press("interact")
			if luggage:
				await wait(6.25)
				press("interact")
				return
			if box:
				await wait(0.2)
				press("move_back",0.35))
	_hud(false)
	camera(Vector3.INF)
	if luggage:
		await wait(1.55)

func _poweron() -> void:
	var item: Dictionary = ctx.grid.items["power"]
	var pos: Vector3 = item.pos
	var toward := Player.facing_of(item)
	await tp(pos+toward*1.8)
	look_at(pos+Vector3.UP*1.2)
	camera(pos+toward*2.65+Vector3.UP*1.55,pos+Vector3.UP*1.2,60)
	await wait(0.3)
	await _roll(take,3.6,func() -> void: dev("power"))
	camera(Vector3.INF)

func _quest() -> void:
	await _prop("shrine")
	await _roll(take,4.5,func() -> void:
		dev("story",{"n":2})
		await wait(0.33)
		ctx.G.quest.placed = 5
		ctx.emit("g",ctx.G)
		await wait(0.75)
		for i: int in 5:
			ctx.emit("soul",{"from":ctx.player.pos+Vector3(i-2,0,-1)})
			await wait(0.15)
		await wait(0.6)
		dev("story",{"n":3}))

func _portal() -> void:
	await _prop("portal")
	await _roll(take,3.2,func() -> void: dev("story",{"n":4}))

func _descent() -> void:
	dev("story",{"n":4})
	var it: Dictionary = ctx.grid.items.portal
	var pos: Vector3 = it.pos
	await tp(ctx.grid.free_spot(pos+Player.facing_of(it)*2.6,0.4))
	look_at(pos+Vector3.UP)
	for layer: CanvasLayer in hud:
		if layer.get_parent().get_script() == preload("res://client/quest_fx.gd"):
			layer.visible = true
	await wait(0.66)
	await _roll(take,6.8,func() -> void:
		ctx.send({"t":"use","id":"portal"})
		check(await until(func() -> bool: return int(ctx.G.quest.step)==5,4.5),"entered arena"))

func _enemy(id: String) -> void:
	await _hold("pistol")
	await _crowd(0)
	_pose(-0.15)
	var ty := "dummy" if id in ["say","think","trip"] else id
	await _roll(take,3.7,func() -> void:
		dev("freeze",{"on":false})
		dev("spawn",{"ty":ty,"pos":_fwd(5.8)})
		await wait(1.24)
		if ty=="dummy" and ctx.zombies.size():
			dev("freeze",{"on":true})
			ctx.emit("dummy",{"id":ctx.zombies.keys()[0],"a":id,"i":1,"key":"dummy_say"})
		elif ty=="spitter" and ctx.zombies.size():
			var z: ZView = ctx.zombies.values()[0]
			ctx.emit("spit",{"id":z.id,"from":z.pos+Vector3.UP*1.45,"to":_fwd(2.3),"dur":0.74,"t":0.74}))

func _storm() -> void:
	await _hold("pistol")
	await _crowd(8,6.1)
	camera(_fwd(0.9,4.8)+Vector3.UP*2.2,_fwd(2.2)+Vector3.UP*2.5,68)
	await _roll(take,4.5,func() -> void:
		dev("summon",{"what":"storm","secs":3.6}))
	camera(Vector3.INF)

func _teleport(id: String) -> void:
	if id == "house_call":
		await _mate(id)
		return
	ctx.abilities.reset()
	await _hold("pistol")
	dev("forget")
	if id in ["hot_landing","undo_button"]:
		dev("glow",{"id":id})
	else:
		if id == "splat":
			dev("learn",{"school":"blip","up":"elbows"})
		dev("learn",{"school":"blip","up":id})
	ctx.abilities.cds.clear()
	ctx.player.mana = ctx.player.max_mana
	await _crowd(6 if id!="decoy" else 0,6.5)
	look_at(_fwd(5.2))
	if id != "undo_button":
		camera(_fwd(0.1,5.0)+Vector3.UP*2.25,_fwd(3.1)+Vector3.UP,57)
	dev("freeze",{"on":false})
	await wait(0.2)
	await _roll(take,2.8,func() -> void:
		await press("blip",0.6)
		await wait(0.08)
		if id == "undo_button":
			await wait(0.52)
			press("blip")
		if id == "decoy":
			create_tween().tween_property(ctx.player,"yaw",YAW+PI,0.3))
	camera(Vector3.INF)

func _mate(id: String) -> void:
	await _crowd(0)
	var mates = preload("res://tests/scenarios/creatures_mates.gd").new()
	mates.ctx = ctx
	add_child(mates)
	mates.process_priority = -100
	for node: Node in get_tree().root.find_children("*","",true,false):
		if node is EntitySync:
			mates._sync = node
	var feed := preload("res://tests/scenarios/creatures_mates.gd").Feed.new()
	feed.fn = mates._feed
	mates._sync.add_sibling(feed)
	var q: PView = mates.add(1,_fwd(4.5),YAW+PI)
	if id in ["revived","house_call"]:
		mates.flag(q,["DOWN"])
	if id == "house_call":
		dev("forget")
		dev("learn",{"school":"blip","up":"house_call"})
		ctx.player.mana = ctx.player.max_mana
		ctx.abilities.cds.clear()
		camera(_fwd(-0.2,4.5)+Vector3.UP*2.1,_fwd(3.5)+Vector3.UP,55)
	_pose(-0.14)
	await wait(0.65)
	if id == "house_call":
		look_at(_fwd(4.2))
	await _roll(take,3.2,func() -> void:
		match id:
			"house_call":
				await press("blip",0.58)
				ctx.G.players.append({"id":q.id,"pos":q.p1,"down":true})
				ctx.abilities.blip._ups(ctx.my_id,q.p1)
				ctx.G.players.pop_back()
			"tp":
				q.p1 = _fwd(4.5,1.9)
				ctx.emit("tp",{"pid":q.id,"pos":q.p1})
			"revived":
				mates.flag(q,[])
				ctx.emit(id,{"pid":q.id,"by":ctx.my_id})
			"angel":
				ctx.emit("angel",{"a":"save","pos":q.pos,"pid":q.id})
			"respawn": ctx.emit(id,{"pid":q.id,"pos":q.pos})
			"drink": ctx.emit("bar",{"pid":q.id,"drink":"sea_legs"})
			"win": ctx.emit("win",{"dur":3.0})
			_: ctx.emit("emote",{"pid":q.id,"e":id})
		return)
	camera(Vector3.INF)
	mates.clear()
	feed.queue_free()
	mates.queue_free()

func _pet(kind: String) -> void:
	await _hold("pistol")
	await _crowd(5,4.8)
	if kind == "goose":
		camera(_fwd(1.7,-2.4)+Vector3.UP*0.92,_fwd(2.4)+Vector3.UP*0.64,42)
	else:
		camera(_fwd(1.8,-3.5)+Vector3.UP*1.35,_fwd(2.5)+Vector3.UP*0.86,46)
	await wait(0.3)
	await _roll(take,4.6,func() -> void:
		dev("summon",{"what":kind,"secs":3.75}))
	camera(Vector3.INF)

func _signature(w: String) -> void:
	dev("give",{"w":w,"tier":4,"pap":true})
	check(await until(func() -> bool: return ctx.weapons.current == w,3.0),"signature "+w)
	await _crowd(16,4.9 if w in ["blade","shrink"] else 6.4)
	if w == "raygun":
		dev("status",{"id":"chilled","secs":5.0})
	_pose(-0.1)
	var secs: float = {"golden":7.7,"hole":5.6,"seeker":4,"ak":6.1,"cards":5.6,"bees":4.8}.get(w,3.6)
	if w == "deagle" and ctx.zombies.size():
		look_at(ctx.zombies.values()[0].pos+Vector3.UP*1.55)
	if w=="violet":
		_pose(-0.33)
	if w == "famas":
		# Aim each burst at a new target, then let the survivors move towards the lure.
		var found := {}
		var bread := func(e: Dictionary) -> void:
			if e.get("what") == "bread":
				found.merge(e)
		ctx.on("summon",bread)
		await _roll(take,7.7,func() -> void:
			for i: int in 21:
				if not found.is_empty() or ctx.zombies.is_empty():
					break
				var z: ZView = ctx.zombies.values()[i%mini(3,ctx.zombies.size())]
				look_at(z.pos+Vector3.UP*1.52)
				await wait(0.044)
				await press("fire",0.048)
				await wait(0.12)
			dev("freeze",{"on":false})
			if not found.is_empty():
				var to: Vector3 = found.pos
				var eye := to + to.direction_to(SPOT)*2.5 + Vector3.UP*1.72
				camera(eye,to+Vector3.UP*0.52,44))
		camera(Vector3.INF)
		print("Bread Trail survivors ",ctx.zombies.size()," summon ",found)
		ctx.off("summon",bread)
		check(not found.is_empty(),"host summoned bread")
		return
	if w in ["goose","bees"]:
		var pet := {}
		# Keep a second rank outside the blast, but within reach of the goose.
		if w == "goose":
			dev("freeze",{"on":false})
			for i in 3:
				dev("spawn",{"n":1,"ty":"brute","pos":_fwd(13.0,i*1.3-1.3)})
			await wait(0.85)
			dev("freeze",{"on":true})
			_pose(-0.1)
		var watch := func(row: Dictionary) -> void:
			if row.get("what") == w and pet.is_empty():
				pet.merge(row)
		ctx.on("summon",watch)
		await wait(0.35)
		await _roll(take,6.2,func() -> void:
			await press("fire",0.08)
			if await until(func() -> bool: return not pet.is_empty(),4.3):
				await wait(0.34)
				var to: Vector3 = pet.pos
				if w == "goose":
					var companions = ctx.game.get_node("Toys").of("companions")
					var start := ctx.time
					while ctx.time - start < 4.65 and companions.guests.has(pet.id):
						to = companions.guests[pet.id].body.position
						camera(to+(_fwd(-1.4,-3.1)-SPOT)+Vector3.UP*1.35,to+Vector3.UP*0.75,42)
						await frames(1)
				else:
					camera(to+(_fwd(-2.4,-3.2)-SPOT)+Vector3.UP*1.8,to+Vector3.UP*0.8,48))
		ctx.off("summon",watch)
		camera(Vector3.INF)
		check(not pet.is_empty(),"signature summoned "+w)
		return
	if w=="cards":
		dev("card",{"l":["bill","debt","monitor","bunny","clamp","mat"],"free":true})
	await wait(0.38)
	await _roll(take,secs,func() -> void:
		if w in ["inlaws","blade"]:
			press("jump")
			_pose(-0.85)
		if w == "blade":
			press("move_forward",0.65)
			await wait(0.38)
		if w == "freezer":
			await press("fire",2.18)
			await wait(0.5)
			press("fire")
			return
		if w in ["pistol","rifle","raygun","voidstaff","golden","cards","dualies"]:
			var count: int = {"pistol":7,"dualies":5,"rifle":4,"raygun":3,"voidstaff":4,"golden":4,"cards":5}[w]
			for i: int in count:
				_pose(-0.09)
				if w in ["pistol","rifle","golden","dualies"]:
					for z: ZView in ctx.zombies.values():
						look_at(z.pos+Vector3.UP*1.52)
						break
				await press("fire")
				await wait({"pistol":0.24,"dualies":0.34,"golden":1.62,"cards":0.83}.get(w,0.54))
		else:
			await press("fire",{"smg":1.0,"ak":2.05,"minigun":1.8,"seeker":1.5,"yeet":0.28}.get(w,1.3 if Data.row("weapons",w).auto else 0.08))
			if w in ["smg","ak","yeet"]:
				press("reload")
			if w == "shrink":
				await wait(0.48)
				_pose(-0.62)
				press("move_forward",1.06))

func _block() -> void:
	await _hold("shield")
	await _crowd(3,4.9)
	_pose(-0.12)
	await _roll(take,2.8,func() -> void:
		press("ads",1.55)
		await wait(0.54)
		ctx.emit("block",{"pid":ctx.my_id}))

func _bash() -> void:
	await _hold("shield")
	await _crowd(3,3.45)
	_pose(-0.19)
	await _roll(take,2.45,func() -> void: press("melee"))

func _swing() -> void:
	await _hold("pistol")
	await _crowd(3,3.6)
	_pose(-0.24)
	await _roll(take,2.8,func() -> void:
		await press("melee")
		await wait(0.75)
		press("melee"))

func _reload() -> void:
	await _hold("ak")
	await _crowd(3,6.2)
	_pose(-0.12)
	await _roll(take,3.8,func() -> void:
		await press("fire",0.5)
		await wait(0.25)
		press("reload"))

func _scope() -> void:
	await _hold("awp")
	await _crowd(6,10.0)
	_pose(-0.06)
	await _roll(take,3.1,func() -> void:
		press("ads",1.75)
		await wait(0.73)
		press("fire"))

func _duck() -> void:
	if ctx.grid.quest.get("ducks",[]).is_empty():
		check(false,"no urn on this map")
		return
	var spot: Dictionary = ctx.grid.quest.ducks[0]
	var p: Vector3 = spot.pos
	var d := Vector3.RIGHT
	for i: int in 8:
		var candidate := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/8)
		if ctx.grid.ray(p,candidate,3.4)>3.2:
			d = candidate
			break
	await tp(p+d*2.9)
	look_at(p)
	await wait(0.45)
	await _roll(take,2.4,func() -> void: press("fire"))

## Join after the loaf has landed. Route the guest's actual network rows to a
## fresh companion view without building a second copy of the entire resort.
func _join() -> void:
	await tp(SPOT,YAW)
	var original := {}
	var remember := func(row: Dictionary) -> void:
		if row.get("what") == "bread":
			original.merge(row)
	ctx.on("summon",remember)
	dev("summon",{"what":"bread","secs":4.0})
	await wait(0.85)
	ctx.off("summon",remember)
	var guest := NetClient.new()
	var toys := Toys.new()
	toys.ctx = Ctx.new()
	toys.ctx.player = ctx.player
	var view := preload("res://client/toys/companions.gd").new()
	add_child(toys)
	toys.add_child(view)
	view.setup(toys)
	toys.set_process(false)
	var rows: Array[Dictionary] = []
	guest.message.connect(func(m: Dictionary) -> void:
		if m.get("k") == "summon":
			rows.append(m)
			toys.ctx.emit("summon",m))
	guest.start_remote("ws://127.0.0.1:%d" % Args.num("port"),{"name":"Late"})
	var start := ctx.time
	while ctx.time-start < 5.0 and rows.is_empty():
		await frames(1)
		guest.poll(ctx.dt)
	check(view.guests.size()==1,"one loaf on join")
	if view.guests.size()==1:
		view.tick(0.02)
		var g = view.guests.values()[0]
		check(g.kind=="bread" and g.body.mesh != null and g.landed and g.left<3.5 and g.left>0.0,"guest sees a landed loaf with remaining time")
		check(not original.is_empty() and view.guests.has(original.id) and g.body.position.distance_to(original.pos)<0.01,"guest loaf at host position")
		while ctx.time-start < 5.0 and rows.size()<2:
			await frames(1)
			guest.poll(ctx.dt)
			view.tick(ctx.dt)
		view.tick(0.2)
		check(rows.size()==2 and view.guests.is_empty(),"loaf gone on host end")
	guest.quit()
	toys.queue_free()
