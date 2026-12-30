extends Node
signal finished
## Fixed arena independent of networking, map readiness and sim tick rate.
const Crowd := preload("res://client/crowd/crowd.gd")
const Z := preload("res://client/entities/zview.gd")
const KINDS := ["walker","runner","walker","walker","spitter","walker","hound","walker","brute","dummy"]
const OUT := "res://.shots/bench/"

class Feed:
	var camera: Camera3D
	var grid: MapGrid        # none: an open floor
	var world: Node3D
	var zombies: Dictionary[int,Z] = {}
	var crowd: Node
	var fx: Node
	var time: float
	var events := {}
	func on(key: String, fn: Callable) -> void:
		events[key] = fn

var fx := preload("res://client/fx/fx.gd").new()
var effects := true
var manual := false
var live: Ctx
var submitted := 0.0
var shot := 0
var feed := Feed.new()
var crowd := Crowd.new()
var rid: RID
var duration := 20
var times := PackedFloat64Array()
var crowd_times := PackedFloat64Array()
var elapsed := 0.0
var last := 0
var started := 0
var stamp := 0
var sums := PackedFloat64Array([0,0,0,0,0,0])
var samples := 0
var measuring := false
var count := 200
var next_fx := 0.0
var targets: Array[Z] = []

func use_game(c: Ctx) -> void:
	live = c
	crowd.free()
	fx.free()
	crowd = c.crowd
	fx = c.fx
	# Frame the spawn area once. Leave the ordinary first-person view available
	# for profiling player-level occlusion, interiors and viewmodels.
	if not Args.has("bench-pov") and not c.zombies.is_empty():
		c.player.free_cam = true
		var first := true
		var bounds := AABB()
		for z: Z in c.zombies.values():
			targets.append(z)
			bounds = AABB(z.pos,Vector3.ZERO) if first else bounds.expand(z.pos)
			first = false
		var target := bounds.get_center()+Vector3.UP
		var radius := maxf(10.0,bounds.size.length()*0.5)
		var offset := Vector3(0,1.65,1.0).normalized()*radius / sin(deg_to_rad(c.camera.fov*0.5))
		c.camera.look_at_from_position(target+offset,target)

func _ready() -> void:
	if not manual:
		_run.call_deferred()

func _run() -> void:
	count = clampi(Args.num("zombies",200),1,300)
	duration = maxi(1,Args.num("bench-secs",20))
	if not live:
		_arena()
	rid = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	get_tree().process_frame.connect(_begin)
	RenderingServer.frame_pre_draw.connect(_end)
	effects = not Args.has("bench-no-fx")
	if not live:
		for i in count:
			var z := Z.new()
			z.id = i
			z.type = KINDS[i%KINDS.size()]
			z.seed = (i*137+13)%256
			z.height = 2.9 if z.type == "brute" else (1.0 if z.type == "hound" else 1.8)
			z.state = E.ZS.CHASE
			z.speed = 4.6 if z.type == "runner" else 1.55
			z.status = 1 << ((i/7)%8) if i%7 == 0 else 0
			feed.zombies[i] = z
		add_child(fx)
		fx.setup(feed)
		add_child(crowd)
		crowd.setup(feed)
	crowd.update_hz = maxi(1,Args.num("bench-hz",48))
	crowd.debug_lod = clampi(Args.num("bench-lod",-1),-1,2)
	await get_tree().create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(OUT)
	get_viewport().get_texture().get_image().save_png(OUT+("live.png" if live else "horde.png"))
	await get_tree().create_timer(0.4).timeout
	print("Measuring ",get_window().size," ",count," zombies ",duration," seconds")
	started = Time.get_ticks_usec()
	last = started
	measuring = true

func _arena() -> void:
	var camera := Camera3D.new()
	feed.camera = camera
	add_child(camera)
	camera.position = Vector3(0,3.1,0)
	camera.rotation.x = -0.18
	camera.fov = 65
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2a234e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a9b4ff")
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color("504797")
	env.fog_density = 0.015
	camera.environment = env
	Settings.apply(get_viewport(),env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffce9c")
	sun.light_energy = 1.35
	sun.rotation_degrees = Vector3(-48,32,0)
	sun.shadow_enabled = Settings.value("shadows") != "off"
	sun.directional_shadow_max_distance = Settings.value("shadow_distance")
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(100,100)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("584e75")
	plane.material = mat
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	for i in 4:
		var light := OmniLight3D.new()
		light.position = Vector3(4.0 if i%2 else -4.0,3,-6-i*2)
		light.omni_range = 12
		light.light_color = Color("ff9950") if i%2 else Color("57ddff")
		light.light_energy = 3.0
		light.shadow_enabled = i < Settings.value("shadow_lights")
		add_child(light)

func _process(dt: float) -> void:
	feed.time += dt
	var time := feed.time
	if effects and (live or feed.fx) and time > next_fx:
		_fire()
		next_fx = time+0.033
	if live:
		return
	for i: int in feed.zombies:
		var z: Z = feed.zombies[i]
		var lane := ((i*11)%19-9)/9.0
		var depth := 4.0+fposmod(0.337*i*31.87-time*z.speed,31.0)
		z.pos = Vector3(lane*depth*0.92,0,-depth)
		z.yaw = -atan(lane*0.92)
		z.state = E.ZS.ATTACK if depth < 5.2 else E.ZS.CHASE

func _fire() -> void:
	# Four synthetic shooters, staggered at about 7.5 shots per second each.
	var lane := shot%4
	var target := Vector3(sin(shot*2.1)*2.8,1.0,-6.5)
	var origin := Vector3((lane-1.5)*2.0,1.6,-2.0)
	if live:
		target = live.camera.global_transform*Vector3(target.x,-0.5,target.z)
		origin = live.camera.global_transform*Vector3(origin.x,-0.3,origin.z)
		if not targets.is_empty():
			target = targets[shot%targets.size()].pos+Vector3.UP
			origin = target+Vector3((lane-1.5)*2.0,0.75,6.0)
	fx.tracer(origin,target)
	fx.muzzle(origin)
	fx.blood(target,Vector3.FORWARD,6)
	if shot%8 == 0:
		fx.beam(origin,target)
	if shot%16 == 0:
		fx.explosion(target+Vector3(0,-0.2,-3.5),2.5)
		fx.confetti(target)
	if shot%32 == 0:
		fx.text3d(target+Vector3.UP,"POP!")
		fx.shockwave(target-Vector3.UP)
		fx.gib(target)
		fx.footprints(target+Vector3(0,-1,1))
		fx.decal(target-Vector3.UP,Vector3.UP,"bullet")
	shot += 1

func _begin() -> void:
	stamp = Time.get_ticks_usec()
	if not measuring:
		return
	times.append((stamp-last)*0.001)
	last = stamp
	elapsed = (stamp-started)*0.000001
	if elapsed >= duration:
		measuring = false
		_report()

func _end() -> void:
	if not measuring:
		return
	sums[0] += (Time.get_ticks_usec()-stamp)*0.001
	sums[1] += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	sums[2] += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	sums[3] += crowd.cpu_usec*0.001
	submitted += crowd.visible_count
	crowd_times.append(crowd.cpu_usec*0.001)
	sums[4] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	sums[5] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	samples += 1

func _report() -> void:
	set_process(false)
	times.sort()
	crowd_times.sort()
	var slow := maxi(1,ceili(times.size()*0.01))
	var low := 0.0
	for i in slow:
		low += times[-1-i]
	var result := {
		"map":Args.text("map","fixture"),
		"load_1m":OS.get_environment("BENCH_LOAD"),"gpu_busy_before_pct":OS.get_environment("BENCH_GPU_LOAD"),
		"crowd_p99_ms":crowd_times[-slow],"preset":Settings.value("quality"),"size":str(get_window().size),"gpu":RenderingServer.get_video_adapter_name(),
		"live":live != null,"avg_submitted":submitted/maxi(samples,1),"actors":live.zombies.size() if live else count,
		"fx":effects,"seconds":elapsed,"zombies":count,"submitted":crowd.visible_count,"lod":crowd.debug_lod,"hz":crowd.update_hz,
		"frames":times.size(),"avg_fps":times.size()/elapsed,"low_1_fps":1000.0*slow/low,
		"p99_ms":times[-slow],"median_ms":times[times.size()/2]
	}
	var names := ["main_ms","render_cpu_ms","gpu_ms","crowd_ms","draw_calls","primitives"]
	for i in names.size():
		result[names[i]] = snappedf(sums[i]/maxi(1,samples),0.0001)
	if live:
		result.pov = Args.has("bench-pov")
		result.map = live.G.get("map","")
		result.sim = App.debug_stats().get("tick",{})
	var path := OUT+str(int(Time.get_unix_time_from_system()))+".json"
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"  "))
	file.close()
	print("BENCH ",path," ",JSON.stringify(result))
	if self == get_tree().current_scene:
		get_tree().quit()
	else:
		finished.emit()
