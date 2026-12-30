extends SceneTree
## godot --headless --path . --script tools/bench_bake.gd [-- walker ...]
## One .res per character with three static meshes and a shared half-float palette.
const OUT := "res://client/crowd/baked/"
const FILE := "zombie_%s"
const TYPES := ["walker", "runner", "spitter", "brute", "hound", "dummy"]
const PEOPLE := ["town","pier"]         # "cast" of a map, the resort's have no suffix
const FPS := 30.0
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
var catalog: Dictionary = {}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	if FileAccess.file_exists("res://data/assets.json"):
		catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/assets.json"))
	var selected := OS.get_cmdline_user_args()
	var result := 0
	var kinds: Array[String] = []
	kinds.assign(TYPES)
	for people: String in PEOPLE:
		for type: String in TYPES:
			if _file(type + "_" + people,"").is_empty():
				push_warning("No " + type + " for " + people)
			else:
				kinds.append(type + "_" + people)
	for kind: String in kinds:
		if selected.is_empty() or kind in selected:
			if not _bake(kind):
				result = 1
	quit(result)

func _file(kind: String, suffix: String) -> String:
	var key := FILE % kind + suffix
	var entry: Variant = catalog.get("chars",catalog).get(key, "")
	var path: String = str(entry.get("path", "")) if entry is Dictionary else str(entry)
	if not path.is_empty() and ResourceLoader.exists(path):
		return path
	for n: String in [key,kind+suffix]:
		var src := "res://assets/models/chars/" + n + ".glb"
		if ResourceLoader.exists(src):
			return src
	return ""

func _source(kind: String) -> String:
	var src := _file(kind,"")
	if src.is_empty():
		src = "res://assets/orig/models/" + (kind if kind == "hound" else FILE % kind) + ".glb"
	return src

func _bake(kind: String, original: bool = false) -> bool:
	var path := _source(kind) if not original else "res://assets/orig/models/" + (kind if kind == "hound" else FILE % kind) + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("Missing rig " + path)
		return false
	var model: Node = load(path).instantiate()
	root.add_child(model)
	var skeleton: Skeleton3D
	var rigs := model.find_children("*","Skeleton3D",true,false)
	var players := model.find_children("*","AnimationPlayer",true,false)
	if rigs.is_empty() or players.is_empty() or players[0].get_animation_list().is_empty():
		if "/orig/" not in path:
			model.free()
			if kind not in TYPES:
				push_warning("No animation yet in " + path + ", leaving it out")
				return true
			push_warning("No animation yet in " + path + ", using original")
			return _bake(kind,true)
		push_error("Need skeleton and clips in " + path)
		model.free()
		return false
	skeleton = rigs[0]
	var parts := model.find_children("*","MeshInstance3D",true,false)
	var names := PackedStringArray()
	for b in skeleton.get_bone_count():
		names.append(skeleton.get_bone_name(b))
	var result := Resource.new()
	result.set_meta("source",path)
	var metadata := {}
	var variants_file := path.get_base_dir()+"/chars.json"
	if FileAccess.file_exists(variants_file):
		var variants: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(variants_file))
		metadata = variants.get(path.get_file().get_basename(),{})
		var looks: Array = metadata.get("variants",[])
		if not looks.is_empty():
			result.set_meta("looks",_looks(looks))
	var near := _geometry(parts,names)
	if near == null:
		model.free()
		return false
	_animate(skeleton,players[0],result,near,metadata.get("clips",{}))
	var mid: ArrayMesh
	var far: ArrayMesh
	for level: int in [1,2]:
		var src := ""
		if "/orig/" in path:
			if level == 2:
				src = path.get_basename() + "_lod.glb"
		else:
			for suffix: String in (["_lod1","_mid"] if level == 1 else ["_lod2","_far","_lod"]):
				src = _file(kind,suffix)
				if not src.is_empty():
					break
		if src.is_empty() or not ResourceLoader.exists(src):
			continue
		var lod_root: Node = load(src).instantiate()
		var mesh := _geometry(lod_root.find_children("*","MeshInstance3D",true,false),names)
		if level == 1:
			mid = mesh
		else:
			far = mesh
		lod_root.free()
	if mid == null:
		mid = _simplify(near,1800)
	if far == null:
		far = _simplify(mid,500)
	result.set_meta("meshes", [near,mid,far])
	var image: Image = result.get_meta("palette")
	print("Bake ", path, " tris ", _tris(near), "/", _tris(mid), "/", _tris(far),
		" palette ", image.get_data_size(), " B vs vertex samples ", image.get_height() * 16 * near.surface_get_array_len(0), " B. Clips ",result.get_meta("clips"))
	var err := ResourceSaver.save(result,OUT + kind + ".res", ResourceSaver.FLAG_COMPRESS)
	model.free()
	return err == OK

# Float32 keeps every bit of the accessory mask. The remaining columns are
# linear RGB tints. A blank tint leaves the artist's vertex colour untouched.
func _looks(rows: Array) -> Image:
	var image := Image.create_empty(4,rows.size(),false,Image.FORMAT_RGBAF)
	for i in rows.size():
		var row: Dictionary = rows[i]
		image.set_pixel(0,i,Color(row.get("mask",8192),0,0))
		var slot := 1
		for key: String in ["skin","b","a"]:
			var c := Color.TRANSPARENT
			if row.get(key):
				c = Color.from_string(row[key],Color.TRANSPARENT).srgb_to_linear()
			image.set_pixel(slot,i,c)
			slot += 1
	return image

func _tris(m: ArrayMesh) -> int:
	return m.surface_get_array_index_len(0) / 3

func _simplify(mesh: ArrayMesh, target: int) -> ArrayMesh:
	if _tris(mesh) <= target:
		return mesh
	var source := ImporterMesh.new()
	source.add_surface(Mesh.PRIMITIVE_TRIANGLES,mesh.surface_get_arrays(0),[],{},null,"",FORMAT)
	source.generate_lods(60.0, 25.0, [])
	var best := -1
	var diff := 10000000
	for i in source.get_surface_lod_count(0):
		var d := absi(source.get_surface_lod_indices(0,i).size()/3 - target)
		if d < diff:
			best = i
			diff = d
	if best < 0:
		return mesh
	var a := source.get_mesh().surface_get_arrays(0)
	a[Mesh.ARRAY_INDEX] = source.get_surface_lod_indices(0,best)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},FORMAT)
	for key: StringName in mesh.get_meta_list():
		out.set_meta(key,mesh.get_meta(key))
	return out

func _geometry(parts: Array[Node], names: PackedStringArray) -> ArrayMesh:
	var out := ArrayMesh.new()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedByteArray()
	var uv := PackedVector2Array()
	var flags := PackedVector2Array()
	var bones := PackedFloat32Array()
	var index := PackedInt32Array()
	for mi: MeshInstance3D in parts:
		if not mi.skin:
			continue
		var binds := PackedInt32Array()
		for i in mi.skin.get_bind_count():
			var b := names.find(mi.skin.get_bind_name(i))
			if b < 0:
				b = mi.skin.get_bind_bone(i)
			if b < 0:
				push_error("Incompatible bind " + mi.skin.get_bind_name(i))
				return null
			binds.append(b)
		var height := mi.mesh.get_aabb().end.y
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ids: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var tint := Color.WHITE
			var part_name := str(mi.name).to_lower()
			if mat:
				tint = mat.albedo_color.srgb_to_linear()
				part_name += " " + mat.resource_name.to_lower()
				if mat.albedo_texture:
					out.set_meta("atlas",mat.albedo_texture)
					if mat.emission_enabled and mat.emission_texture:
						out.set_meta("emission",mat.emission_texture)
			var off := v.size()
			v.append_array(verts)
			n.append_array(a[Mesh.ARRAY_NORMAL])
			var stride := ids.size()/verts.size()
			for i in verts.size():
				var col: Color = a[Mesh.ARRAY_COLOR][i] if a[Mesh.ARRAY_COLOR] else Color.WHITE
				var st: Vector2 = a[Mesh.ARRAY_TEX_UV][i] if a[Mesh.ARRAY_TEX_UV] else Vector2.ZERO
				uv.append(st)
				col *= tint
				c.append(col.r8)
				c.append(col.g8)
				c.append(col.b8)
				c.append(col.a8)
				var total := 0.0
				for k in 4:
					total += weights[i*stride+k]
				var main := 0
				for k in 4:
					var j := i*stride+k
					if weights[j] > weights[i*stride+main]:
						main = k
					bones.append(binds[ids[j]] + 0.5 * weights[j] / maxf(total,0.0001))
				var name := names[binds[ids[i*stride+main]]].to_lower()
				var part := 0
				if "hat" in part_name or "hat" in name or "cap_" in part_name:
					part = 1
				elif "arm" in name or "elbow" in name or "hand" in name or "wrist" in name:
					part = 2 if verts[i].x > 0.0 else 3
				elif "chest" in name or "spine" in name or "coat" in part_name:
					part = 4
				elif "head" in name and verts[i].y > height*0.94 and col.get_luminance() < 0.09:
					part = 1
				var glow := float(mat != null and mat.emission_enabled and mat.emission_texture == null)
				if "eye" in part_name or (col.r > 0.85 and col.b < 0.13 and verts[i].y > height*0.65):
					glow = 1.0
				if out.has_meta("atlas") and a[Mesh.ARRAY_TEX_UV2]:
					# W1-CHAR encodes group/16, optional in UV2 and tint slot in alpha.
					flags.append(a[Mesh.ARRAY_TEX_UV2][i])
				else:
					flags.append(Vector2(part,glow))
			if a[Mesh.ARRAY_INDEX]:
				for i: int in a[Mesh.ARRAY_INDEX]:
					index.append(i+off)
			else:
				for i in verts.size():
					index.append(i+off)
	if v.is_empty():
		push_error("No skinned geometry")
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = flags
	arrays[Mesh.ARRAY_CUSTOM0] = bones
	arrays[Mesh.ARRAY_CUSTOM1] = c
	arrays[Mesh.ARRAY_INDEX] = index
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},FORMAT)
	return out

func _animate(rig: Skeleton3D, player: AnimationPlayer, result: Resource, mesh: ArrayMesh, authored: Dictionary) -> void:
	var clips := {}
	var rows := 0
	for id: String in player.get_animation_list():
		if id == "RESET":
			continue
		var length := player.get_animation(id).length
		var count := maxi(2,ceili(length * FPS-0.0001))
		clips[id.get_slice("|",id.get_slice_count("|")-1).to_lower()] = Vector4(rows,count,length,0)
		rows += count+1
	var palette := Image.create_empty(rig.get_bone_count()*3,rows,false,Image.FORMAT_RGBAH)
	var rest: Array[Transform3D] = []
	for i in rig.get_bone_count():
		rest.append(rig.get_bone_global_rest(i).affine_inverse())
	# Measure backwards travel while a foot is planted. Rigged feet can
	# spend much more of the cycle in contact when walking than running.
	var ankle := rig.find_bone("foot_l")
	var a := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var foot := 0
	for i in vertices.size():
		if vertices[i].y < vertices[foot].y:
			foot = i
	var joint := int(a[Mesh.ARRAY_CUSTOM0][foot*4])
	for id: String in player.get_animation_list():
		if id == "RESET":
			continue
		var key := id.get_slice("|",id.get_slice_count("|")-1).to_lower()
		var range_data: Vector4 = clips[key]
		var travel := PackedFloat32Array()
		var prev := Vector3.ZERO
		var lo := INF
		var hi := -INF
		player.play(id)
		for t in int(range_data.y)+1:
			player.seek(t * range_data.z / range_data.y,true)
			rig.force_update_all_bone_transforms()
			if ankle >= 0:
				var current := rig.get_bone_global_pose(ankle).origin
				if t > 0 and current.z < prev.z and absf(current.y-prev.y) < 0.018:
					travel.append((prev.z-current.z)*range_data.y)
				prev = current
			for b in rest.size():
				var tr := rig.global_transform * rig.get_bone_global_pose(b) * rest[b]
				for j in 3:
					palette.set_pixel(3*b+j,int(range_data.x)+t,Color(tr.basis.x[j],tr.basis.y[j],tr.basis.z[j],tr.origin[j]))
				if b == joint:
					var z := (tr * vertices[foot]).z
					lo = minf(lo,z)
					hi = maxf(hi,z)
		range_data.w = (hi-lo)*2.0
		if travel.size() >= 3:
			travel.sort()
			range_data.w = travel[travel.size()/2]
		if authored.has(key) and float(authored[key].get("metres",0.0)) > 0.0:
			range_data.w = authored[key].metres
		clips[key] = range_data
	result.set_meta("palette",palette)
	result.set_meta("clips",clips)
