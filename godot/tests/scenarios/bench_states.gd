extends Scenario
## Close-up regression shots for status and event handling. No settings saved.
func needs_game() -> bool:
	return false

func run(_ctx: Ctx) -> void:
	if App.ui and App.ui.has_method("hide"):
		App.ui.hide()
	var arena := preload("res://tools/bench_arena.gd").new()
	arena.manual = true
	add_child(arena)
	arena.set_process(false)
	arena._arena()
	var feed := arena.feed
	feed.camera.position = Vector3(0.0,1.55,0)
	feed.camera.rotation.x = -0.1
	arena.add_child(arena.fx)
	arena.fx.setup(feed)
	arena.add_child(arena.crowd)
	arena.crowd.setup(feed)
	for i in 10:
		var z := ZView.new()
		z.id = i
		z.type = "walker" if i < 9 else "boss"
		z.seed = i*7
		z.status = 1 << i if i < 8 else 0
		z.pos = Vector3((i-4)*1.17,0,-5.5)
		z.speed = 1.3
		z.state = E.ZS.CHASE
		if i == 6:
			z.yaw = -1.17
		feed.zombies[i] = z
	await wait(0.5)
	check(arena.crowd.visible_count == 9,"Nine crowd actors, boss excluded")
	var frozen: float = feed.zombies[2].view.frame
	var walking: float = feed.zombies[3].view.frame
	await wait(0.15)
	check(frozen == feed.zombies[2].view.frame and walking != feed.zombies[3].view.frame,"Frozen pose stops independently")
	await shot("status")
	await frames(3)
	feed.events.zhit.call({"id":4})
	check(feed.zombies[4].view.flash > 0.0,"Hit flash applied")
	await frames(2)
	var hit_batch: RefCounted = feed.zombies[4].view.model.batches[0]
	check(int(hit_batch.data[4*20+18]) >> 8 > 0,"Flash reaches the GPU buffer")
	var how := ["burn","gust","ice","gun","gib","gun","flatten","boom","gun"]
	for i in how.size():
		var z: ZView = feed.zombies[i]
		var e := {"id":i,"ty":z.type,"pos":z.pos,"bits":z.status,"how":how[i],"dir":Vector3(0.4,0,-1.0)}
		feed.events.zkilled.call({"z":z,"e":e})
		feed.zombies.erase(i)
		feed.events.zdie.call(e)
	arena.fx.text3d(Vector3(0,1.8,-5),"POP!")
	await wait(0.25)
	await shot("impact")
	check(arena.crowd.visible_count == 0,"Dead actors removed from live batches")
	check(arena.crowd._next == 6,"Three instant deaths and six pooled bodies")
	await wait(0.75)
	await shot("corpses")
	await wait(2.25)
	var total := 0
	for batch in arena.crowd._batches:
		total += batch.mm.visible_instance_count
	check(total == 0,"Corpse batches and halos empty after dissolve")
