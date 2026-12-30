extends TestCase
## The characters as the client uses them: clips are there, feet stay where they step, blows of the clip and of the sim agree.

const FEET: PackedStringArray = ["foot_l", "foot_r", "fpaw_l", "fpaw_r"]

func _rig(ids: PackedStringArray) -> CharRig:
	await tree.process_frame # the root is busy while the runner starts
	var r: CharRig = CharRig.make(ids, null)
	tree.root.add_child(r)
	return r

## How fast a foot on the floor runs backwards under the body, m/s. Has to be the speed the clip is played for.
func _tread(r: CharRig, clip: String) -> float:
	var secs: float = r.clips[clip]["secs"]
	var n: int = 60
	var speeds: PackedFloat32Array = []
	r.anim.play(clip)
	for foot: String in FEET:
		if not r.bones.has(foot):
			continue
		var at: PackedVector3Array = []
		for i: int in n + 1:
			r.anim.seek(minf(secs * i / n, secs - 0.0005), true)
			at.append(r.skel.get_bone_global_pose(r.bones[foot]).origin)
		var low: float = INF
		var high: float = -INF
		for p: Vector3 in at:
			low = minf(low, p.y)
			high = maxf(high, p.y)
		for i: int in n:
			if at[i].y < low + (high - low) * 0.12 and at[i + 1].y < low + (high - low) * 0.12:
				speeds.append((at[i].z - at[i + 1].z) * n / secs)
	speeds.sort()
	return speeds[speeds.size() / 2] if not speeds.is_empty() else 0.0

func test_feet_do_not_slide() -> void:
	for id: String in ["zombie_walker", "zombie_runner", "zombie_brute", "zombie_spitter", "zombie_dummy", "hound", "hound_town", "hound_pier", "player", "boss1", "llama"]:
		var r: CharRig = await _rig([id])
		for clip: String in ["walk", "walk2", "run", "run2"]:
			if not r.clips.has(clip) or float(r.clips[clip]["metres"]) <= 0.0:
				continue
			var want: float = float(r.clips[clip]["metres"]) / float(r.clips[clip]["secs"])
			var got: float = _tread(r, clip)
			print("     %-15s %-5s says %.2f m/s, feet %.2f m/s (%+d %%)" % [id, clip, want, got, roundi((got / want - 1.0) * 100.0)])
			ok(absf(got / want - 1.0) < 0.25, "%s %s: feet %.2f, stride %.2f m/s" % [id, clip, got, want])
		r.free()
	CharRig.forget()

func test_player_clips() -> void:
	var r: CharRig = await _rig(["player"])
	for clip: String in ["idle", "aim_idle", "walk", "run", "strafe_l", "strafe_r", "back", "downed_crawl"]:
		ok(r.anim.has_animation(clip), "player has no " + clip)
	for bone: String in ["hand_r", "hand_l", "fore_l", "fore_r", "head", "chest"]:
		ok(r.bones.has(bone), "player has no bone " + bone)
	r.free()
	CharRig.forget()

func test_boss_bodies_share_bones() -> void:
	var r: CharRig = await _rig(RotBody.IDS)
	eq(r._bodies.size(), 3, "bodies on one skeleton")
	for list: Array in [RotBody.IDLE, RotBody.WALK]:
		for clip: String in list:
			ok(r.anim.has_animation(clip), "boss has no " + clip)
	var facts: Dictionary = CharRig.info("boss1")
	for list: Array in [RotBody.SWIPE, RotBody.STOMP, RotBody.THROW, RotBody.SCREAM]:
		for row: Array in list:
			ok(r.anim.has_animation(row[0]), "boss has no " + row[0])
			if facts["contact"].has(row[0]): # the others are ours to choose
				near(row[1], float(facts["contact"][row[0]]), 0.001, "contact of " + row[0])
	near(RotBody.SWAP[2], float(facts["swap"]["stage2"]), 0.001, "swap to the second body")
	near(RotBody.SWAP[3], float(facts["swap"]["stage3"]), 0.001, "swap to the third body")
	r.free()
	CharRig.forget()

const KINDS: Array[String] = ["walker", "runner", "brute", "spitter", "dummy", "hound"]
const PEOPLE: Array[String] = ["", "_town", "_pier"]    # the resort's have no suffix

func _bodies() -> Array[String]:
	var out: Array[String] = []
	for people: String in PEOPLE:
		for kind: String in KINDS:
			out.append(kind + people)
	return out

## Every map has its own people, and a map without any gets the resort's.
func test_every_map_has_its_own_crowd() -> void:
	var model: GDScript = preload("res://client/crowd/model.gd")
	var seen: Dictionary[String, String] = {}
	for map: String in ["classic", "big", "resort"]:
		var cast: String = Data.map(map).get("cast", "")
		ok("_" + cast in PEOPLE or cast == "resort", "%s: no such cast '%s'" % [map, cast])
		for kind: String in KINDS:
			var file: String = model.body(kind, cast)
			ok(ResourceLoader.exists(file), "%s has no %s" % [map, kind])
			ok(not seen.has(file), "%s and %s share %s" % [map, seen.get(file, ""), file])
			seen[file] = map
	for kind: String in KINDS:
		eq(model.body(kind, "nobody"), "res://client/crowd/baked/%s.res" % kind, "fallback of " + kind)

## Same class, same silhouette: the clothes may not make anybody much bigger, and the budget stays.
func test_bodies_keep_their_budget() -> void:
	var most: Dictionary = {"walker": [12600, 3600, 1290], "runner": [12600, 3600, 1290], "brute": [12600, 3700, 1290], "spitter": [11800, 3450, 1290], "dummy": [11100, 3300, 1340], "hound": [6500, 1850, 620]}
	for id: String in _bodies():
		var meshes: Array = load("res://client/crowd/baked/%s.res" % id).get_meta("meshes")
		for i: int in 3:
			var n: int = meshes[i].surface_get_array_index_len(0) / 3
			ok(n <= most[id.get_slice("_", 0)][i], "%s has %d triangles in LOD %d" % [id, n, i])

func test_crowd_is_baked_from_these_models() -> void:
	var clips: Array = preload("res://client/crowd/crowd.gd").CLIPS
	for id: String in _bodies():
		var file: String = "res://client/crowd/baked/%s.res" % id
		ok(ResourceLoader.exists(file), "no bake of " + id)
		var baked: Dictionary = load(file).get_meta("clips")
		var facts: Dictionary = CharRig.info(id if id.begins_with("hound") else "zombie_" + id)["clips"]
		for clip: String in clips:
			if not facts.has(clip):
				continue
			ok(baked.has(clip), "%s: %s is not baked" % [id, clip])
			if baked.has(clip):
				near((baked[clip] as Vector4).z, float(facts[clip]["secs"]), 0.05, "%s %s length" % [id, clip])
				if float(facts[clip]["metres"]) > 0.0:
					near((baked[clip] as Vector4).w, float(facts[clip]["metres"]), 0.02, "%s %s stride" % [id, clip])

func test_way_up() -> void:
	var crowd: GDScript = preload("res://client/crowd/crowd.gd")
	var c: Node3D = crowd.new()
	var s: Variant = crowd.Pose.new()
	s.clip = crowd.WALK
	s.was = E.ZS.CHASE
	eq(c._way_up(s, Vector3(0.0, 1.9, 0.0)), crowd.CLIMB, "a ladder")
	eq(c._way_up(s, Vector3(1.0, -6.0, 0.0)), crowd.FALL, "a drop")
	s.was = E.ZS.WINDOW
	eq(c._way_up(s, Vector3(2.4, 4.6, 0.0)), crowd.VAULT, "a window")
	s.was = E.ZS.CLIMB
	s.clip = crowd.VAULT
	s.phase = 0.6
	eq(c._way_up(s, Vector3(2.4, -4.0, 0.0)), crowd.VAULT, "the second half of a window")
	c.free()

func test_words() -> void:
	for key: String in ["boss_blocked", "boss_soaked"]:
		ok(Data.text(key) != key and Data.text(key) != "", "no text for " + key)
	ok((Data.strings["dummy_say"] as Array).size() > 3, "The Idiot has little to say")

func test_attack_mark_stays_small() -> void:
	var crowd: GDScript = preload("res://client/crowd/crowd.gd")
	var half: float = tan(deg_to_rad(37.5))
	for d: float in [0.5, 1.5, 2.5, 4.0, 8.0]:
		var share: float = minf(1.3, crowd._mark_size(d, half)) * crowd.MARK_HIGH / (2.0 * d * half)
		ok(share <= 0.0901, "%.0f %% of the picture at %.1f m" % [share * 100.0, d])
	eq(crowd._mark_size(0.9, half), 0.0, "in my face")
