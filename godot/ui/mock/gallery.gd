class_name UiGallery
extends Node
## Puts every screen into its own SubViewport with mock data and saves pictures, at any size, without touching the window.
## Run: tools/run.sh --scenario=ui_gallery [--only=hud,lobby] [--sizes=1920x1080,1280x720], or the scene ui/mock/gallery.tscn directly.

const OUT := "res://.shots/ui_gallery"

func _ready() -> void:
	if get_tree().current_scene == self: # started as a scene of its own
		await run()
		get_tree().quit()

func run() -> void:
	Controls.install()
	DirAccess.make_dir_recursive_absolute(OUT)
	var only: PackedStringArray = Args.text("only").split(",", false)
	var sizes: PackedStringArray = Args.text("sizes", "1920x1080,1280x720").split(",")
	var pages: Dictionary = UiPages.all()
	for name: String in pages:
		if not only.is_empty() and not Array(only).any(func(o: String) -> bool: return name.begins_with(o)):
			continue
		for s: String in sizes:
			await _page(name, pages[name], Vector2i(int(s.get_slice("x", 0)), int(s.get_slice("x", 1))))

func _page(name: String, build: Callable, px: Vector2i) -> void:
	var vp := SubViewport.new()
	vp.size = px
	vp.size_2d_override = Vector2i(roundi(900.0 * px.x / px.y), 900)
	vp.size_2d_override_stretch = true
	vp.oversampling = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.gui_embed_subwindows = true
	add_child(vp)
	var root := Control.new()
	Ui.full(root)
	root.theme = UiTheme.get_theme()
	root.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	vp.add_child(root)
	var wait: float = 0.7
	var got: Variant = await build.call(root)
	if got is float:
		wait = got
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var path: String = "%s/%s_%d.png" % [OUT, name, px.y]
	vp.get_texture().get_image().save_png(path)
	print("shot ", path)
	vp.queue_free()
	await get_tree().process_frame
