extends Node
## Persistent client preferences. CLI overrides last for this launch only.
signal changed(key: String)
signal prompts_changed

const PATH := "user://settings.json"
var path := PATH
const DEFAULTS := {
	"name": "", "color": 0, "solo_map": "", "solo_difficulty": "normal", "sens": 1.0, "fov": 110.0, "shake": 1.0, "flashes": 1.0,
	"vol_master": 0.8, "vol_sfx": 1.0, "vol_music": 0.6, "vol_ui": 0.8, "vol_voice": 1.0, "vol_ambience": 0.8,
	"quality": "high", "resolution_scale": 1.0, "upscaler": "fsr1", "aa": "fxaa",
	"shadows": "high", "shadow_distance": 32, "shadow_lights": 2, "crowd_shadows": true,
	"ssao": true, "glow": true, "volumetric_fog": false, "fx_quality": 1.0,
	"crowd_lod_bias": 0.6, "decor_density": 1.0, "foliage": true, "texture_filter": "8x",
	"smooth": true, "picked": false, "fps_cap": 0, "vsync": "enabled", "window_mode": "fullscreen", "resolution": WindowFit.NATIVE, "size": "1600x900", "screen": "",
	"confetti": false, "ui_scale": 1.0, "ui_motion": true, "keys": {}, "padbinds": {},
	"pad_x": 250, "pad_y": 165, "pad_aim": 0.55, "pad_invert": false, "pad_swap": false,
	"pad_left": 0.16, "pad_right": 0.14, "pad_curve": 1.6, "pad_help": true, "pad_rumble": 0.6,
	"pad_sprint": true, "pad_slide": false, "pad_ads": false, "pad_style": "auto"
}
# Each column is low, medium, high, ultra.
const PRESETS := ["low", "medium", "high", "ultra"]
const LEVELS := {
	"resolution_scale":[0.67,0.85,1.0,1.0], "upscaler":["fsr1","fsr1","fsr1","fsr2"],
	"aa":["off","fxaa","fxaa","msaa4"], "shadows":["off","low","high","ultra"],
	"shadow_distance":[0,20,32,55], "shadow_lights":[0,1,2,6], "crowd_shadows":[false,false,true,true],
	"ssao":[false,false,true,true], "glow":[false,true,true,true], "volumetric_fog":[false,false,false,true],
	"fx_quality":[0.35,0.65,1.0,1.35], "crowd_lod_bias":[0.3,0.45,0.6,1.45],
	"decor_density":[0.4,0.7,1.0,1.0], "foliage":[false,true,true,true], "texture_filter":["2x","4x","8x","16x"]
}
# Enumerations have options, sliders have min/max/step. Bool defaults are switches.
const SCHEMA := {
	"pad_x":{"min":40,"max":600,"step":5,"desc":"How far you turn in one second at full tilt."},
	"pad_y":{"min":40,"max":480,"step":5,"desc":"How fast you look up and down."},
	"pad_aim":{"min":0.1,"max":1.5,"step":0.05,"desc":"Turn this fast while aiming, as a share of your usual speed."},
	"pad_invert":{"desc":"Push the look stick up to look down."},
	"pad_swap":{"desc":"Move with the right stick and look with the left."},
	"pad_left":{"min":0,"max":0.5,"step":0.01,"desc":"Ignore small moves near the middle of the left stick."},
	"pad_right":{"min":0,"max":0.5,"step":0.01,"desc":"Ignore small moves near the middle of the right stick."},
	"pad_curve":{"min":1,"max":3,"step":0.1,"desc":"Higher numbers make small turns slower. Full turns stay just as fast."},
	"pad_help":{"desc":"Slow your turn a little as you aim past a zombie you can see."},
	"pad_rumble":{"min":0,"max":1,"step":0.05,"desc":"Set how much the controller shakes. Zero turns it off."},
	"pad_sprint":{"desc":"Press once to sprint and again to stop. Turn off to hold instead."},
	"pad_slide":{"desc":"Press once to hold the slide button and again to let go."},
	"pad_ads":{"desc":"Press once to aim and again to stop. Turn off to hold instead."},
	"pad_style":{"options":["auto","xbox","playstation","nintendo","deck"],"desc":"Choose which button names to show."},
	"quality":{"options":["low","medium","high","ultra","custom"],"desc":"Set graphics options together.","cost":"variable"},
	"smooth":{"desc":"Lower the render scale, then the quality, while frames drop below 40.","cost":"none"},
	"window_mode":{"options":["fullscreen","borderless","windowed"],"desc":"Choose how the game fills your display.","cost":"none"},
	"resolution":{"options":[],"desc":"Set the resolution of the picture on the full screen.","cost":"high"}, # these three depend on the screens: options_of()
	"size":{"options":[],"desc":"Set the window width and height.","cost":"high"},
	"screen":{"options":[],"desc":"Choose the screen the game opens on.","cost":"none"},
	"vsync":{"options":["disabled","enabled","adaptive","mailbox"],"desc":"Match frames to display refresh to reduce tearing.","cost":"latency"},
	"fps_cap":{"min":0,"max":360,"step":5,"desc":"Limit frames per second. Zero removes the limit.","cost":"none"},
	"resolution_scale":{"min":0.5,"max":1.0,"step":0.01,"desc":"Render 3D at a fraction of display resolution. Text stays sharp.","cost":"high"},
	"upscaler":{"options":["linear","fsr1","fsr2"],"desc":"Enlarge lower resolutions. FSR2 uses past frames and handles anti-aliasing.","cost":"medium"},
	"aa":{"options":["off","fxaa","msaa2","msaa4","taa"],"desc":"Smooth jagged edges. MSAA samples geometry. TAA blends frames.","cost":"low to high"},
	"shadows":{"options":["off","low","high","ultra"],"desc":"Adjust shadow detail and edge softness.","cost":"high"},
	"shadow_distance":{"min":0,"max":100,"step":1,"desc":"Draw sun shadows up to this distance in metres.","cost":"medium"},
	"shadow_lights":{"min":0,"max":12,"step":1,"desc":"Limit local lights casting shadows.","cost":"high"},
	"crowd_shadows":{"desc":"Cast shadows from nearby zombies.","cost":"medium"},
	"ssao":{"desc":"Add contact shading in corners and creases.","cost":"medium"},
	"glow":{"desc":"Add bloom around bright signs and magic.","cost":"low"},
	"volumetric_fog":{"desc":"Show light shafts in mist.","cost":"high"},
	"fx_quality":{"min":0.2,"max":1.5,"step":0.05,"desc":"Set particle density and lifetime.","cost":"medium"},
	"crowd_lod_bias":{"min":0.3,"max":2.0,"step":0.05,"desc":"Keep detailed zombies visible farther away.","cost":"medium"},
	"decor_density":{"min":0.2,"max":1.0,"step":0.05,"desc":"Set the amount of scenery on map load.","cost":"medium"},
	"foliage":{"desc":"Show small plants.","cost":"low"},
	"texture_filter":{"options":["off","2x","4x","8x","16x"],"desc":"Sharpen distant floors and angled surfaces.","cost":"low"},
	"fov":{"min":60,"max":120,"step":1,"desc":"Set field of view in degrees.","cost":"low"},
	"sens":{"min":0.05,"max":5.0,"step":0.05,"desc":"Adjust mouse turning speed.","cost":"none"},
	"shake":{"min":0,"max":1,"step":0.05,"desc":"Adjust camera shake.","cost":"none"},
	"flashes":{"min":0,"max":1,"step":0.05,"desc":"Adjust the brightness of flashes.","cost":"none"},
	"ui_scale":{"min":0.7,"max":1.5,"step":0.05,"desc":"Adjust the size of the HUD.","cost":"none"},
	"ui_motion":{"desc":"Animate interface transitions.","cost":"low"},
	"confetti":{"desc":"Replace slime splashes with confetti.","cost":"none"},
	"vol_master":{"min":0,"max":1,"step":0.01,"desc":"Adjust all sounds.","cost":"none"},
	"vol_music":{"min":0,"max":1,"step":0.01,"desc":"Adjust music.","cost":"none"},
	"vol_sfx":{"min":0,"max":1,"step":0.01,"desc":"Adjust game sounds.","cost":"none"},
	"vol_ui":{"min":0,"max":1,"step":0.01,"desc":"Adjust menu sounds.","cost":"none"},
	"vol_ambience":{"min":0,"max":1,"step":0.01,"desc":"Adjust ambient sounds.","cost":"none"},
	"vol_voice":{"min":0,"max":1,"step":0.01,"desc":"Adjust voice volume.","cost":"none"},
	"keys":{"desc":"Store action names and input bindings.","cost":"none"}
}
var values: Dictionary = DEFAULTS.duplicate(true)
var fx_quality: float:
	get: return float(values.fx_quality)
var _env_ref: WeakRef
var _saved: Dictionary
var _detecting := false
var _smooth := KeepSmooth.new()
var _chosen: Dictionary = {}   # what quality was before "keep it smooth" lowered it

func read_file() -> void:
	values = DEFAULTS.duplicate(true)
	var existing := Data.read_json(path)
	for key: String in existing:
		values[key] = _checked(key, existing[key])
	_saved = values.duplicate(true)

func _ready() -> void:
	var first := not FileAccess.file_exists(path)
	if not first:
		read_file()
	elif not OS.has_feature("template"): # players start on the full screen, developers in a window
		values.window_mode = "windowed"
	_saved = values.duplicate(true)
	if get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]: # started with the engine's --fullscreen
		values.window_mode = "fullscreen"
	if Args.text("quality") in PRESETS:
		_preset(Args.text("quality"))
	if Args.has("res"):
		values.size = Args.text("res")
		values.window_mode = "windowed"
	if Args.has("uncapped"):
		values.vsync = "disabled"
		values.fps_cap = 0
	set_process(false)
	if DisplayServer.get_name() == "headless" or Args.has("server"):
		return
	set_process(not Args.has("scenario") and not Args.has("quality") and not Args.has("uncapped")) # measurements want what they asked for
	_display()
	_place(true)
	apply(get_viewport(), null)
	if first and not Args.has("quality") and not Args.has("scenario") and not Args.has("quick"):
		_detecting = true
		_detect.call_deferred()

func _checked(key: String, v: Variant) -> Variant:
	if key == "padbinds" and v is Dictionary:
		var clean := {}
		for a: String in v:
			if v[a] is Array and v[a].size() in [1, 2] and v[a].all(func(b: Variant) -> bool: return b is String and b != ""):
				if a != "magic" or (v[a].size() == 1 and not v[a][0].begins_with("m+")):
					clean[a] = v[a]
		return clean
	var meta: Dictionary = SCHEMA.get(key, {})
	if key in ["size", "resolution"]:
		var xy: Vector2i = WindowFit.parse(str(v))
		return str(v) if (xy.x >= 640 and xy.y >= 360) or (key == "resolution" and v is String and v == WindowFit.NATIVE) else DEFAULTS[key]
	if key == "screen":
		return str(v) if str(v).is_valid_int() else ""
	if meta.has("options") and not v in meta.options:
		return DEFAULTS[key]
	if meta.has("min"):
		return clampf(float(v), meta.min, meta.max) if v is float or v is int else DEFAULTS[key]
	if DEFAULTS.has(key) and typeof(DEFAULTS[key]) != typeof(v):
		if DEFAULTS[key] is int and v is float:
			return int(v)
		return DEFAULTS[key]
	return v

func value(key: String) -> Variant:
	return values.get(key, DEFAULTS.get(key))

func _preset(preset: String) -> void:
	var index := PRESETS.find(preset)
	values.quality = preset
	if index >= 0:
		for key: String in LEVELS:
			values[key] = LEVELS[key][index]

## by_hand: false = the game found this quality itself and may lower it again.
func put(key: String, v: Variant, by_hand: bool = true) -> void:
	v = _checked(key, v)
	if key == "smooth" or key == "quality" or LEVELS.has(key):
		_smooth.restart()
		_lower()
	if key == "quality" or LEVELS.has(key):
		_detecting = false
		values.picked = by_hand
		_saved.picked = by_hand
		if key == "quality":
			_preset(v)
			for k: String in LEVELS:
				_saved[k] = values[k]
				changed.emit(k)
		else:
			values[key] = v
			values.quality = "custom"
			changed.emit("quality")
		_saved.quality = values.quality
		apply(get_viewport(), _env_ref.get_ref() if _env_ref else null)
	else:
		values[key] = v
		if key in ["fps_cap","vsync"]:
			_display()
		elif key in ["window_mode","resolution","size","screen"]:
			_place(key == "screen")
			apply(get_viewport(), _env_ref.get_ref() if _env_ref else null)
	_saved[key] = v
	changed.emit(key)
	if key in ["keybinds", "padbinds", "pad_style"]:
		prompts_changed.emit()
	save()

# ---- keep it smooth: only `values` change, never what is saved
func _process(_dt: float) -> void:
	if not values.smooth or not get_window().has_focus():
		_smooth.pause()
	elif _smooth.frame(Time.get_ticks_usec(), _most_fps(), _smooth_levels()):
		print("keep it smooth: level %d at %d fps" % [_smooth.level, roundi(_smooth.fps)])
		_lower()

## As many frames as this window can show at all.
func _most_fps() -> float:
	var most: float = float(values.fps_cap) if int(values.fps_cap) > 0 else INF
	var screen: float = DisplayServer.screen_get_refresh_rate()
	return minf(most, screen) if values.vsync != "disabled" and screen > 0.0 else most

func _smooth_levels() -> int:
	return KeepSmooth.SCALES.size() - 1 + (0 if values.picked else maxi(0, PRESETS.find(_chosen.get("quality", values.quality))))

func _lower() -> void:
	var before: Dictionary = values.duplicate()
	values.merge(_chosen, true)
	_chosen = {}
	var down: int = _smooth.level - (KeepSmooth.SCALES.size() - 1)
	if down > 0:
		_chosen = {"quality": values.quality}
		for key: String in LEVELS:
			_chosen[key] = values[key]
		_preset(PRESETS[maxi(0, PRESETS.find(values.quality) - down)])
	for key: String in ["quality"] + LEVELS.keys():
		if values[key] != before[key]:
			changed.emit(key)
	apply(get_viewport(), _env_ref.get_ref() if _env_ref else null)

func save() -> void:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_saved, "\t"))
		f.close()
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))

func _display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = int(values.fps_cap)
	DisplayServer.window_set_vsync_mode(SCHEMA.vsync.options.find(values.vsync) as DisplayServer.VSyncMode)

## Puts the window where the settings say. to_screen: also move it to the chosen screen, otherwise it stays on the one it is on.
func _place(to_screen: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var win := get_window()
	win.min_size = Vector2i(960, 540)
	var chosen: int = str(values.screen).to_int() - 1
	if to_screen and chosen >= 0 and chosen < DisplayServer.get_screen_count() and chosen != win.current_screen:
		win.mode = Window.MODE_WINDOWED # a full screen does not move
		win.current_screen = chosen
	# exclusive: Windows hands the whole screen over, the fastest. The other one is a window as large as the screen, quick to leave.
	win.mode = {"fullscreen": Window.MODE_EXCLUSIVE_FULLSCREEN, "borderless": Window.MODE_FULLSCREEN}.get(values.window_mode, Window.MODE_WINDOWED)
	if values.window_mode == "windowed":
		var want: Vector2i = WindowFit.parse(values.size)
		var desk: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
		win.size = want if Args.has("res") else WindowFit.fit(want, _room())
		win.position = desk.position + (desk.size - win.size) / 2 + Vector2i(0, _frame().y / 2)

## What the title bar and the borders take. Unknown while the window has none.
func _frame() -> Vector2i:
	var win := get_window()
	var f: Vector2i = win.get_size_with_decorations() - win.size
	return f if win.mode == Window.MODE_WINDOWED and f.y > 0 else Vector2i(16, 40)

func _room() -> Vector2i:
	return DisplayServer.screen_get_usable_rect(get_window().current_screen).size - _frame()

func _screen_size() -> Vector2i:
	return DisplayServer.screen_get_size(get_window().current_screen)

## The choices of a line. Resolutions and screens are those of this computer.
func options_of(key: String) -> Array:
	match key:
		"resolution": return WindowFit.resolutions(_screen_size())
		"size": return WindowFit.windows(_room())
		"screen": return range(1, DisplayServer.get_screen_count() + 1).map(func(i: int) -> String: return str(i))
	return SCHEMA[key].options

## Is there anything to choose here now? A window has a size, a full screen a resolution, and one screen is no choice.
func offers(key: String) -> bool:
	match key:
		"resolution": return values.window_mode != "windowed"
		"size": return values.window_mode == "windowed"
		"screen": return DisplayServer.get_screen_count() > 1
	return true

## Alt+Enter, as everywhere: full screen and back.
func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.alt_pressed and k.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		put("window_mode", "fullscreen" if values.window_mode == "windowed" else "windowed")

func apply(viewport: Viewport, environment: Environment = null) -> void:
	if environment:
		_env_ref = weakref(environment)
		environment.ssao_enabled = values.ssao
		environment.glow_enabled = values.glow
		environment.volumetric_fog_enabled = values.volumetric_fog
	if not viewport or DisplayServer.get_name() == "headless":
		return
	var scale: float = maxf(0.5, float(values.resolution_scale) * _smooth.scale())
	if values.window_mode != "windowed":
		scale = maxf(0.25, scale * WindowFit.scale(values.resolution, _screen_size()))
	var mode: int = SCHEMA.upscaler.options.find(values.upscaler) if scale < 1.0 else 0
	viewport.scaling_3d_mode = mode as Viewport.Scaling3DMode
	viewport.scaling_3d_scale = scale
	viewport.use_taa = mode != 2 and values.aa == "taa"
	viewport.msaa_3d = Viewport.MSAA_DISABLED if mode == 2 else (Viewport.MSAA_2X if values.aa == "msaa2" else (Viewport.MSAA_4X if values.aa == "msaa4" else Viewport.MSAA_DISABLED))
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if values.aa == "fxaa" and mode != 2 else Viewport.SCREEN_SPACE_AA_DISABLED
	RenderingServer.viewport_set_anisotropic_filtering_level(viewport.get_viewport_rid(), SCHEMA.texture_filter.options.find(values.texture_filter))
	var level: int = SCHEMA.shadows.options.find(values.shadows)
	var size: int = [0,1024,2048,4096][level]
	viewport.positional_shadow_atlas_size = size
	RenderingServer.directional_shadow_atlas_set_size(maxi(256,size),true)
	RenderingServer.directional_soft_shadow_filter_set_quality(level)
	RenderingServer.positional_soft_shadow_filter_set_quality(level)

# A fixed, offscreen render probe avoids classifying a vsync-limited menu as slow.
func _detect() -> void:
	var probe := SubViewport.new()
	probe.own_world_3d = true
	probe.size = Vector2i(1920,1080)
	probe.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(probe)
	var camera := Camera3D.new()
	var env := Environment.new()
	env.glow_enabled = true
	env.ssao_enabled = true
	camera.environment = env
	probe.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees.x = -40
	light.shadow_enabled = true
	probe.add_child(light)
	var group := MultiMeshInstance3D.new()
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	var ball := SphereMesh.new()
	ball.radial_segments = 28
	ball.rings = 20
	mesh.mesh = ball
	mesh.instance_count = 200
	for i in 200:
		mesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(i%20-9.5,i/20-4.5,-7.5)))
	group.multimesh = mesh
	probe.add_child(group)
	var rid := probe.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var samples := PackedFloat32Array()
	for i in 32:
		await RenderingServer.frame_post_draw
		var ms := RenderingServer.viewport_get_measured_render_time_gpu(rid)
		if i >= 12 and ms > 0.0:
			samples.append(ms)
	probe.queue_free()
	if not _detecting:
		return
	samples.sort()
	var gpu_ms := samples[samples.size()/2] if samples.size() else 4.0
	put("quality","ultra" if gpu_ms < 1.0 else ("high" if gpu_ms < 3.5 else ("medium" if gpu_ms < 7.0 else "low")), false)
