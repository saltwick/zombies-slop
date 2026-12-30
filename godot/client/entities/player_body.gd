class_name PlayerBody
extends Node3D
## A player's body in motion: legs from one clip, arms and head from a second one on top, then the aim, then the hand with the gun.
## The clips lean, lie and sit by themselves; this node only turns the hips into the way they walk and squashes on a pop.

const SPARE := "res://assets/orig/models/player.glb"
const ARMS: Array[String] = ["shoulder_l", "shoulder_r", "arm_l", "arm_r", "fore_l", "fore_r", "hand_l", "hand_r", "fingers_l", "fingers_r"]
const TORSO: Array[String] = ["chest", "neck", "head", "jaw"]
const TOPS := {"aim_idle": false, "fire": false, "reload": true, "throw": true, "melee": true, "cast": true, "wave": true, "point": true, "honk": true} # true = the torso too
const GRIP := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(0.0, -0.085, 0.03))
# E.F as numbers: looking the names up eight times per body and frame shows in the profile
static var DOWN: int = E.F["DOWN"]
static var SPRINT: int = E.F["SPRINT"]
static var ADS: int = E.F["ADS"]
static var RELOAD: int = E.F["RELOAD"]
static var AIR: int = E.F["AIR"]
static var SIT: int = E.F["SIT"]
static var BLOCK: int = E.F["BLOCK"]
static var SLIDE: int = E.F["SLIDE"]
const RUN_FROM := 3.3                 # m/s: below it is a walk
const FULL := {"sit": 1, "downed_idle": 1, "downed_crawl": 1, "revive": 1, "dance1": 1, "dance2": 1, "death": 1, "victory": 1} # the whole body is busy, no aiming

static var _tops: Dictionary = {}     # AnimationLibrary per rig source

var q: PView
var rig: CharRig
var hand: BoneAttachment3D
var state: String = "idle"
var reviving: bool = false
var turned: float = 0.0               # hips against the look
var _top: AnimationPlayer
var _top_clip: String = ""
var _top_t: float = 0.0               # seconds the current gesture still runs
var _w: float = 0.0
var _base: Array[Quaternion] = []
var _bone_ix: PackedInt32Array = []
var _fire: float = 0.0
var _slash: float = 0.0
var _emote: float = 0.0
var _air: float = 0.0
var _pop: float = 0.0
var _pop_v: float = 0.0
var _gun: Node3D
var _gun_id: String = ""
var _gun_look: int = -1
var _flags: int = 0
var _knife: Node3D
var _knife_id: String = ""
var _front: bool = false

func setup(view: PView, world: Node) -> void:
	q = view
	rig = CharRig.make(["player"], world, 1.85, SPARE)
	add_child(rig)
	if rig.skel == null:
		return
	hand = BoneAttachment3D.new()
	hand.bone_name = "hand_r" if rig.has_bone("hand_r") else rig.skel.get_bone_name(0)
	rig.skel.add_child(hand)
	_make_top()

## The second player owns copies of the gesture clips that only know the upper half.
func _make_top() -> void:
	if not rig.has("aim_idle") or not rig.has_bone("chest"):
		return
	var key: int = rig.anim.get_animation("aim_idle").get_instance_id()
	if not _tops.has(key):
		var lib := AnimationLibrary.new()
		for id: String in TOPS:
			if not rig.has(id):
				continue
			var a: Animation = rig.anim.get_animation(id).duplicate(true)
			for t: int in range(a.get_track_count() - 1, -1, -1):
				var b: String = str(a.track_get_path(t).get_concatenated_subnames())
				if a.track_get_type(t) != Animation.TYPE_ROTATION_3D or not (b in ARMS or (TOPS[id] and b in TORSO)):
					a.remove_track(t)
			lib.add_animation(id, a)
		_tops[key] = lib
	_top = AnimationPlayer.new()
	_top.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	rig.anim.get_parent().add_child(_top)
	_top.root_node = _top.get_path_to(rig.anim.get_node(rig.anim.root_node))
	_top.add_animation_library("", _tops[key])
	for b: String in ARMS + TORSO:
		if rig.has_bone(b):
			_bone_ix.append(rig.bone(b))
	_base.resize(_bone_ix.size())

func dye(c: Color) -> void:
	rig.paint("dye", c)

## Squash and stretch: blip in, landing, back on the feet.
func pop(power: float) -> void:
	_pop_v = power

func gesture(id: String, secs: float = 0.0, blend: float = 0.08) -> void:
	if _top == null or not _top.has_animation(id):
		return
	var long: float = _top.get_animation(id).length
	_top_t = secs if secs > 0.0 else long
	_top.stop(true)
	_top.play(id, blend, long / _top_t if id not in ["wave", "aim_idle"] else 1.0)
	_top_clip = id

# ---- every frame ----
func update(dt: float, row: Dictionary, far: float) -> void:
	rig.far(far)
	_flags = q.flags
	_spring(dt)
	_legs(dt)
	if rig.skel == null:
		return
	rig.advance(dt)
	var full: bool = FULL.has(state)
	_listen(row)
	_upper(dt, full)
	if not full:
		_aim()
		if q.hands == PView.H.FISTS or q.cast_t > 0.0 or _flags & BLOCK:
			_script_arms()
	_hold(row, full)

func _spring(dt: float) -> void:
	if absf(_pop) + absf(_pop_v) < 0.002:
		scale = Vector3.ONE
		return
	_pop_v += (-_pop * 420.0 - _pop_v * 17.0) * dt
	_pop = clampf(_pop + _pop_v * dt, -0.6, 0.6)
	scale = Vector3(1.0 - _pop * 0.5, 1.0 + _pop, 1.0 - _pop * 0.5)

func _legs(dt: float) -> void:
	var v := Vector2(q.vel.x, q.vel.z)
	var speed: float = v.length()
	var want: float = 0.0
	var rate: float = 1.0
	var blend: float = 0.16
	var was: String = state
	var air: bool = _flags & AIR and not (_flags & DOWN)
	if _flags & DOWN:
		state = "downed_crawl" if speed > 0.2 else "downed_idle"
		rate = rig.pace("downed_crawl", speed) if speed > 0.2 else 1.0
	elif _flags & SIT:
		state = "sit"
	elif q.emote == "dance" and q.emote_t > 0.0:
		if was != "dance1" and was != "dance2":
			state = "dance1" if (q.id + int(q.p1.x)) % 2 == 0 else "dance2"
	elif q.emote == "victory" and q.emote_t > 0.0:
		state = "victory"
	elif q.ride > 0.5:
		state = "aim_idle"
	elif _flags & SLIDE:
		state = "slide"
		blend = 0.08
	elif air:
		_air += dt
		state = "jump" if q.vel.y > 0.6 and (was != "fall") else ("fall" if _air > 0.12 else was)
		blend = 0.1
	elif reviving and speed < 0.6:
		state = "revive"
	elif speed < 0.35:
		state = "idle"
	else:
		var ahead: float = -sin(q.yaw) * v.x - cos(q.yaw) * v.y
		var right: float = cos(q.yaw) * v.x - sin(q.yaw) * v.y
		var way: float = atan2(-right, ahead)         # 0 ahead, + to the left (counter-clockwise from above)
		if absf(way) < 1.95:
			state = "run" if speed > RUN_FROM * (0.88 if was == "run" else 1.0) else "walk"
			if state == "walk" and absf(way) > 1.0:
				state = "strafe_l" if way > 0.0 else "strafe_r"
				way -= signf(way) * PI * 0.5
			want = clampf(way, -1.25, 1.25)
		else:
			state = "back"
			want = clampf(way - signf(way) * PI, -1.1, 1.1)
		rate = rig.pace(state, speed, 0.45, 2.7)
	if not air:
		if _air > 0.25:
			pop(-2.6)
		_air = 0.0
	turned = lerpf(turned, want, minf(1.0, dt * 9.0))
	rig.rotation.y = turned
	rig.play(state, blend)
	rig.speed(rate)

## What just happened, from the counters that the events set.
func _listen(row: Dictionary) -> void:
	if q.fire_t > _fire + 0.2 and _top_clip not in ["melee", "throw"]:
		gesture("fire", 0.0, 0.0)
	_fire = q.fire_t
	if q.slash_t > _slash + 0.1:
		gesture("melee", 0.45, 0.05)
	_slash = q.slash_t
	if q.emote_t > _emote + 0.5 and q.emote in ["wave", "point", "honk"]:
		gesture(q.emote)
	_emote = q.emote_t
	if _flags & RELOAD and _top_clip != "reload" and _top_t <= 0.0:
		gesture("reload", maxf(0.6, float(Data.row("weapons", q.weapon).get("reload", 2.0))), 0.12)
	elif _top_clip == "reload" and not (_flags & RELOAD):
		_top_t = 0.0
	if row.get("dead", false):
		_top_t = 0.0

func _upper(dt: float, full: bool) -> void:
	if _top == null:
		return
	_top_t = maxf(0.0, _top_t - dt)
	var loose: bool = _flags & SPRINT and not (_flags & ADS) and state == "run"
	if _top_t <= 0.0 and _top_clip != "aim_idle" and not loose:
		_top.play("aim_idle", 0.16)
		_top_clip = "aim_idle"
	var on: bool = not full and (_top_t > 0.0 or not (loose or q.hands == PView.H.FISTS))
	_w = move_toward(_w, 1.0 if on else 0.0, dt * 8.0)
	if _w <= 0.0:
		return
	var skel: Skeleton3D = rig.skel
	for i: int in _bone_ix.size():
		_base[i] = skel.get_bone_pose_rotation(_bone_ix[i])
	_top.advance(dt)
	var arms: int = _bone_ix.size() - TORSO.size()
	var torso: bool = TOPS.get(_top_clip, false)
	for i: int in _bone_ix.size():
		if i >= arms and not torso:
			skel.set_bone_pose_rotation(_bone_ix[i], _base[i])
		elif _w < 1.0:
			skel.set_bone_pose_rotation(_bone_ix[i], _base[i].slerp(skel.get_bone_pose_rotation(_bone_ix[i]), _w))

## Chest back towards the look, up and down with it. The arms take the rest so that the barrel really points there.
func _aim() -> void:
	var p: float = clampf(-q.pitch, -1.2, 1.2)
	if absf(turned) > 0.02 or absf(p) > 0.02:
		rig.turn("spine", Quaternion(Vector3.UP, -turned * 0.5))
		rig.turn("chest", Quaternion(Vector3.UP, -turned * 0.5) * Quaternion(Vector3.RIGHT, p * 0.5))
		rig.turn("neck", Quaternion(Vector3.RIGHT, p * 0.3))
		if _w > 0.5:
			var a := Quaternion(Vector3.RIGHT, p * 0.5)
			rig.turn("shoulder_r", a)
			rig.turn("shoulder_l", a)

## Poses no clip has: boxing with pool noodles, the lid as a shield, a spell from the free hand.
func _script_arms() -> void:
	var g: float = q.pitch * 0.5
	if q.hands == PView.H.FISTS:
		for side: Array in [["r", q.punch_r, 1.0], ["l", q.punch_l, -1.0]]:
			var out: float = clampf(float(side[1]) * 3.0, 0.0, 1.0)
			var wind: float = clampf(-float(side[1]), 0.0, 1.0)
			rig.pose("arm_" + side[0], lerpf(lerpf(-0.75, -1.5 - g, out), 0.9, wind), 0.12 * float(side[2]), 0.0)
			rig.pose("fore_" + side[0], lerpf(-1.35, -0.05, maxf(out, wind)))
	elif _flags & BLOCK:
		rig.pose("arm_r", -1.35 - g, 0.45)
		rig.pose("fore_r", -0.75)
		rig.pose("arm_l", -0.9 - g, -0.4)
		rig.pose("fore_l", -0.9)
	if q.cast_t > 0.0:
		_spell_arm(g)

## The free arm while a spell leaves it. The gun stays in the other one.
func _spell_arm(g: float) -> void:
	var c: float = sin(PI * clampf(q.cast_t / 0.45, 0.0, 1.0))
	match q.cast:
		"push":
			rig.pose("arm_l", -1.55 - g, -0.1)
			rig.pose("fore_l", -1.1 * (1.0 - c))
		"up":
			rig.pose("arm_l", -2.9 * c - 0.4, 0.0, 0.15)
			rig.pose("fore_l", -0.25)
		"hold":
			rig.pose("arm_l", -1.5 - g * 0.8, -0.15, 0.1)
			rig.pose("fore_l", -0.35)
		_:
			rig.pose("arm_l", lerpf(-2.7, -1.3 - g, clampf(1.0 - q.cast_t / 0.45, 0.0, 1.0) * 1.6), -0.2)
			rig.pose("fore_l", -0.5 * (1.0 - c))

# ---- in the hand ----
func _hold(row: Dictionary, full: bool) -> void:
	if hand == null:
		return
	var look: int = q.tier * 2 + int(q.pap)
	if q.weapon != _gun_id or look != _gun_look:
		_gun_id = q.weapon
		_gun_look = look
		if _gun:
			_gun.queue_free()
		_gun = GunModels.make(q.weapon, {"id": q.weapon, "pap": q.pap, "tier": q.tier})
		if _gun:
			if q.weapon == "cards":
				add_child(_gun)
				_gun.rotation = Vector3(-0.96, 0.18, 0.09)
			else:
				hand.add_child(_gun)
				_gun.transform = GRIP
			_front = false
	var blade: bool = q.slash_t > 0.0 or bool(row.get("kout", false))
	var free: bool = q.hands == PView.H.GUN and _top_clip not in ["wave"] and (not full or state in ["downed_idle", "downed_crawl"])
	if blade and free:
		var id: String = str(row.get("knife", ""))
		if id != _knife_id:
			_knife_id = id
			if _knife:
				_knife.queue_free()
			_knife = KnifeModels.make(id)
			if _knife:
				hand.add_child(_knife)
				_knife.transform = GRIP
	if _knife:
		_knife.visible = blade and free
	if _gun == null:
		return
	_gun.visible = free and not blade
	if q.weapon == "cards":
		for w: Dictionary in row.get("weapons", []):
			if w.id == "cards" and w.has("backs"):
				GunModels.set_backs(_gun, w.backs)
				break
		var wrist: Vector3 = rig.point("hand_l") if rig.has_bone("hand_l") else hand.global_position
		if rig.has_bone("fore_l"):
			wrist = wrist.lerp(rig.point("fore_l"), 0.3)
		_gun.position = to_local(wrist) + Vector3(0.095, 0.095, 0.06)
	var front: bool = q.weapon == "shield" and _flags & BLOCK and not full
	if front != _front: # the bin lid turns its face to the trouble
		_front = front
		_gun.reparent(rig if front else hand, false)
		_gun.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.04, 1.12, 0.55)) if front else GRIP
