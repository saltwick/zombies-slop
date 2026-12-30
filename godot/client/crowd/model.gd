extends RefCounted
## Shared by all instances of a type. Painted LODs share the animation
## palette, but have independent colour and emission atlases.
const Batch := preload("res://client/crowd/batch.gd")
const SHADER := preload("res://assets/shaders/crowd.gdshader")

var clips: Array[Vector4] = []
var batches: Array[Batch] = []
var materials: Array[ShaderMaterial] = []
var rise: float
var _wind: float                # s from the first twitch to the blow, sim
var _wind_spit: float
# Where the eyes sit in the rest pose, for the darker look: height, depth, half their distance, size of the head. From SPEC in tools/blender/chars_*.py.
const EYES := {
	"walker": Vector4(1.605, 0.20, 0.073, 1.0), "runner": Vector4(1.609, 0.21, 0.065, 0.98), "dummy": Vector4(1.60, 0.19, 0.076, 1.0),
	"spitter": Vector4(1.647, 0.215, 0.069, 0.9), "brute": Vector4(2.56, 0.44, 0.10, 1.36),
}
const CONTACT := 0.45           # share of the clip, assets/models/chars/README.md
const CONTACT_SPIT := 0.52
const SPIT := 18                # Crowd.SPIT

const BAKED := "res://client/crowd/baked/"
## Baked body of a kind for the people of a map ("cast" in data/maps). The resort's have no suffix and stand in for anything missing.
static func body(kind: String,people: String) -> String:
	var own := BAKED + kind + "_" + people + ".res"
	return own if ResourceLoader.exists(own) else BAKED + kind + ".res"

func _init(parent: Node,kind: String,keys: Array,capacity: int,people: String) -> void:
	var file := body(kind,people)
	rise = Data.row("ai","spawn").get("rise_hound" if kind == "hound" else "rise",1.3)
	var wind: Dictionary = Data.row("ai","windup")
	_wind = float(wind.get(kind,wind.get("default",0.42)))
	_wind_spit = float(wind.get("spit",0.7))
	var material: ShaderMaterial
	var meshes: Array
	var baked := {}
	if ResourceLoader.exists(file):
		var asset: Resource = load(file)
		meshes = asset.get_meta("meshes")
		baked = asset.get_meta("clips")
		var palette: Image = asset.get_meta("palette")
		material = ShaderMaterial.new()
		material.shader = SHADER
		materials.append(material)
		material.set_shader_parameter("palette",ImageTexture.create_from_image(palette))
		if asset.has_meta("looks"):
			var looks: Image = asset.get_meta("looks")
			material.set_shader_parameter("looks",ImageTexture.create_from_image(looks))
			material.set_shader_parameter("variants",looks.get_height())
		material.set_shader_parameter("texel",Vector2.ONE / Vector2(palette.get_size()))
		material.set_shader_parameter("height",meshes[0].get_aabb().size.y)
		material.set_shader_parameter("eyes",EYES.get(kind,Vector4.ZERO))
		material.set_shader_parameter("flat_clip",baked.has("flat"))
		material.set_shader_parameter("accessories",kind == "walker" or kind == "runner")
	else:
		push_warning("No crowd bake for " + kind)
		var capsule := CapsuleMesh.new()
		meshes = [capsule,capsule,capsule]
	for key: String in keys:
		var fallback: Vector4 = baked.get("idle",Vector4(0,1,1,0))
		if key in ["run","climb","flat"]:
			fallback = baked.get("walk",fallback)
		if key.ends_with("2"):
			fallback = baked.get(key.trim_suffix("2"),fallback)
		elif key == "spit":
			fallback = baked.get("attack",fallback)
		elif key == "burn_run":
			fallback = baked.get("run",fallback)
		clips.append(baked.get(key,fallback))
	for mesh: Mesh in meshes:
		var batch := Batch.new(parent,mesh,capacity)
		var mat := material
		if mesh.has_meta("atlas"):
			if not batches.is_empty():
				mat = material.duplicate()
				materials.append(mat)
			mat.set_shader_parameter("painted",true)
			mat.set_shader_parameter("atlas",mesh.get_meta("atlas"))
			if mesh.has_meta("emission"):
				mat.set_shader_parameter("glow_map",mesh.get_meta("emission"))
			else:
				mat.set_shader_parameter("glow_map",null)
		if not mat:
			batch.node.position = Vector3.UP
		batch.node.material_override = mat
		batches.append(batch)

func contact(clip: int) -> float:
	return CONTACT_SPIT if clip == SPIT else CONTACT

func windup(clip: int) -> float:
	return _wind_spit if clip == SPIT else _wind
