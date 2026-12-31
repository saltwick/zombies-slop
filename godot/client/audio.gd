extends Node
## Client mixer. play() returns an opaque generation number, so a stale stop()
## can never silence a recycled voice. Positions in metres, vol and rate linear.

const BUSES := ["Master","SFX","Music","UI","Ambience","Voice"]
const MATERIAL := {"wood":"wood","tavern":"wood","docks":"wood","pier":"wood","ticket":"wood","wheel":"metal","industrial":"metal","powerhouse":"metal","laundry":"tile","asylum":"tile","pool":"tile","hotel":"carpet","library":"carpet","casino":"carpet","tent":"carpet","arcade":"tile"}
const FLOOR := {"grey":"common","green":"uncommon","blue":"rare","purple":"epic","pink":"unreal","gold":"bananas"}
const ACTIONS := {
	"revived":"revive","gunbreak":"gunbreak","goose":"honk","boom":"boom","poweron":"poweron",
	"win":"win","over":"over","roundend":"roundend","toilet":"toilet","rune":"rune","tether":"tether",
	"blade":"blade","slash":"melee","down":"down","block":"shieldBlock","quest_done":"quest_done",
	"bench":"bench","learn":"altar","banana":"tier_up","pack":"machine","tier":"tier_up","nade":"throw"
}
const BOSS := {
	"rise":"Rise","hearts":"Hearts","shieldoff":"Shield","wave":"Warn","swipe":"Swipe","stomp":"Growl",
	"throw":"Throw","scream":"Wind","charge":"Paws","slamwall":"Wall","sweep":"Charge","pull":"Maw",
	"rain":"Rain","rage":"Rage","die":"Die","stage":"Rage"
}
const LAND := {"wave":"Ring","stomp":"Step","throw":"Swipe","scream":"Scream","charge":"Rush","sweep":"Hum","pull":"Inhale"}

class Voice:
	var node: Variant # AudioStreamPlayer, AudioStreamPlayer2D or AudioStreamPlayer3D
	var key: String
	var handle: int
	var weight: float
	var gain: float
	var goal: float
	var bus: String
	var looping: bool
	var retiring: bool
	var check_at: float

var ctx: Ctx
var _enabled := false
var _bank: Dictionary
var _cache: Dictionary[String,AudioStream] = {}
var _missing: Dictionary = {}
var _next: Dictionary = {}
var _last: Dictionary = {}
var _spatial: Array[Voice] = []
var _flat: Array[Voice] = []
var _stereo: Array[Voice] = []
var _active: Dictionary[int,Voice] = {}
var _serial := 0
var _time := 0.0
var _scan_at := 0.0
var _ray_index := 0
var _duck := 0.0
var _duck_until := 0.0
var _music_db := 0.0
var _gun_duck := 0.0
var _threat_until := 0.0
var _gun_bus := -1
var _occluded: Dictionary = {}
var _room: AudioEffectReverb
var _song := ""
var _zone := ""
var _music: Array[int] = []
var _ambience := 0
var _danger := 0.0
var _groan := 0.0
var _beat := 0.0
var _step := 0.0
var _balance := -1
var _kills: Array[float] = []
var _horn := 0.0
var _attacks: Dictionary[int,float] = {}
var _surfaces: Dictionary[int,int] = {}
var _box_handle := 0
var _box_id := ""
var _pending: Array[Dictionary] = []
var _held: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func setup(context: Ctx) -> void:
	ctx = context
	ctx.audio = self
	set_process(false)
	if DisplayServer.get_name() != "headless":
		_activate()

## A UI root can keep one of these across games. It yields the sound hook to Game.
func setup_menu() -> void:
	setup(Ctx.new())
	if _enabled:
		App.state_changed.connect(_menu_state)
		_menu_state(App.state)

func _menu_state(state: String) -> void:
	var show := state in ["menu","lobby","connecting"]
	ctx.G.phase = "lobby" if show else "off"
	if show:
		_hook_ui()

## While the game is paused its own mixer is silent. Its hook comes back with the game.
func speak_for_ui(on: bool) -> void:
	if on:
		_hook_ui()
	elif App.ctx and App.ctx.audio:
		App.ctx.audio._hook_ui()

func _exit_tree() -> void:
	for h: int in _active.keys():
		stop(h)
	for pool: Array in [_spatial, _flat, _stereo]:
		for voice: Voice in pool:
			voice.node.stream = null
	_cache.clear()

func _activate() -> void:
	if _enabled:
		return
	_enabled = true
	_bank = Data.t("sounds")
	_buses()
	_levels("")
	Settings.changed.connect(_levels)
	ctx.on("phase", _bind_weapons)
	ctx.on("welcome", func(_e: Dictionary) -> void:
		_pending.clear()
		for sid: int in _surfaces.keys():
			_end_surface(sid))
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 4.0
		p.max_db = 0.0
		p.attenuation_filter_db = -14.0
		_pool(_spatial, p)
	for i in 16:
		_pool(_flat, AudioStreamPlayer2D.new())
	for i in 8:
		_pool(_stereo, AudioStreamPlayer.new())
	for k: String in ACTIONS:
		ctx.on(k, _event.bind(k))
	for k: String in ["fire","power","emote","wonder","slam","spit","dmg","board","door","buy","box","dummy",
		"powerup","llama","zdie","round","duck","tp","phase","zspawn","zgone","landed","boss","blip","react",
		"cast","surf","glow","case","unbox","case_got","card","ice","gum","g","chat"]:
		ctx.on(k, _event.bind(k))
	_hook_ui()
	set_process(true)

func _hook_ui() -> void:
	if ResourceLoader.exists("res://ui/kit/ui.gd"):
		var ui: Variant = load("res://ui/kit/ui.gd")
		if ui.can_instantiate():
			ui.sound_hook = play

func _bind_weapons(e: Dictionary) -> void:
	if e.get("was") == "lobby" and ctx.weapons and ctx.weapons.has_signal("switched"):
		ctx.weapons.connect("switched",func(_id: String) -> void: play("equip"))

func _pool(pool: Array[Voice], node: Node) -> void:
	var v := Voice.new()
	v.node = node
	add_child(node)
	pool.append(v)

func _buses() -> void:
	for bus: String in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_gun_bus = _route("Weapons","SFX")
	AudioServer.set_bus_volume_db(_gun_bus,0.0)
	for bus: String in ["Weapons","SFX","Voice"]:
		var route := "Occluded " + bus
		var dst := _route(route,bus)
		_occluded[bus] = route
		if AudioServer.get_bus_effect_count(dst) == 0:
			var low := AudioEffectLowPassFilter.new()
			low.cutoff_hz = 1350.0
			low.resonance = 0.55
			AudioServer.add_bus_effect(dst,low)
			AudioServer.set_bus_volume_db(dst,-3.0)
	var idx := AudioServer.get_bus_index("SFX")
	for i in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx,i) is AudioEffectReverb:
			_room = AudioServer.get_bus_effect(idx,i)
	if not _room:
		_room = AudioEffectReverb.new()
		_room.wet = 0.07
		_room.dry = 1.0
		AudioServer.add_bus_effect(idx, _room)
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0,i) is AudioEffectHardLimiter:
			return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -2.0
	AudioServer.add_bus_effect(0, limiter)

func _route(bus: String, to: String) -> int:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count-1
		AudioServer.set_bus_name(idx,bus)
		AudioServer.set_bus_send(idx,to)
	return idx

func _levels(_key: String) -> void:
	for bus: String in BUSES:
		var level: Variant = Settings.value("vol_" + bus.to_lower())
		if level == null:
			level = Settings.value("vol_sfx")
		var db := linear_to_db(maxf(0.00001, float(level)))
		if bus == "Master":
			db -= 4.0
		if bus == "Music":
			_music_db = db
			db -= _duck
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), db)

func _warn(key: String) -> void:
	if not _missing.has(key):
		_missing[key] = true
		push_warning("Missing audio: " + key)

func _stream(path: String, looping: bool) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var clip: AudioStream
	if ResourceLoader.exists(path):
		clip = load(path) as AudioStream
	if not clip:
		_warn(path)
	elif clip is AudioStreamOggVorbis:
		clip.loop = looping
	_cache[path] = clip
	return clip

func _position() -> Vector3:
	return ctx.camera.global_position if is_instance_valid(ctx.camera) else Vector3.ZERO

func _material() -> String:
	if ctx.player and ctx.grid:
		var at := ctx.player.pos
		if ctx.ground and ctx.ground.at(at).get("element") == "ice":
			return "ice"
		if ctx.grid.water_at(at) > at.y or (ctx.ground and ctx.ground.at(at).get("element") == "water"):
			return "water"
	return MATERIAL.get(_zone,"stone")

func play(key: String, opts: Dictionary = {}) -> int:
	if not _enabled or float(opts.get("vol",1.0)) <= 0.0:
		return 0
	if key == "step":
		key += "_" + str(opts.get("material",_material()))
	if key == "knifeDraw" and ctx.me.has("knife"):
		var drawn := "knife_" + str(ctx.me.knife)
		if _bank.has(drawn):
			key = drawn
	# The viewmodel sends these when the hand actually touches the part, including fast reloads.
	if ctx.weapons and key.begins_with("gun_"):
		var family := str(Data.row("weapons",ctx.weapons.current).get("class","handgun"))
		var stage: String = _bank.get(key,{}).get("alias","")
		if stage.begins_with("reload_rifle_"):
			key = stage.replace("rifle",family)
	if key == "reload" and ctx.weapons:
		key = "equip"
	if not _bank.has(key):
		_warn(key)
		return 0
	var row: Dictionary = _bank[key]
	key = row.get("alias",key)
	var bus: String = opts.get("bus","Weapons" if row.group == "gun" else row.bus)
	var world: bool = opts.get("pos") is Vector3 and row.distance > 0
	var dist: float = _position().distance_to(opts.pos) if world else 0.0
	if (world and dist >= row.distance) or _time < float(_next.get(key,0.0)):
		return 0
	var weight := float(row.priority) - minf(25, dist*1.35)
	var pool := _spatial if world else (_stereo if bus in ["Music","Ambience"] else _flat)
	var voice := _select(pool, key, weight, int(row.max_voices))
	if not voice:
		return 0
	var count: int = row.files.size()
	if count == 0:
		_warn(key)
		return 0
	var pick := _rng.randi_range(0,count-1)
	if count > 1 and pick == int(_last.get(key,-1)):
		pick = (pick + _rng.randi_range(1,count-1)) % count
	var clip := _stream(row.files[pick], row.loop)
	if not clip:
		return 0
	_next[key] = _time + row.cooldown_ms * 0.001
	_last[key] = pick
	stop(voice.handle)
	_serial += 1
	voice.handle = _serial
	voice.key = key
	voice.weight = weight
	voice.looping = row.loop
	voice.retiring = false
	voice.bus = bus
	voice.goal = float(opts.get("vol",1.0)) * db_to_linear(row.volume + (0.0 if row.loop else _rng.randf_range(-1.2,0.8)))
	voice.gain = 0.0 if row.loop else voice.goal
	_active[_serial] = voice
	var p: Variant = voice.node
	p.stream = clip
	p.bus = bus
	p.pitch_scale = clampf(float(opts.get("rate",1.0)) * _rng.randf_range(row.pitch[0],row.pitch[1]),0.25,4.0)
	p.volume_db = linear_to_db(maxf(0.0001,voice.gain))
	if world:
		p.global_position = opts.pos
		p.max_distance = row.distance
		p.attenuation_filter_cutoff_hz = 17500.0
		voice.check_at = 0.0
	elif p is AudioStreamPlayer2D:
		p.position = get_viewport().get_visible_rect().size * 0.5
	p.play()
	if row.priority >= 95 and bus == "Voice":
		_threat_until = _time + 0.31
	if row.priority >= 90 and bus != "Music":
		_duck_until = maxf(_duck_until,_time + (0.96 if row.group == "moment" else 0.25))
	return _serial

func _select(pool: Array[Voice], key: String, weight: float, limit: int) -> Voice:
	var same := 0
	var oldest: Voice
	var free: Voice
	var weak: Voice
	for v: Voice in pool:
		if not v.handle:
			free = v
			continue
		if v.key == key:
			same += 1
			if not oldest or v.handle < oldest.handle:
				oldest = v
		if not weak or v.weight < weak.weight or v.weight == weak.weight and v.handle < weak.handle:
			weak = v
	if same >= limit:
		return oldest if oldest.weight <= weight + 6 else null
	return free if free else (weak if weak and weak.weight <= weight else null)

func loop(key: String, opts: Dictionary = {}) -> int:
	return play(key,opts)

func stop(handle: int, fade: bool = false) -> void:
	var v: Voice = _active.get(handle)
	if not v:
		return
	if fade:
		v.goal = 0.0
		v.retiring = true
		return
	_active.erase(handle)
	v.node.stop()
	v.handle = 0

## A running loop louder, softer, faster. False when it is not running any more.
func level(handle: int, vol: float, rate: float = 1.0) -> bool:
	var v: Voice = _active.get(handle)
	if not v or v.retiring:
		return false
	v.goal = vol * db_to_linear(_bank[v.key].volume)
	v.node.pitch_scale = clampf(rate,0.25,4.0)
	return true

func move(handle: int, pos: Vector3) -> void:
	var v: Voice = _active.get(handle)
	if v and v.node is AudioStreamPlayer3D:
		v.node.global_position = pos

func _process(dt: float) -> void:
	_time += dt
	var d := move_toward(_duck,8.0 if _time < _duck_until else 0.0,dt*(160 if _time < _duck_until else 20))
	if d != _duck:
		_duck = d
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"),_music_db - _duck)
	var danger := _time < _threat_until
	var trim := move_toward(_gun_duck,8.0 if danger else 0.0,dt*(400 if danger else 30))
	if trim != _gun_duck:
		_gun_duck = trim
		AudioServer.set_bus_volume_db(_gun_bus,-trim)
	_update(_spatial,dt)
	_update(_flat,dt)
	_update(_stereo,dt)
	_occlude()
	_delays()
	if _time >= _scan_at:
		_scan_at = _time + 0.08
		_scan()

func _update(pool: Array[Voice], dt: float) -> void:
	for v: Voice in pool:
		if not v.handle:
			continue
		if not v.node.playing:
			stop(v.handle)
		elif v.looping:
			v.gain = move_toward(v.gain,v.goal,dt * (1.5 if v.bus == "Music" else 4.0))
			v.node.volume_db = linear_to_db(maxf(0.0001,v.gain))
			if v.retiring and v.gain <= 0:
				stop(v.handle)

func _occlude() -> void:
	if not ctx.grid or not ctx.camera:
		return
	var ear := _position()
	var budget := 2
	for i in _spatial.size():
		_ray_index = (_ray_index + 1) % _spatial.size()
		var v := _spatial[_ray_index]
		if not v.handle or v.check_at > _time:
			continue
		v.check_at = _time + 0.17
		var delta: Vector3 = v.node.global_position + Vector3.UP*0.25 - ear
		var dist := delta.length()
		if dist < 1.0:
			continue
		var blocked := ctx.grid.ray(ear,delta/dist,dist) < dist - 0.32
		v.node.bus = _occluded.get(v.bus,v.bus) if blocked else v.bus
		budget -= 1
		if budget == 0:
			break

func _score(track: String) -> void:
	if _song != track:
		for h in _music:
			stop(h,true)
		_music.clear()
		_song = track
		if track != "":
			var keys: Array = ["music_combat1","music_combat2","music_combat3"] if track == "combat" else ["music_" + track]
			# Decode headers before taking the mixer lock. All stem starts reach one mix block.
			for key: String in keys:
				if _bank.has(key):
					_stream(_bank[key].files[0],true)
			AudioServer.lock()
			for key: String in keys:
				_music.append(loop(key))
			AudioServer.unlock()
	if track == "combat":
		for i in _music.size():
			var v: Voice = _active.get(_music[i])
			if v:
				v.goal = 1.0 if i == 0 else smoothstep(0.12,0.57,_danger) if i == 1 else smoothstep(0.45,1.0,_danger)

func _scan() -> void:
	if not ctx.playing():
		_score("menu" if ctx.G.get("phase") == "lobby" else "")
		return
	var ear := _position()
	var count := 0
	var nearest: ZView
	var best := 256.0
	var heavy: ZView
	var heart: ZView
	for id: int in ctx.zombies:
		var z: ZView = ctx.zombies[id]
		var d := ear.distance_squared_to(z.pos)
		if d > 256.0:
			continue
		if z.type == "heart":
			if not heart or d < heart.pos.distance_squared_to(ear):
				heart = z
			continue
		count += 1
		if d < best:
			nearest = z
			best = d
		if (z.type == "brute" or z.type == "boss") and z.speed > 0.1 and (not heavy or d < heavy.pos.distance_squared_to(ear)):
			heavy = z
		if z.state == E.ZS.ATTACK:
			if not _attacks.has(id):
				var wind: Dictionary = Data.t("ai").get("windup",{})
				_attacks[id] = _time + float(wind.get(z.type,0.42))
				play("hound_windup" if z.type == "hound" else "windup",{"pos":z.pos})
			elif _time >= _attacks[id]:
				_attacks[id] = INF
				play("attack",{"pos":z.pos})
		else:
			_attacks.erase(id)
	_danger = move_toward(_danger,minf(count/10.0,1.0),0.09 if count > _danger*10 else 0.035)
	var boss: Variant = ctx.G.get("boss")
	var stage := int(boss.get("stage",0)) if boss is Dictionary else 0
	if stage:
		_score("boss" + str(clampi(stage,1,3)))
	elif boss is Dictionary and boss.has("id"):
		_score("llama")
	elif float(ctx.G.get("duckSong",0.0)) > 0.0:
		_score("duck")
	elif ctx.G.get("special") == "hound":
		_score("hound")
	else:
		_score("calm" if float(ctx.G.get("inter",0)) > 0.0 else "combat")
	if nearest and _time >= _groan:
		var cue := "groan_" + nearest.type
		if nearest.type == "runner" and ctx.camera and ctx.camera.is_position_behind(nearest.pos):
			cue = "scream"
		elif nearest.state == E.ZS.TINY:
			cue = "squeak"
		elif nearest.type == "boss":
			cue = "rotBreath"
		play(cue,{"pos":nearest.pos})
		_groan = _time + _rng.randf_range(1.55,2.24) - _danger*0.66
	if heavy and _time >= _step:
		play("brute_step" if heavy.type == "brute" else ("rotPaw" if stage == 2 else "rotStep"),{"pos":heavy.pos})
		_step = _time + clampf(1.45/heavy.speed,0.28,0.87)
	if _time >= _beat:
		if heart:
			play("rotHeart",{"pos":heart.pos})
		if ctx.me.get("down",false) or float(ctx.me.get("hp",100)) < 26:
			play("heartbeat")
		_beat = _time + 0.87
	if ctx.grid:
		_environment(ear)

func _environment(ear: Vector3) -> void:
	var area: Dictionary = ctx.grid.rooms.get(ctx.grid.room_at(ear),{})
	var zone: String = area.get("zone",area.get("theme","resort"))
	if zone != _zone:
		_zone = zone
		stop(_ambience,true)
		_ambience = loop("amb_"+zone if _bank.has("amb_"+zone) else "amb_resort")
		_room.room_size = clampf((ctx.grid.ceil_at(ear)-ctx.grid.floor_at(ear))/11.0,0.18,0.96)
		_room.wet = 0.018 if ctx.grid.is_sky(ear) else 0.05 + _room.room_size*0.063
	var box: Variant = ctx.G.get("box")
	var id := str(box.get("at","")) if box is Dictionary and box.get("state") == "idle" else ""
	var item: Dictionary = ctx.grid.items.get(id,{})
	if not item.has("pos") or ear.distance_squared_to(item.pos) > 169.0:
		id = ""
	if id != _box_id or (id != "" and not _active.has(_box_handle)):
		stop(_box_handle,true)
		_box_id = id
		if id != "":
			_box_handle = loop("box_idle",{"pos":item.pos,"vol":0.56})
	if not ctx.ground:
		return
	# Admission follows the listener. Far patches at spawn can become audible later.
	for sid: int in ctx.ground.patches:
		var patch: Dictionary = ctx.ground.patches[sid]
		if ear.distance_squared_to(patch.pos) > 144.0:
			_end_surface(sid)
		elif not _active.has(_surfaces.get(sid,0)):
			_surfaces.erase(sid)
			if _surfaces.size() >= 3:
				continue
			var sound := "surface_" + str(patch.kind)
			if _bank.has(sound):
				var h := loop(sound,{"pos":patch.pos,"vol":0.63})
				if h:
					_surfaces[sid] = h

func _end_surface(id: int) -> void:
	stop(_surfaces.get(id,0),true)
	_surfaces.erase(id)

func _later(delay: float, key: String, opts: Dictionary = {}) -> void:
	if _pending.size() < 48:
		_pending.append({"at":_time+delay,"key":key,"opts":opts})

func _delays() -> void:
	for i in range(_pending.size()-1,-1,-1):
		var q := _pending[i]
		if _time >= q.at:
			play(q.key,q.opts)
			_pending.remove_at(i)

func _boss(e: Dictionary) -> void:
	var a: String = e.get("a","")
	if not BOSS.has(a):
		return
	if a in ["die","stage","shieldoff","slamwall"]:
		for i in range(_pending.size()-1,-1,-1):
			if _pending[i].key.begins_with("rot"):
				_pending.remove_at(i)
	play("rot"+BOSS[a])
	var warn := float(e.get("wait",e.get("t",0.0)))
	var dur := float(e.get("dur",1.0))
	if LAND.has(a):
		var every := 0.88 if a == "sweep" else 1.03
		for i in (ceili(dur/every) if a in ["sweep","pull"] else 1):
			if warn+i*every >= 0.0:
				_later(warn+i*every,"rot"+LAND[a])
	if a in ["pull","charge"]:
		play("rotWarn",{"rate":0.76 if a == "pull" else 0.88})
	if a == "stage":
		_later(0.36,"rotCrack")
		_later(dur*0.42,"rotTear")
		_later(dur-1.4,"rotWind")
		_later(dur-0.44,"rotScream",{"rate":1.13 if e.get("n") == 2 else 0.71})

func _event(e: Dictionary, k: String) -> void:
	var pid := int(e.get("pid",0))
	var mine := pid == ctx.my_id
	var other: PView = ctx.players.get(pid)
	var opts: Dictionary = {}
	if e.get("pos") is Vector3:
		opts.pos = e.pos
	elif other and not mine:
		opts.pos = other.pos
	var what := str(e.get("what",""))
	var a := str(e.get("a",""))
	if ACTIONS.has(k):
		play(ACTIONS[k],opts)
		return
	match k:
		"g":
			var value := int(ctx.me.get("points",0))
			if _balance >= 0 and value > _balance:
				play("points")
			_balance = value
		"phase":
			_pending.clear()
			_kills.clear()
			_attacks.clear()
			if not ctx.playing():
				for v: Voice in _spatial:
					if v.looping:
						stop(v.handle,true)
				stop(_ambience,true)
				_surfaces.clear()
				for h: int in _held.values():
					stop(h,true)
				_held.clear()
				_zone = ""
		"round": play("hound_round" if e.get("special") == "hound" else "round")
		"fire":
			if not mine:
				play(str(e.w),{"pos":e.o,"vol":0.54,"rate":1.13 if e.get("pap",false) else 1.0})
		"emote": play("honk" if e.get("e") == "honk" else "dance",opts)
		"wonder":
			if e.get("fx") == "shrink":
				play("squeak",opts)
		"power":
			if _bank.has(e.get("p")):
				play(e.p,opts)
		"slam":
			play("windup",opts)
			_later(float(e.get("wait",e.get("dur",e.get("t",0)))),"slam",opts)
		"spit": play("spit",{"pos":e.get("from")})
		"dmg":
			if mine:
				play("hurt")
		"landed":
			if e.get("speed",0) > 5.0:
				play("land")
		"board","door":
			var dest: Dictionary = (ctx.grid.windows if k == "board" else ctx.grid.doors).get(str(e.id),{})
			play("door" if k == "door" else ("board" if e.get("by",0) else "break"),{"pos":dest.get("pos")})
		"buy":
			if mine:
				play("perk_"+what if _bank.has("perk_"+what) else "buy")
		"box":
			var state: String = e.get("state","")
			var item: Dictionary = ctx.grid.items.get(str(e.get("at","")),{})
			if state in ["roll","ready","moving","move","moved"]:
				play("box_"+state if state in ["roll","ready"] else "box_leave",{"pos":item.get("pos")})
		"dummy":
			var z: ZView = ctx.zombies.get(e.get("id"))
			if z and a == "say":
				play("dummy",{"pos":z.pos})
		"powerup":
			var cue := "powerup_"+str(e.get("kind",""))
			play(cue if _bank.has(cue) else "powerup")
		"llama": play("llamaSpawn" if a == "spawn" else a,opts)
		"zspawn":
			if e.z.state == E.ZS.SPAWN and e.z.pos.distance_squared_to(_position()) < 144:
				play("spawn",{"pos":e.z.pos})
		"zgone": _attacks.erase(e.z.id)
		"zdie":
			_attacks.erase(int(e.get("id",-1)))
			play("iceCrack" if e.get("ice",false) else ("squeak" if e.get("how") == "stomp" else "death"),opts)
			if e.get("ty") == "llama":
				play("llamaDeath")
			if e.get("by") == ctx.my_id:
				play("kill")
				_kills.append(_time)
				if _kills.size() > 5:
					_kills.pop_front()
				if _kills.size() == 5 and _time - _kills.front() <= 4 and _time >= _horn:
					play("monster")
					_horn = _time + 9.0
		"duck":
			play("break")
		"tp","blip":
			if mine and k == "blip" and ctx.get("abilities"): # heard at the key press
				return
			play("blip",{"pos":e.get("from")})
			_later(0.11,"blip_land",{"pos":e.get("to",e.get("pos"))})
		"boss": _boss(e)
		"react": play("react_"+str(e.kind),opts)
		"cast":
			if e.get("school") == "blip":
				_event(e,"blip")
				return
			if e.has("age") and e.get("spell") == "chain_lightning":
				return # mid-stream: the school resumes the loop without a new strike
			if mine and ctx.get("abilities") and not e.get("free",false): # my own casts sound at the key press
				return
			var key := str(e.get("spell",""))
			var phase := str(e.get("stage",{"press":"cast","hold":"loop","release":"end"}.get(a,"cast")))
			if phase == "end" or phase == "cast" or phase == "impact":
				stop(_held.get(pid,0),true)
				_held.erase(pid)
			if phase == "loop":
				if not _active.has(_held.get(pid,0)):
					_held[pid] = loop(key+"_loop",opts)
			else:
				play(key+"_"+phase,opts)
		"surf":
			if a == "end":
				for id: Variant in e.ids:
					_end_surface(int(id))
			elif a == "morph":
				_end_surface(int(e.id))
			elif a == "list":
				for id: int in _surfaces:
					stop(_surfaces[id],true)
				_surfaces.clear()
		"glow": play("glow_"+str(e.get("rarity","mild")).to_lower())
		"case":
			var from: Dictionary = ctx.grid.items.get(str(e.get("at","")),{}) if ctx.grid else {}
			if not from.is_empty():
				play("crateOpen",{"pos":from.pos})
			elif mine:
				play("crateOpen")
		"unbox":
			if mine:
				play("crate_"+(E.TIERS[int(e.item[2])] if e.item[0] == "gun" else "bananas"))
		"case_got":
			if mine and not e.how in ["left", "no"]: # the points for those have their own sound
				play("equip")
		"card":
			var cue := "card"+str(e.c).capitalize()
			if _bank.has(cue):
				play(cue,opts)
		"ice": play("ice" if a == "start" else "iceCrack",opts)
		"gum": play({"p":"gumPunch","g":"gumSnap","b":"gumBoing","r":"gumWind"}.get(a,"gumStretch"),opts)
		"chat": play("grunt",opts)
