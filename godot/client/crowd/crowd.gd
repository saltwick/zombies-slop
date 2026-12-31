extends Node3D
## Shader-skinned batches. A ZView owns its animation cursor until the next spawn.
const SKIP := ["boss","heart","llama"]
const CLIPS := ["idle","walk","run","attack","hit","death","climb","stun","flat","fall","think","trip","wave","walk2","run2","attack2","death2","burn_run","spit","vault"]
enum {IDLE,WALK,RUN,ATTACK,HIT,DEATH,CLIMB,STUN,FLAT,FALL,THINK,TRIP,WAVE,WALK2,RUN2,ATTACK2,DEATH2,BURN_RUN,SPIT,VAULT}
const CAP := 320
const MAX_DEAD := 24
const Z := preload("res://client/entities/zview.gd")
const FROZEN := 4
const ICED := 1 << 11             # frozen solid by magic: looks and stands like FROZEN
const MARKED := 32
const FLAT_BIT := 64
const TINY := 128
const TRIPPED := 1024
const VIOLET := Snapshot.VIOLET
const TRIP_SECS := 2.5              # data/statuses.json: how long they lie there
const MARK_MAX := 0.09
const MARK_HIGH := 0.51             # m, the mesh of _bang() with its outline
const WARN_FAR := 196.0            # m squared: the mark over a head that is about to hit

const Batch := preload("res://client/crowd/batch.gd")

const Model := preload("res://client/crowd/model.gd")
const Fallers := preload("res://client/crowd/fallers.gd")

class Pose:
	var model: Model
	var clip := IDLE
	var yaw: float
	var frame: float
	var previous: float
	var blend := 0.0
	var phase := 0.0
	var flash := 0.0
	var last: Vector3
	var stamp := 0.0
	var lod := 0
	var dead := false
	var hp := 100
	var hit := 0.0
	var was := 0                    # state of the last sample
	var flashed := -9.0

	## The white blink of a hit, at most three a second: rapid fire may not turn anybody into a strobe light.
	func blink(now: float) -> void:
		if now - flashed > 0.34 or now < flashed:
			flashed = now
			flash = 1.0

class Corpse:
	var model: Model
	var t: float
	var p: Vector3
	var dir: Vector3
	var yaw: float
	var scale: float
	var style: int
	var frame: float
	var life: float
	var flat: bool
	var clip: int
	var fling: float = 0.0          # punched by a pool noodle: how silly the flight gets, 0 = not at all

var ctx: RefCounted
var _models: Dictionary[String,Model] = {}
var _batches: Array[Batch] = []
var _halo: Batch
var _warn: Batch
var _dead: Array[Corpse] = []
var _next := 0
var _killed: Z
var _bias := 1.0
var visible_count := 0
var cpu_usec := 0
var debug_lod := -1
var update_hz := 48.0
var _age := 0.0
var _clock := 0.0
var _period := 0.004
var _slice := 0
var _tubes := false # this map has water slides
var _steps := 1
var _writing := 0
var _refresh := true
var _materials: Array[ShaderMaterial] = []
var _fallers: Fallers
var _left: Dictionary[int,Z] = {}  # just taken off the map: the word that it fell may come a moment later

func setup(context: RefCounted) -> void:
	ctx = context
	_tubes = ctx.grid != null and not ctx.grid.slides.is_empty()
	ctx.crowd = self
	var overlay := preload("res://client/crowd/perf_overlay.gd").new()
	add_child(overlay)
	overlay.setup(ctx)
	# EntitySync emits zkilled just before removing the view during zdie.
	ctx.on("welcome",func(_e: Dictionary) -> void:
		_left.clear()
		_fallers.clear()
		for c: Corpse in _dead:
			c.life = 0.0
		_refresh = true)
	ctx.on("zkilled",func(m: Dictionary) -> void: _killed = m.z)
	ctx.on("zdie",_die)
	ctx.on("zhit",_hit)
	ctx.on("fall",_fall)
	ctx.on("zgone",func(m: Dictionary) -> void: _left[m.z.id] = m.z)
	ctx.on("surf",func(e: Dictionary) -> void:
		if e.get("a") == "end":
			for id: Variant in e.get("ids",[]):
				_fallers.close(int(id)))
	var map: String = ctx.G.get("map","") if "G" in ctx else Args.text("map")
	var people: String = Data.map(map).get("cast","resort") if map else "resort"
	for kind: String in E.ZTYPES:
		if kind not in SKIP:
			var model := Model.new(self,kind,CLIPS,CAP,people)
			model.batches[0].shadow_mesh(self, model.batches[1])
			_models[kind] = model
			_materials.append_array(model.materials)
			_batches.append_array(model.batches)
	_fallers = Fallers.new(self,_models.values())
	_materials.append_array(_fallers.materials)
	for i in MAX_DEAD:
		_dead.append(Corpse.new())
	var ring := TorusMesh.new()
	ring.inner_radius = 0.235
	ring.outer_radius = 0.28
	ring.rings = 18
	ring.ring_segments = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(2.1,1.45,0.13)
	ring.material = mat
	_halo = Batch.new(self,ring,CAP)
	_batches.append(_halo)
	_warn = Batch.new(self,_bang(),48)
	_batches.append(_warn)
	if ctx.get("world") and ctx.world.has_method("bind_light"):
		for material: ShaderMaterial in _materials:
			material.set_shader_parameter("lit",true)
			ctx.world.bind_light(material)
	_settings("")
	Settings.changed.connect(_settings)

## The exclamation mark over a head that is about to hit: the arms alone get lost behind the next zombie.
func _bang() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for grow: float in [0.035,0.0]: # dark outline first, the mark a little in front of it
		var z := 0.0 if grow > 0.0 else 0.02
		tool.set_uv(Vector2.ZERO if grow > 0.0 else Vector2.ONE) # colours are taken: the batch keeps velocities there
		var top := [Vector3(-0.075-grow,0.46+grow,z),Vector3(0.095+grow,0.42+grow,z),Vector3(0.035+grow,0.13-grow,z),Vector3(-0.035-grow,0.13-grow,z)]
		var dot := [Vector3(-0.05-grow,0.085+grow,z),Vector3(0.05+grow,0.085+grow,z),Vector3(0.045+grow,-0.01-grow,z),Vector3(-0.045-grow,-0.01-grow,z)]
		for quad: Array in [top,dot]:
			for i: int in [0,1,2,0,2,3]:
				tool.add_vertex(quad[i])
	var mesh := tool.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://client/crowd/bang.gdshader")
	mesh.surface_set_material(0,mat)
	return mesh

func _settings(_key: String) -> void:
	_bias = float(Settings.value("crowd_lod_bias"))
	if _key == "" or _key == "quality":
		update_hz = 36.0 if Settings.value("quality") in ["low", "medium"] else 48.0
	for model: Model in _models.values():
		var cast: bool = Settings.value("crowd_shadows") and Settings.value("shadows") != "off"
		var full: bool = Settings.value("quality") == "ultra"
		model.batches[0].shadow.visible = cast and not full
		model.batches[0].node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast and full else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter("flashes",Settings.value("flashes"))

func _spawn(z: Z) -> Pose:
	if z.type in SKIP:
		return null
	var pose := Pose.new()
	pose.model = _models.get(z.type,_models.walker)
	pose.yaw = z.yaw
	pose.phase = (z.seed*0.618033989 + z.id*0.37)
	pose.phase -= floorf(pose.phase)
	pose.last = z.pos
	pose.hp = z.hp
	pose.frame = pose.model.clips[IDLE].x
	z.view = pose
	return pose

func _process(dt: float) -> void:
	if not ctx or not ctx.camera:
		return
	var start := Time.get_ticks_usec()
	# Stage one slice per frame, publishing once all IDs are represented.
	# Each instance carries its own sample time for continuous GPU motion.
	_clock += dt
	_age += dt
	_period = lerpf(_period,minf(dt,0.025),0.06)
	if _refresh:
		_refresh = false
		_steps = 1
		_slice = 0
		for batch: Batch in _batches:
			batch.count = 0
	elif _slice == 0:
		_steps = clampi(roundi(1.0 / (_period*update_hz)),1,8)
	if _slice == 0:
		_writing = 0
	_draw_feed()
	_slice += 1
	if _slice >= _steps:
		_slice = 0
		visible_count = _writing
		_corpses(_age)
		_age = 0.0
		for batch: Batch in _batches:
			batch.flush()
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter("clock",fmod(_clock,2.0))
	_fallers.run(minf(dt,0.05),ctx.camera.global_position)
	if _left.size() > 40:
		_left.clear()
	cpu_usec = Time.get_ticks_usec()-start

func _draw_feed() -> void:
	var camera: Camera3D = ctx.camera
	var eye := camera.global_position
	var view := camera.global_basis.transposed()
	var proj := camera.get_camera_projection()
	var x_limit := 1.0 / proj.x.x
	var y_limit := 1.0 / proj.y.y
	var tick := fmod(_clock,2.0)*0.5
	var inv_bias := 1.0 / (_bias*_bias)
	var stamp: float = ctx.time
	var zombies: Dictionary = ctx.zombies
	for id: int in zombies:
		if id%_steps != _slice:
			continue
		var z: Z = zombies[id]
		var s: Pose = z.view
		if s == null:
			s = _spawn(z)
			if not s:
				continue
		if s.dead:
			continue
		var dt := clampf(_clock-s.stamp,0.001,0.1)
		s.stamp = _clock
		var p := z.pos
		var delta := p-eye
		var d := delta.length_squared()*inv_bias
		var local := view*delta
		# Cull individual instances before building each camera-relative LOD batch.
		# Include an extra apron for near offscreen shadow casters.
		var pad := 4.0 if d < 121.0 else 2.7
		if local.z > pad or absf(local.x) > pad-local.z*x_limit or absf(local.y) > pad+1.5-local.z*y_limit:
			s.last = p
			s.yaw = z.yaw
			continue
		_writing += 1
		var state := z.state
		var bits := z.status
		var scale := z.scale
		if state == E.ZS.FROZEN or state == E.ZS.TINY_FROZEN or bits & ICED:
			bits |= FROZEN
		if (bits & TINY or state == E.ZS.TINY or state == E.ZS.TINY_FROZEN) and scale > 0.5:
			scale *= 0.28
		if z.hp < s.hp:
			s.blink(stamp)
		s.hp = z.hp
		var velocity := Vector3.ZERO
		var rate := 0.0
		var tube: SlidePath = SlidePath.of(ctx.grid,p,0.3) if state == E.ZS.CLIMB and _tubes else null
		if not bits & FROZEN:
			velocity = (p-s.last)/maxf(dt,0.001)
			if velocity.length_squared() > 400.0:
				velocity = Vector3.ZERO
			s.yaw = lerp_angle(s.yaw,z.yaw,1.0-exp(-dt*14.0))
			var speed := z.speed
			if speed <= 0.0:
				speed = Vector2(velocity.x,velocity.z).length()
			var clip := IDLE
			if bits & TRIPPED:
				clip = TRIP
			elif state == E.ZS.ATTACK or state == E.ZS.WINDOW:
				clip = SPIT if z.type == "spitter" else (ATTACK2 if z.seed & 2 else ATTACK)
			elif state == E.ZS.CLIMB:
				clip = _way_up(s,velocity) if tube == null else (FALL if velocity.y < -0.3 or (s.clip == FALL and velocity.y < 0.15) else CLIMB)
			elif state == E.ZS.STUN:
				clip = STUN
			elif bits & FLAT_BIT:
				clip = FLAT
			elif z.act > 0 and z.type == "dummy":
				clip = THINK+z.act-1 if z.act <= 3 else (ATTACK if z.act == 5 else IDLE)
			elif s.hit > 0.0:
				clip = HIT
			elif speed > 0.12:
				if speed > 3.2:
					clip = BURN_RUN if bits & 1 else (RUN2 if z.seed & 1 else RUN)
				else:
					clip = WALK2 if z.seed & 1 else WALK
			var moving := clip == WALK or clip == RUN or clip == WALK2 or clip == RUN2 or clip == BURN_RUN
			if clip != s.clip:
				s.previous = s.frame
				s.blend = 1.0
				if not moving:
					s.phase = 0.0
				s.clip = clip
			var info := s.model.clips[clip]
			var once := ((clip == ATTACK or clip == ATTACK2 or clip == SPIT) and state != E.ZS.WINDOW) or clip == VAULT or clip == HIT or clip == TRIP or clip == THINK or clip == WAVE
			if moving:
				rate = speed / maxf(info.w*scale,0.05)
			elif clip == CLIMB:
				rate = clampf((velocity.length() if tube else velocity.y)/maxf(info.w*scale,0.05),0.4,3.0)
			elif clip == TRIP:
				rate = 1.0/TRIP_SECS
			elif state == E.ZS.ATTACK and clip != IDLE and s.phase < s.model.contact(clip):
				# The blow of the clip lands when the blow of the sim does.
				rate = s.model.contact(clip)/s.model.windup(clip)
				if d < WARN_FAR:
					var near := s.phase/s.model.contact(clip)
					var top := p+Vector3.UP*(z.height*scale*0.96+0.04)
					var size := _mark_size(top.distance_to(eye),y_limit)
					if size > 0.02:
						_warn.put(top,atan2(-delta.x,-delta.z),minf(size,(0.75+0.55*near)*minf(1.0,near*6.0)),0,0,0,0)
			else:
				rate = 1.0/info.z
			s.phase += dt*rate
			s.phase = minf(1.0,s.phase) if once else s.phase-floorf(s.phase)
			s.frame = info.x+s.phase*info.y
			s.blend = maxf(0.0,s.blend-dt*7.5)
			# The previous-pose slot doubles as clip bounds when not blending.
			if not once and s.blend == 0.0:
				s.previous = -(info.x*2048.0+info.y)
			elif s.phase+rate*0.06 >= 1.0:
				rate = 0.0
			rate *= info.y
		s.was = state
		s.last = p
		s.hit = maxf(0.0,s.hit-dt)
		if state == E.ZS.SPAWN:
			p.y -= z.height*pow(maxf(0.0,1.0-(stamp-z.born)/s.model.rise),1.5)
		if bits & MARKED:
			_halo.put(p+Vector3.UP*(z.height*scale+0.18),0,scale,0,0,0,0)
		if d < (121.0 if s.lod == 0 else 90.25):
			s.lod = 0
		elif d < (576.0 if s.lod < 2 else 484.0):
			s.lod = 1
		else:
			s.lod = 2
		var batch := s.model.batches[s.lod if debug_lod < 0 else debug_lod]
		var action := int(s.blend*255.0)+(int(s.flash*255.0)<<8)
		# Living bodies can use the corpse fade byte for creeping frost.
		if z.cold > 0.0 and not bits & FROZEN:
			action = -(action + (roundi(z.cold*255.0)<<16))
		batch.put(p,s.yaw,scale,s.frame,s.previous,action,bits+((z.seed&255)<<16),velocity,roundf(rate*8.0)+tick)
		if tube:
			SlidePose.zombie(tube,batch,p,z.height*scale,scale,z.seed,s.clip == FALL)
		s.flash = maxf(0.0,s.flash-dt*10.0)

## How big the mark over a head may be: never more than MARK_MAX of the picture's height, and gone when the face itself fills the view.
static func _mark_size(d: float,half_view: float) -> float:
	return MARK_MAX*2.0*d*half_view/MARK_HIGH*smoothstep(1.0,2.5,d)

## Ladder and ledge, through a window or over a rail, or simply down. Decided from how the body moves.
func _way_up(s: Pose, v: Vector3) -> int:
	if s.was != E.ZS.WINDOW and v.y > 0.4 and v.x*v.x+v.z*v.z < 0.12*v.y*v.y:
		return CLIMB # straight up: rungs or a ledge
	if s.was == E.ZS.WINDOW or (s.clip == VAULT and s.phase < 1.0):
		return VAULT
	if v.y < -1.6:
		return FALL
	if v.y > 0.4 and v.y*v.y > v.x*v.x+v.z*v.z:
		return CLIMB
	return s.clip if s.clip == CLIMB or s.clip == FALL else VAULT

## Into a Pocket Hole: the body leaves the crowd and drops through the opening.
func _fall(e: Dictionary) -> void:
	if e.get("stuck",false): # only a leg
		return
	var id := int(e.get("id",0))
	var z: Z = ctx.zombies.get(id,_left.get(id))
	_left.erase(id)
	if z == null or z.type in SKIP:
		return
	var s: Pose = z.view if z.view else _spawn(z)
	if s == null or s.dead:
		return
	s.dead = true # what comes out again is a new view
	_refresh = true
	var tiny: bool = z.status & TINY and z.scale > 0.5
	_fallers.add(s.model,z.pos,s.yaw,z.scale*(0.28 if tiny else 1.0),z.seed,z.status & (1|2|4|8|16|VIOLET),e["pos"],float(e.get("r",1.6)),int(e.get("surf",0)))

func _hit(e: Dictionary) -> void:
	# Let a large feed finish its current pose update. Restarting it on
	# every pellet puts an entire crowd on the impact frame.
	if ctx.zombies.size() < 64:
		_refresh = true
	var z: Z = ctx.zombies.get(int(e.id))
	if z and z.view:
		var s: Pose = z.view
		s.blink(ctx.time)
		if s.model.clips[HIT] != s.model.clips[IDLE]:
			s.hit = 0.18

func _die(e: Dictionary) -> void:
	if ctx.zombies.size() < 64:
		_refresh = true
	var z: Z = ctx.zombies.get(int(e.id))
	if _killed and _killed.id == int(e.id):
		z = _killed
	_killed = null
	var kind: Variant = e.get("ty","walker")
	if not kind is String:
		kind = E.ZTYPES[int(kind)]
	if z:
		kind = z.type
	if kind in SKIP:
		return
	var s: Pose = z.view if z else null
	if s:
		if s.dead:
			return
		s.dead = true
	var p: Vector3 = e.get("pos",z.pos if z else Vector3.ZERO)
	var bits := int(e.get("bits", z.status if z else 0))
	var how: String = e.get("how","")
	var at := p+Vector3.UP*(z.height*0.54 if z else 1.0)
	if bits & (FROZEN | ICED) or e.get("ice",false) or how in ["ice","shatter"]:
		if ctx.fx:
			ctx.fx.burst(at,Color("82eaff"),22)
		return
	if how in ["boom","nuke","gib","explosive"]:
		if ctx.fx:
			ctx.fx.gib(at,14,1.45)
			_spill(p, 1.0)
		return
	var c := _dead[_next]
	_next = (_next+1)%MAX_DEAD
	c.model = _models.get(kind,_models.walker)
	c.t = 0
	c.clip = DEATH2 if z and (z.seed & 1) else DEATH
	c.p = p
	c.yaw = s.yaw if s else 0.0
	c.scale = z.scale if z else (0.3 if bits & TINY else 1.0)
	c.dir = e.get("dir",Vector3.ZERO)
	c.dir.y = 0.0
	if c.dir.is_zero_approx():
		c.dir = Vector3(-sin(c.yaw),0,-cos(c.yaw))
	c.dir = c.dir.normalized()*(2.2 if how == "gust" else 0.55)
	c.fling = float(e.get("gum",0.0))
	if c.fling > 0.0:
		c.dir = c.dir.normalized()*(2.2+2.4*c.fling)
	c.frame = s.frame if s else c.model.clips[IDLE].x
	c.flat = how in ["crush","flatten","anvil"] or bits & FLAT_BIT
	var burn: bool = bits & 1 or how in ["burn","fire","flame"]
	var violet: bool = how == "flame" or bits & VIOLET
	c.life = 0.85 if burn else (1.1 if c.flat else 3.1)
	c.style = ((z.seed&255)<<16 if z else 0) + (1 if burn else 0) + (VIOLET if violet else 0)
	if ctx.fx:
		if not c.flat:
			_spill(p+c.dir*0.6, c.scale)
		if burn:
			ctx.fx.sparks(at,Color("ce74ff") if violet else Color("ff8b25"))
		elif c.flat:
			ctx.fx.ring(p,1.1,Color("cc85ff"))
		else:
			ctx.fx.blood(at,c.dir,15)

# One puddle and two drops from the existing mark pool. Keep the clean option clean.
func _spill(p: Vector3, size: float) -> void:
	if Settings.value("confetti"):
		return
	ctx.fx.decal(p, Color("75a931"), 0.94 * size, 8.0)
	var side := Vector3(cos(p.x), 0, sin(p.x)) * size
	ctx.fx.decal(p + side * 0.54, Color("98c636"), 0.28 * size, 6.0)
	ctx.fx.decal(p - side * 0.66, Color("98c636"), 0.16 * size, 5.0)

func _corpses(dt: float) -> void:
	for c in _dead:
		if c.life <= c.t:
			continue
		c.t += dt
		var death := c.model.clips[c.clip]
		var t := minf(c.t*1.35/death.z,1.0)
		var p := c.p+c.dir*(1.0-exp(-5.0*c.t))
		p.y += maxf(0.0,1.4*c.t-7.5*c.t*c.t)
		if c.fling > 0.0: # a slow arc over the furniture
			p = c.p+c.dir*minf(1.0,c.t/0.95)
			p.y += maxf(0.0,(3.2+1.7*c.fling)*c.t*(1.0-c.t/0.95))
		var fade := clampf((c.t-c.life+0.65)/0.65,0.0,1.0)
		var batch := c.model.batches[1]
		var i := batch.count*20
		if i >= batch.data.size():
			continue
		var blend := maxi(0,int(255.0-c.t*2100.0))
		batch.put(p,c.yaw,c.scale,death.x+death.y*t,c.frame,blend+(int(fade*255.0)<<16),c.style)
		if c.flat:
			batch.data[i+5] *= maxf(0.035,1.0-c.t*8.0)
		elif t < 1.0 or (c.fling > 0.0 and c.t < 0.95):
			# Keep the clip's final contact pose. Strong impulses add a full spin.
			var turn := TAU*t if c.dir.length_squared() > 1.0 else 0.45*sin(t*PI)
			if c.fling > 0.0:
				turn = TAU*roundf(1.0+c.fling)*minf(1.0,c.t/0.95)
			var spin := Basis(Vector3.UP.cross(c.dir).normalized(),turn)
			var pivot := Vector3.UP*c.scale*0.9
			var origin := p+pivot-spin*pivot
			var basis := spin*Basis(Vector3.UP,c.yaw).scaled(Vector3.ONE*c.scale)
			for row in 3:
				batch.data[i+row*4] = basis.x[row]
				batch.data[i+row*4+1] = basis.y[row]
				batch.data[i+row*4+2] = basis.z[row]
				batch.data[i+row*4+3] = origin[row]
