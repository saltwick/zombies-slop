extends "res://tests/scenarios/tour_dev.gd"
## Every setting and every key on the settings pages, changed with a real mouse: does the engine or the game
## change, and is it still so after a restart?
## Use a user dir of its own (XDG_DATA_HOME), then in this order:
##   --part=set       change everything on the settings pages (and write down what the world weighed before)
##   --part=check     a new process: everything is as it was left; then Reset on every tab
##   --part=keys      rebind every action on the keys page, then play with the new keys
##   --part=keys2     a new process: the keys are still new; then Reset puts them back
##   --part=display   every display mode, resolution and Alt+Enter, by hand
##   --part=smooth    "keep it smooth" lowers the picture when frames drop, and gives it back

const NOTE := "user://tour_settings.json"
## key -> what it is changed to
const WANT := {
	"fov": 80.0, "sens": 2.0, "ui_scale": 1.3, "ui_motion": false, "shake": 0.0, "flashes": 0.25, "confetti": true,
	"vsync": "disabled", "fps_cap": 60.0, "resolution_scale": 0.75, "smooth": false,
	"upscaler": "fsr2", "aa": "msaa4", "shadows": "low", "shadow_distance": 20.0, "shadow_lights": 6.0, "crowd_shadows": false,
	"ssao": false, "glow": false, "volumetric_fog": true, "fx_quality": 0.4, "crowd_lod_bias": 1.5, "decor_density": 0.3, "foliage": false, "texture_filter": "off",
	"vol_master": 0.3, "vol_sfx": 0.5, "vol_music": 0.2, "vol_ui": 0.4, "vol_ambience": 0.1, "vol_voice": 0.6,
}
const TAB_OF := {
	"game": ["fov", "sens", "ui_scale", "ui_motion", "shake", "flashes", "confetti"],
	"picture": ["vsync", "fps_cap", "resolution_scale", "smooth"],
	"detail": ["upscaler", "aa", "shadows", "shadow_distance", "shadow_lights", "crowd_shadows", "ssao", "glow", "volumetric_fog", "fx_quality", "crowd_lod_bias", "decor_density", "foliage", "texture_filter"],
	"sound": ["vol_master", "vol_sfx", "vol_music", "vol_ui", "vol_ambience", "vol_voice"],
}
## new keys for the keys page, none of them used by anything
const NEW_KEYS := {
	"move_forward": KEY_I, "move_back": KEY_K, "move_left": KEY_J, "move_right": KEY_L, "sprint": KEY_N, "jump": KEY_M, "slide": KEY_O,
	"fire": KEY_P, "ads": KEY_U, "reload": KEY_Z, "melee": KEY_5, "grenade": KEY_6, "slot1": KEY_7, "slot2": KEY_8, "slot3": KEY_9, "slot4": KEY_0,
	"next_weapon": KEY_PERIOD, "prev_weapon": KEY_COMMA, "inspect": KEY_SEMICOLON, "blip": KEY_F5, "cast": KEY_F6, "wheel": KEY_F7,
	"interact": KEY_F8, "honk": KEY_F9, "dance": KEY_F10, "help": KEY_F11, "score": KEY_F12, "chat": KEY_SLASH, "menu": KEY_PAUSE,
	"look_left": KEY_HOME, "look_right": KEY_END, "look_up": KEY_PAGEUP, "look_down": KEY_PAGEDOWN,
}

var screen: SettingsScreen

func options() -> Dictionary:
	return {"map": "classic", "seed": 8}

func needs_game() -> bool:
	return true

func run(_c: Ctx) -> void:
	area = "settings"
	part = Args.text("part", "set")
	await begin()
	await call("_part_" + part)
	finish_tour()

# ---- the screen ----
func open_settings(tab: String) -> bool:
	if screen == null or not is_instance_valid(screen) or not screen.is_visible_in_tree():
		await key(OS.find_keycode_from_string(str(Controls.bindings("menu")[0]).trim_prefix("key:"))) # the pause key as bound now
		await wait(0.4)
		await press_text("Settings", get_tree().root, 0, 0.6)
		screen = null
		for n: Node in get_tree().root.find_children("*", "Control", true, false):
			if n is SettingsScreen and (n as Control).is_visible_in_tree():
				screen = n
		if screen == null:
			report("screen", "WRONG", "no settings screen from the pause menu")
			return false
	await click(screen._bar.get_node(tab))
	await wait(0.4)
	return screen._tab == tab

func close_settings() -> void:
	await key(KEY_ESCAPE)
	await wait(0.3)
	if ctx.menu_open():
		await key(KEY_ESCAPE)
		await wait(0.4)

func setting_row(k: String) -> SettingRow:
	for r: Node in screen._list.get_children():
		if r is SettingRow and (r as SettingRow).key == k:
			return r
	return null

## Changes one line with the mouse, as a player would. False when there is no such line or it would not take it.
func change(k: String, want: Variant) -> bool:
	var tab: String = ""
	for t: String in TAB_OF:
		if (TAB_OF[t] as Array).has(k):
			tab = t
	if k in ["quality", "window_mode", "resolution", "size", "screen"]:
		tab = "picture"
	if not await open_settings(tab):
		return false
	var r: SettingRow = setting_row(k)
	if r == null:
		return false
	screen._scroll.ensure_control_visible(r)
	await frames(3)
	if r.meta.has("options"):
		var options_: Array = Settings.options_of(k)
		for i: int in options_.size() + 1:
			if r.now() == want:
				break
			await click(r._next if options_.find(want) > options_.find(r.now()) else r._prev)
			await wait(0.2)
	elif r.meta.has("min"):
		await slide(r._slider, float(want))
		if not is_equal_approx(float(r.now()), float(want)): # a slider is only so fine: the arrow keys do the rest
			r._slider.grab_focus()
			for i: int in 40:
				if is_equal_approx(float(r.now()), float(want)):
					break
				await key(KEY_RIGHT if float(r.now()) < float(want) else KEY_LEFT)
	elif bool(r.now()) != bool(want):
		await click(r._switch)
		await wait(0.2)
	var got: Variant = Settings.value(k)
	var ok: bool = is_equal_approx(float(got), float(want)) if got is float or got is int else got == want
	if not ok:
		verdict("line." + k, false, "the line would not go to %s, it shows %s" % [want, got])
	return ok

# ---- what the game really does ----
func env() -> Environment:
	return Settings._env_ref.get_ref() if Settings._env_ref else null

func yaw_of_100px() -> float:
	var y: float = ctx.player.yaw
	keys.look(Vector2(100.0, 0.0))
	await frames(4)
	var d: float = absf(wrapf(ctx.player.yaw - y, -PI, PI))
	ctx.player.yaw = y
	return d

func crowd_shadow() -> bool:
	for model: Object in ctx.crowd._models.values():
		return model.batches[0].shadow.visible or model.batches[0].node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return false

func db(bus: String) -> float:
	return snappedf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus)), 0.1)

func real_fps() -> float:
	var n: int = Engine.get_frames_drawn()
	await wait(1.5)
	return (Engine.get_frames_drawn() - n) / 1.5

## Everything a setting is meant to change, read from the engine and the game, not from the settings.
func probe() -> Dictionary:
	ctx.player.rig.trauma = 0.0
	ctx.player.rig.shake(1.0)
	var trauma: float = ctx.player.rig.trauma
	ctx.player.rig.trauma = 0.0
	var view: Viewport = get_viewport()
	var moon: DirectionalLight3D = ctx.world.sky.moon
	if ctx.zombies.is_empty():
		await put(6.0, 0.0, "walker")
	var out: Dictionary = {
		"fov": snappedf(ctx.camera.fov, 0.1), "sens": await yaw_of_100px(), "ui_scale": ctx.hud.root.scale.x, "ui_motion": Ui.motion(),
		"shake": trauma, "flashes": ctx.fx._flashes, "confetti": ctx.fx._confetti,
		"vsync": DisplayServer.window_get_vsync_mode(),
		"fps_cap": Engine.max_fps, "resolution_scale": snappedf(view.scaling_3d_scale, 0.01), "upscaler": view.scaling_3d_mode, "aa": view.msaa_3d,
		"shadows": view.positional_shadow_atlas_size, "shadow_distance": moon.directional_shadow_max_distance, "shadow_lights": ctx.world.lights._max_shadows,
		"crowd_shadows": crowd_shadow(), "ssao": env() != null and env().ssao_enabled, "glow": env() != null and env().glow_enabled,
		"volumetric_fog": env() != null and env().volumetric_fog_enabled, "fx_quality": ctx.fx._budget, "crowd_lod_bias": ctx.crowd._bias,
		"tris": int(ctx.world.stats.get("tris", 0)),
	}
	for bus: String in ["Master", "SFX", "Music", "UI", "Ambience", "Voice"]:
		out["vol_" + bus.to_lower()] = db(bus)
	return out

## What the probe should read with WANT in place. `was` = the probe with the defaults.
func expected(was: Dictionary) -> Dictionary:
	var out: Dictionary = {
		"fov": snappedf(rad_to_deg(2.0 * atan(tan(deg_to_rad(80.0) * 0.5) * 9.0 / 16.0)), 0.1), "sens": float(was["sens"]) * 2.0, "ui_scale": 1.3, "ui_motion": false,
		"shake": 0.0, "flashes": 0.25, "confetti": true, "vsync": DisplayServer.VSYNC_DISABLED, "fps_cap": 60,
		"resolution_scale": 0.75, "upscaler": Viewport.SCALING_3D_MODE_FSR2, "aa": Viewport.MSAA_DISABLED, "shadows": 1024, "shadow_distance": 20.0, "shadow_lights": 6,
		"crowd_shadows": false, "ssao": false, "glow": false, "volumetric_fog": true, "fx_quality": 0.4, "crowd_lod_bias": 1.5,
	}
	for k: String in ["vol_master", "vol_sfx", "vol_music", "vol_ui", "vol_ambience", "vol_voice"]:
		out[k] = snappedf(linear_to_db(float(WANT[k])) - (4.0 if k == "vol_master" else 0.0), 0.1)
	return out

func same(a: Variant, b: Variant) -> bool:
	if a is float or b is float:
		return absf(float(a) - float(b)) <= maxf(0.11, absf(float(b)) * 0.03)
	if a is Array: # the note file gives every number back as a float
		return str((a as Array).map(func(x: Variant) -> int: return int(x))) == str((b as Array).map(func(x: Variant) -> int: return int(x)))
	return a == b

func compare_all(prefix: String, got: Dictionary, want: Dictionary, was: Dictionary, what: String) -> void:
	for k: String in want:
		# while something plays over it the music is turned down a little on top
		var ok: bool = same(got[k], want[k]) or (k == "vol_music" and float(got[k]) <= float(want[k]) + 0.1 and float(got[k]) > float(want[k]) - 12.0)
		verdict("%s.%s" % [prefix, k], ok, "%s: %s -> %s (should be %s)" % [what, was.get(k, "?"), got[k], want[k]])

## Mean colour difference of the screen between two settings of one line, to see a change the engine will not tell me.
## Time stands still so that nothing but the setting can move a pixel.
func picture_of(k: String, v: Variant) -> Image:
	Settings.put(k, v)
	await frames(12)
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func differ(a: Image, b: Image) -> float:
	var sum: float = 0.0
	var n: int = 0
	for y: int in range(a.get_height() / 2, a.get_height() - 160, 3):
		for x: int in range(200, a.get_width() - 500, 3):
			var p: Color = a.get_pixel(x, y)
			var q: Color = b.get_pixel(x, y)
			sum += absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)
			n += 1
	return sum / maxf(1.0, n)

# ---- change everything ----
func _part_set() -> void:
	await home_again()
	await wait(1.0)
	var was: Dictionary = await probe()
	# the preset first: one line that moves many
	if await change("quality", "low"):
		await close_settings()
		var low: Dictionary = await probe()
		verdict("quality.low", low["resolution_scale"] < 0.7 and low["shadows"] == 0 and not low["ssao"] and not low["glow"] and low["fx_quality"] < 0.4,
			"preset low: scale %s, shadow map %s, ssao %s, glow %s, effects %s" % [low["resolution_scale"], low["shadows"], low["ssao"], low["glow"], low["fx_quality"]])
		await shot("quality_low")
		if await change("quality", "ultra"):
			await close_settings()
			var ultra: Dictionary = await probe()
			verdict("quality.ultra", ultra["resolution_scale"] == 1.0 and ultra["shadows"] == 4096 and ultra["ssao"] and ultra["glow"] and ultra["fx_quality"] > 1.0 and ultra["shadow_distance"] > 50.0,
				"preset ultra: scale %s, shadow map %s, ssao %s, shadows to %s m" % [ultra["resolution_scale"], ultra["shadows"], ultra["ssao"], ultra["shadow_distance"]])
			await shot("quality_ultra")
		await change("quality", "high")
		await close_settings()
	for tab: String in TAB_OF:
		for k: String in TAB_OF[tab]:
			if k == "upscaler":
				continue
			await change(k, WANT[k])
			if k == "aa": # temporal upscaling takes over from MSAA, so it is looked at before
				await change("upscaler", "linear")
				verdict("apply.aa_msaa", get_viewport().msaa_3d == Viewport.MSAA_4X, "msaa4 with the plain upscaler: msaa %d" % get_viewport().msaa_3d)
				await change("upscaler", "fsr2")
		if screen != null and is_instance_valid(screen):
			await shot("tab_" + tab)
	await close_settings()
	await home_again()
	await wait(1.5)
	var got: Dictionary = await probe()
	compare_all("apply", got, expected(was), was, "set in the game")
	var fps: float = await real_fps()
	verdict("apply.fps_real", fps < 63.0 and fps > 40.0, "capped at 60 it draws %.0f a second" % fps)
	await _part_filter()
	# clutter and plants take effect on the next map
	var tris: int = int(was["tris"])
	await _fresh_game()
	var thin: int = int(ctx.world.stats.get("tris", 0))
	await shot("thin_world")
	Settings.put("foliage", true)
	await _fresh_game()
	var planted: int = int(ctx.world.stats.get("tris", 0))
	Settings.put("foliage", false)
	verdict("apply.decor_density", thin < tris, "a new map with less clutter and no plants: %d -> %d triangles" % [tris, thin])
	verdict("apply.foliage", thin < planted, "same clutter, plants on against off: %d against %d triangles" % [planted, thin])
	var f := FileAccess.open(NOTE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"was": was, "thin": thin}))
	f.close()

func _fresh_game() -> void:
	App.leave()
	await wait(1.5)
	var ready_ := [false]
	App.game_ready.connect(func(c: Ctx) -> void:
		ctx = c
		c.player.auto = true
		ready_[0] = true, CONNECT_ONE_SHOT)
	App.quick_play({"map": "classic", "seed": 8, "dev": true})
	await arrived(func() -> bool: return ready_[0] and not ctx.me.is_empty(), 60.0)
	screen = null
	await wait(1.0)
	dev("god")
	dev("calm", {"on": true})
	await wait(0.5)

## No getter for texture filtering: look along a floor with it off and on.
func _part_filter() -> void:
	var keep: Dictionary = {}
	for k: String in ["resolution_scale", "upscaler", "aa", "ssao", "glow", "volumetric_fog", "fx_quality", "texture_filter", "shake"]:
		keep[k] = Settings.value(k)
	for pair: Array in [["resolution_scale", 1.0], ["upscaler", "linear"], ["aa", "off"], ["ssao", false], ["glow", false], ["volumetric_fog", false], ["shake", 0.0]]:
		Settings.put(pair[0], pair[1])
	await home_again()
	dev("killall")
	ctx.player.pitch = -0.22
	ctx.hud.visible = false
	await wait(2.5)
	Engine.time_scale = 0.0
	var off: Image = await picture_of("texture_filter", "off")
	var sharp: Image = await picture_of("texture_filter", "16x")
	var again: Image = await picture_of("texture_filter", "off")
	Engine.time_scale = 1.0
	ctx.hud.visible = true
	off.save_png(ProjectSettings.globalize_path("res://.shots/tour_settings/filter_off.png"))
	sharp.save_png(ProjectSettings.globalize_path("res://.shots/tour_settings/filter_16x.png"))
	verdict("apply.texture_filter", differ(off, sharp) > differ(off, again) * 1.5 + 0.001, "floor pixels off vs 16x differ by %.4f (two shots with off: %.4f)" % [differ(off, sharp), differ(off, again)])
	for k: String in keep:
		Settings.put(k, keep[k])

# ---- a new process ----
func _part_check() -> void:
	var note: Variant = JSON.parse_string(FileAccess.get_file_as_string(NOTE))
	if not note is Dictionary:
		report("restart", "could not trigger", "run --part=set first")
		return
	await home_again()
	await wait(1.5)
	var was: Dictionary = note["was"]
	var got: Dictionary = await probe()
	var want: Dictionary = expected(was)
	compare_all("restart", got, want, was, "after a restart")
	verdict("restart.foliage_decor", absi(int(got["tris"]) - int(note["thin"])) < 2000, "the world is as thin as it was left: %d (%d)" % [got["tris"], note["thin"]])
	var lines: PackedStringArray = []
	for tab: String in TAB_OF:
		await open_settings(tab)
		for k: String in TAB_OF[tab]:
			var r: SettingRow = setting_row(k)
			var v: Variant = r.now() if r else null
			if r == null or not same(v, WANT[k]):
				lines.append("%s shows %s" % [k, v])
		await shot("restart_" + tab)
	verdict("restart.screen", lines.is_empty(), "every line shows what was chosen %s" % [", ".join(lines)])
	# Reset, tab by tab
	for tab: String in TAB_OF:
		await open_settings(tab)
		await press_text(Data.text("settings_reset"), screen, 0, 0.6)
	await close_settings()
	await home_again()
	await wait(1.0)
	var back: Dictionary = await probe()
	var wrong: PackedStringArray = []
	for k: String in want:
		if k != "vol_music" and not same(back[k], was[k]):
			wrong.append("%s %s (was %s)" % [k, back[k], was[k]])
	verdict("reset.all_tabs", wrong.is_empty(), "after Reset on every tab all is as before %s" % [", ".join(wrong)])

# ---- keys ----
func key_row(action: String) -> KeyRow:
	for r: KeyRow in screen._keys:
		if r.action == action:
			return r
	return null

## Clicks the key cap on the keys page and presses the new key.
func rebind_by_hand(action: String, code: Key, slot_: int = 0) -> bool:
	var r: KeyRow = key_row(action)
	if r == null:
		return false
	await click(r._slots[slot_])
	await key(code)
	await frames(2)
	return Controls.bindings(action).has("key:" + OS.get_keycode_string(code))

func hold_key(code: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = on
	Input.parse_input_event(e)

func press_for(code: Key, secs: float = 0.1) -> void:
	hold_key(code, true)
	await wait(secs)
	hold_key(code, false)
	await frames(3)

func _part_keys() -> void:
	Controls.reset()
	await home_again()
	if not await open_settings("keys"):
		return
	var listed: PackedStringArray = []
	for r: KeyRow in screen._keys:
		listed.append(r.action)
	var missing: Array = Controls.DEFAULTS.keys().filter(func(a: String) -> bool: return not listed.has(a) and not a.begins_with("card") and a != "dev_panel")
	verdict("keys.listed", missing.is_empty(), "%d actions on the page, missing %s" % [listed.size(), missing])
	await shot("keys_before")
	# shared key: said in words
	await rebind_by_hand("reload", KEY_F)
	await wait(0.2)
	var note_: String = key_row("reload")._note.text
	await shot("keys_clash")
	verdict("keys.clash", note_ != "" and key_row("interact")._note.text != "", "reload on the use key: '%s' / '%s'" % [note_, key_row("interact")._note.text])
	await click(key_row("reload")._reset)
	await wait(0.2)
	verdict("keys.reset_one", Controls.bindings("reload") == Controls.DEFAULTS["reload"] and key_row("interact")._note.text == "", "the row's own reset: %s" % [Controls.bindings("reload")])
	# escape leaves it, backspace empties a second key
	await click(key_row("jump")._slots[0])
	await key(KEY_ESCAPE)
	verdict("keys.escape", Controls.bindings("jump") == ["key:Space"] and screen.is_visible_in_tree(), "Esc while waiting keeps %s and stays on the page" % [Controls.bindings("jump")])
	await rebind_by_hand("jump", KEY_M, 1)
	var two: Array = Controls.bindings("jump")
	await click(key_row("jump")._slots[1])
	await key(KEY_BACKSPACE)
	verdict("keys.second", two == ["key:Space", "key:M"] and Controls.bindings("jump") == ["key:Space"], "a second key %s, Backspace takes it away %s" % [two, Controls.bindings("jump")])
	await click(key_row("jump")._slots[0])
	await key(KEY_BACKSPACE)
	verdict("keys.never_none", Controls.bindings("jump").size() == 1, "Backspace on the only key keeps one: %s" % [Controls.bindings("jump")])
	# a mouse button as a key
	await click(key_row("honk")._slots[0])
	for on: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_XBUTTON1
		e.pressed = on
		e.position = _mouse
		e.global_position = _mouse
		Input.parse_input_event(e)
		await wait(0.1)
	verdict("keys.mouse_button", Controls.bindings("honk") == ["mouse:8"], "a thumb button: %s, shown as '%s'" % [Controls.bindings("honk"), key_row("honk")._slots[0].text])
	# now all of them
	var failed: PackedStringArray = []
	for a: String in NEW_KEYS:
		if not await rebind_by_hand(a, NEW_KEYS[a]):
			failed.append("%s=%s" % [a, Controls.bindings(a)])
	await shot("keys_after")
	verdict("keys.rebind_all", failed.is_empty(), "%d actions rebound by click and key, failed %s" % [NEW_KEYS.size(), failed])
	var clashes: PackedStringArray = []
	for r: KeyRow in screen._keys:
		if r._note.text != "":
			clashes.append("%s: %s" % [r.action, r._note.text])
	report("keys.no_clash", "ok" if clashes.is_empty() else "WRONG", "no shared keys left %s" % [clashes])
	await close_settings_new()
	await wait(0.3)
	await shot("new_keys_hud") # nothing has happened since: the hud must name the new keys already
	await play_with_new_keys()

## Esc still backs out of menus; the pause key itself is the new one now.
func close_settings_new() -> void:
	for i: int in 3:
		if ctx.menu_open():
			await key(KEY_ESCAPE)
			await wait(0.3)

func play_with_new_keys() -> void:
	var dead: PackedStringArray = []
	for a: String in NEW_KEYS:
		hold_key(NEW_KEYS[a], true)
		await frames(2)
		if not Input.is_action_pressed(a):
			dead.append(a)
		hold_key(NEW_KEYS[a], false)
		await frames(2)
		if a == "menu" or ctx.menu_open(): # it opened the pause menu, or chat: back out
			await close_settings_new()
		if ctx.hud.chat.is_open() if ctx.hud.chat.has_method("is_open") else false:
			await key(KEY_ESCAPE)
	verdict("keys.input_map", dead.is_empty(), "every new key presses its action, silent: %s" % [dead])
	await clean()
	dev("power")
	dev("learn", {"school": "fire"})
	await wait(0.5)
	# walking
	for pair: Array in [["move_forward", KEY_I], ["move_back", KEY_K], ["move_left", KEY_J], ["move_right", KEY_L]]:
		await home_again()
		var at: Vector3 = ctx.player.pos
		await press_for(pair[1], 0.5)
		verdict("play." + str(pair[0]), ctx.player.pos.distance_to(at) > 0.5, "the new key moves %.1f m" % ctx.player.pos.distance_to(at))
	await home_again()
	var at_: Vector3 = ctx.player.pos
	await press_for(KEY_W, 0.5)
	verdict("play.old_key", ctx.player.pos.distance_to(at_) < 0.1, "the old key W moves %.2f m" % ctx.player.pos.distance_to(at_))
	await home_again()
	var y: float = ctx.player.pos.y
	hold_key(KEY_M, true)
	await wait(0.25)
	var up: float = ctx.player.pos.y - y
	hold_key(KEY_M, false)
	await wait(0.6)
	verdict("play.jump", up > 0.3, "rose %.2f m" % up)
	await gun("pistol")
	var mag: int = slot().mag
	await press_for(KEY_P)
	await wait(0.3)
	verdict("play.fire", slot().mag < mag, "rounds %d -> %d" % [mag, slot().mag])
	await press_for(KEY_Z)
	verdict("play.reload", (ctx.weapons as Weapons).reloading, "reloading %s" % (ctx.weapons as Weapons).reloading)
	await wait(2.0)
	var fov: float = ctx.camera.fov
	hold_key(KEY_U, true)
	await wait(0.6)
	var aimed: float = ctx.camera.fov
	hold_key(KEY_U, false)
	verdict("play.ads", aimed < fov - 3.0, "field of view %.0f -> %.0f" % [fov, aimed])
	await wait(0.4)
	var nades: int = (ctx.weapons as Weapons).grenades
	await press_for(KEY_6, 0.15)
	verdict("play.grenade", (ctx.weapons as Weapons).grenades == nades - 1, "grenades %d -> %d" % [nades, (ctx.weapons as Weapons).grenades])
	await wait(2.0)
	dev("give", {"w": "smg"})
	await wait(0.6)
	await press_for(KEY_7)
	await wait(0.4)
	var first: String = ctx.weapons.current
	await press_for(KEY_8)
	await wait(0.4)
	verdict("play.slots", ctx.weapons.current != first, "slot keys change the gun: %s -> %s" % [first, ctx.weapons.current])
	var now: String = ctx.weapons.current
	await press_for(KEY_PERIOD)
	await wait(0.4)
	var next: String = ctx.weapons.current
	await press_for(KEY_COMMA)
	await wait(0.4)
	verdict("play.next_prev", next != now and ctx.weapons.current == now, "next %s, previous back to %s" % [next, ctx.weapons.current])
	await home_again()
	face(fwd(8.0))
	ctx.player.mana = ctx.player.max_mana
	mark()
	await press_for(KEY_F6)
	verdict("play.cast", await saw("cast", 2.0), "a spell left")
	await home_again()
	ctx.abilities.book.cds.clear()
	ctx.player.mana = ctx.player.max_mana
	var from: Vector3 = ctx.player.pos
	face(fwd(20.0) + Vector3.UP)
	await press_for(KEY_F5, 0.2)
	await wait(0.4)
	verdict("play.blip", ctx.player.pos.distance_to(from) > 3.0, "blipped %.1f m" % ctx.player.pos.distance_to(from))
	await home_again()
	hold_key(KEY_F12, true)
	await wait(0.5)
	var tab_up: bool = ctx.hud.tab.visible
	await shot("new_keys_tab")
	hold_key(KEY_F12, false)
	await wait(0.3)
	verdict("play.score", tab_up and not ctx.hud.tab.visible, "the list is up while the key is down %s" % tab_up)
	await press_for(KEY_PAUSE)
	await wait(0.4)
	var paused: bool = ctx.menu_open()
	await close_settings_new()
	verdict("play.menu", paused, "the new pause key opens the menu %s" % paused)
	var yaw: float = ctx.player.yaw
	await press_for(KEY_HOME, 0.3)
	var left: float = wrapf(ctx.player.yaw - yaw, -PI, PI)
	await press_for(KEY_END, 0.3)
	verdict("play.look_keys", left > 0.2 and absf(wrapf(ctx.player.yaw - yaw, -PI, PI)) < 0.2, "turned %.2f and back" % left)
	# the prompts name the new keys
	await home_again()
	var item: Dictionary = ctx.grid.items_of("tutor")[0]
	var front := Vector3(float(item.get("fx", 0)), 0.0, float(item.get("fz", 1)))
	await tp(item["pos"] + front * 1.3, atan2(front.x, front.z))
	face(item["pos"] + Vector3.UP * 1.1)
	await wait(0.8)
	await shot("new_keys_prompt")
	dev("break", {"n": 60})
	await until(func() -> bool: return Rules.quiet(ctx.G), 2.0)
	await press_for(KEY_F8, 0.5) # in the quiet, held: the page
	var opened: bool = await until(func() -> bool: return ctx.hud.shop.visible, 1.5)
	await wait(0.4)
	await shot("new_keys_shop")
	var says: bool = false
	for l: Node in ctx.hud.shop.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree() and "F8" in (l as Label).text:
			says = true
	verdict("play.interact", opened and says, "the new use key opened the page %s, its foot names the key %s" % [opened, says])
	await press_for(KEY_F8)
	await wait(0.4)
	# a sentence made once must follow too
	dev("glow", {"rarity": "mild"})
	await wait(1.6)
	var cards: GlowPicker = ctx.hud.glow
	await shot("new_keys_glow")
	verdict("play.prompt_glow", cards.visible and KeyCap.label_for("cards") in cards._later.text, "the button that hides the glow-up cards says '%s'" % cards._later.text)
	cards.put_away()
	await wait(0.3)

func _part_keys2() -> void:
	var wrong: PackedStringArray = []
	for a: String in NEW_KEYS:
		if Controls.bindings(a)[0] != "key:" + OS.get_keycode_string(NEW_KEYS[a]): # the wheel keeps its mouse button beside it
			wrong.append("%s=%s" % [a, Controls.bindings(a)])
	verdict("keys.restart", wrong.is_empty(), "after a restart the new keys are still there %s" % [wrong])
	await home_again()
	var at: Vector3 = ctx.player.pos
	await press_for(KEY_I, 0.5)
	verdict("keys.restart_play", ctx.player.pos.distance_to(at) > 0.5, "and they move me: %.1f m" % ctx.player.pos.distance_to(at))
	if not await open_settings("keys"):
		return
	await shot("keys_restart")
	await press_text(Data.text("settings_reset"), screen, 0, 0.8)
	wrong = []
	for a: String in NEW_KEYS:
		if Controls.bindings(a) != Controls.DEFAULTS[a]:
			wrong.append(a)
	await close_settings()
	await home_again()
	at = ctx.player.pos
	await press_for(KEY_W, 0.5)
	verdict("keys.reset_all", wrong.is_empty() and ctx.player.pos.distance_to(at) > 0.5, "Reset gives the old keys back %s, W walks %.1f m" % [wrong, ctx.player.pos.distance_to(at)])

# ---- display ----
func _shown() -> String:
	var out: PackedStringArray = []
	for r: Node in screen._list.get_children():
		if r is SettingRow and (r as SettingRow).visible and (r as SettingRow).key in ["resolution", "size", "screen"]:
			out.append((r as SettingRow).key)
	return " ".join(out)

func _part_display() -> void:
	var win: Window = get_window()
	var full: Vector2i = DisplayServer.screen_get_size(win.current_screen)
	var desk: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
	Settings.put("smooth", false)
	Settings.put("resolution_scale", 1.0)
	for size_: String in ["1280x720", "1920x1080"]:
		await change("window_mode", "windowed")
		await change("size", size_)
		await wait(0.8)
		var at := Rect2i(win.position, win.size)
		verdict("display.window_" + size_, WindowFit.name_of(win.size) == size_ and desk.encloses(at) and absi(at.get_center().x - desk.get_center().x) < 12, "window %s on desktop %s" % [at, desk])
		verdict("display.window_lines", _shown().begins_with("size"), "lines: " + _shown())
		await shot("display_" + size_)
	for mode: String in ["borderless", "fullscreen"]:
		await change("window_mode", mode)
		await wait(1.0)
		verdict("display." + mode, win.size == full and win.position == DisplayServer.screen_get_position(win.current_screen), "%s covers %s at %s, screen %s, mode %d" % [mode, win.size, win.position, full, win.mode])
		verdict("display.%s_lines" % mode, _shown().begins_with("resolution"), "lines: " + _shown())
		await change("resolution", "1280x720")
		await wait(0.4)
		verdict("display.%s_low" % mode, win.size == full and is_equal_approx(get_viewport().scaling_3d_scale, 720.0 / full.y), "720p: 3D scale %.2f, window still %s" % [get_viewport().scaling_3d_scale, win.size])
		await shot("display_%s_low" % mode)
		await change("resolution", "native")
		await wait(0.4)
		verdict("display.%s_native" % mode, is_equal_approx(get_viewport().scaling_3d_scale, 1.0), "own resolution: 3D scale %.2f" % get_viewport().scaling_3d_scale)
		await shot("display_" + mode)
	for want: String in ["windowed", "fullscreen", "windowed"]:
		var e := InputEventKey.new()
		e.keycode = KEY_ENTER
		e.physical_keycode = KEY_ENTER
		e.alt_pressed = true
		e.pressed = true
		Input.parse_input_event(e)
		await wait(1.0)
		var ok_: bool = win.size == full if want == "fullscreen" else WindowFit.name_of(win.size) == "1920x1080" and desk.encloses(Rect2i(win.position, win.size))
		verdict("display.alt_enter_" + want, Settings.value("window_mode") == want and ok_, "%s, window %s at %s" % [Settings.value("window_mode"), win.size, win.position])
	verdict("display.no_chat", screen.is_visible_in_tree(), "Alt+Enter pressed nothing else")

# ---- keep it smooth ----
func _part_smooth() -> void:
	Settings.put("smooth", true)
	Settings.put("resolution_scale", 1.0)
	Settings.set_process(true) # measurement runs have it off
	await home_again()
	await wait(1.0)
	var before: float = get_viewport().scaling_3d_scale
	Engine.max_fps = 25 # as if the machine could not do more
	var lowered: bool = await until(func() -> bool: return get_viewport().scaling_3d_scale < before - 0.05, 40.0)
	verdict("smooth.lowers", lowered, "at 25 frames a second the picture went %.2f -> %.2f" % [before, get_viewport().scaling_3d_scale])
	Engine.max_fps = 0
	if await change("smooth", false):
		await close_settings()
		verdict("smooth.off_restores", is_equal_approx(get_viewport().scaling_3d_scale, 1.0), "switched off: %.2f again" % get_viewport().scaling_3d_scale)
	Settings.put("smooth", true)
