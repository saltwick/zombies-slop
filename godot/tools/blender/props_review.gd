extends SceneTree
## Godot night check. DISPLAY=:0 godot --path . --script tools/blender/props_review.gd
## At 20 m with vertical FOV 75 degrees and 1080p, a metre subtends 35.19 pixels.
const ROWS := [
	"box bench machine power portal shrine dial wallbuy",
	"perk_jug perk_speed perk_dtap perk_revive perk_stam perk_mana perk_bounce perk_magnet perk_luck",
	"altar_fire altar_ice altar_lightning altar_holy altar_toon altar_shield altar_tutor",
	"case_glove case_knife case_drop chair toilet goose_stand banana rune box_spot exit",
	"pickup_maxammo pickup_insta pickup_double pickup_nuke pickup_carpenter pickup_zoomies pickup_firesale pickup_crate pickup_gum pickup_banana"
]

func _initialize() -> void:
	call_deferred("review")

func review() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0, 0, 20)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 20.0 * 2.0 * tan(deg_to_rad(37.5)) * float(root.size.y) / 1080.0
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("151737")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("8493e7")
	camera.environment.ambient_light_energy = 0.6
	camera.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	camera.environment.glow_enabled = true
	for rear: bool in [false, true]:
		var light := DirectionalLight3D.new()
		stage.add_child(light)
		light.rotation_degrees = Vector3(-38, 140 if rear else -34, 0)
		light.light_color = Color("489efa") if rear else Color("ffd5a4")
		light.light_energy = 2.5 if rear else 1.8
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/assets.json"))
	for row: int in ROWS.size():
		var keys: PackedStringArray = ROWS[row].split(" ")
		for i: int in keys.size():
			var display: Node3D = load(catalog.props[keys[i]]).instantiate() as Node3D
			stage.add_child(display)
			display.position = Vector3((float(i) - (keys.size() - 1) * 0.5) * 3.6, 6.3 - row * 3.96, 0)
			display.rotation_degrees = Vector3(12, 0 if row == 1 else 14, 0)
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://.shots/props/godot_20m.png")
	print("Godot 20 m reference ", image.get_size())
	stage.free()
	quit()
