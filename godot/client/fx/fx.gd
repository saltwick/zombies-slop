extends Node3D
## Fixed-size GPU pools. A full pool replaces its oldest entry, never the
## telegraphs in other pools. Positions are in world space.
const SHADER := preload("res://assets/shaders/crowd_fx.gdshader")
const CANDY := [Color("ff437c"),Color("9efd47"),Color("51e0ff"),Color("ffbc36"),Color("b260ff")]
const PINK := Color("ff4689")
const LIME := Color("9eda38")
const GOLD := Color("ffce65")
const BLUE := Color("64efff")
const FIRE := Color("ff802a")
const SMOKE := Color("4e4563")
enum {GOO,PAPER,MARK,MIST}
const LIMITS := [640,420,160,96]
const SHAPES := [0,1,4,5] # what crowd_fx.gdshader calls them
const WORDS := 16
const Bolts := preload("res://client/fx/bolts.gd")
const Blasts := preload("res://client/fx/blasts.gd")
const Moments := preload("res://client/fx/moments.gd")
const SOOT := Color("665c82")
const RUBBLE := Color("4a4058")
const VOLT := Color("ffd23f")
## Colour of what goes off, as in the browser game. Everything else is fire.
const BOOMS := {"raygun": Color("4dff3a"), "voidstaff": Color("a155ff"), "goose": Color("ffe9b8"), "yeet": Color("2fe6dc"), "crossbow": Color("38dcff")}

class Pool:
	var mesh: MultiMesh
	var material: ShaderMaterial
	var cursor := 0
	var used := 0
	var until := 0.0

	func _init(parent: Node, shape: int, geo: Mesh) -> void:
		material = ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("shape",SHAPES[shape])
		var node := MultiMeshInstance3D.new()
		mesh = MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.use_custom_data = true
		mesh.mesh = geo
		mesh.instance_count = LIMITS[shape]
		mesh.visible_instance_count = 0
		mesh.custom_aabb = AABB(Vector3.ONE*-512,Vector3.ONE*1024)
		node.material_override = material
		node.multimesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)

	func emit(now: float,p: Vector3,basis: Basis,v: Vector3,c: Color,life: float) -> void:
		until = maxf(until,now+life)
		c = c.srgb_to_linear()
		c.a = life
		mesh.set_instance_transform(cursor,Transform3D(basis,p))
		mesh.set_instance_color(cursor,c)
		mesh.set_instance_custom_data(cursor,Color(v.x,v.y,v.z,now))
		cursor = (cursor+1)%mesh.instance_count
		if used < mesh.instance_count:
			used += 1
			mesh.visible_instance_count = used

	func advance(now: float) -> void:
		if used == 0:
			return
		if now >= until:
			cursor = 0
			used = 0
			mesh.visible_instance_count = 0
		else:
			material.set_shader_parameter("clock",now)

var ctx: RefCounted
var _pools: Array[Pool] = []
var _labels: Array[Label3D] = []
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _word := 0
var _now := 0.0
var _budget := 1.0
var _span := 1.0
var _confetti := false
var _flashes := 1.0
var bolts := Bolts.new()
var blasts := Blasts.new()
var _last_boom := -10.0
var _blast_pos := Vector3.ZERO
var _rng := RandomNumberGenerator.new()

func setup(context: RefCounted) -> void:
	ctx = context
	ctx.fx = self
	var ball := SphereMesh.new()
	ball.radial_segments = 7
	ball.rings = 3
	var puff := SphereMesh.new() # smoke is large and slow, its corners would show
	puff.radial_segments = 14
	puff.rings = 7
	var box := BoxMesh.new()
	var disk := CylinderMesh.new()
	disk.radial_segments = 9
	disk.height = 0.006
	for geo: Mesh in [ball,box,disk,puff]:
		_pools.append(Pool.new(self,_pools.size(),geo))
	_age.resize(WORDS)
	_life.resize(WORDS)
	for i in WORDS:
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 82
		label.outline_size = 22
		label.outline_modulate = Color("190c2a")
		label.pixel_size = 0.005
		label.visible = false
		add_child(label)
		_labels.append(label)
	add_child(blasts)
	blasts.setup()
	add_child(bolts)
	bolts.setup()
	for pool: RefCounted in [blasts.puffs,blasts.chunks]: # smoke and debris stand in the light of the room
		if ctx.world and ctx.world.has_method("bind_light"):
			ctx.world.bind_light(pool.material)
	_settings("")
	Settings.changed.connect(_settings)
	ctx.on("boom",_boom)
	var moments := Moments.new()
	add_child(moments)
	moments.setup(ctx,self)

func _settings(_key: String) -> void:
	_budget = Settings.fx_quality
	_span = lerpf(0.58,1.0,minf(_budget,1.0))
	_confetti = Settings.value("confetti")
	_flashes = Settings.value("flashes")
	for pool: Pool in _pools:
		pool.material.set_shader_parameter("flashes",_flashes)
	for pool: RefCounted in [bolts.pool,bolts.lines]:
		pool.material.set_shader_parameter("flashes",_flashes)
	blasts.settle(_flashes)

func _process(dt: float) -> void:
	_now += dt
	if ctx.player is Player:
		var rig: CameraRig = ctx.player.rig
		rig.trauma = minf(rig.trauma, blasts.shake_limit(_now))
	for pool: Pool in _pools:
		pool.advance(_now)
	bolts.pool.advance(_now)
	bolts.lines.advance(_now)
	blasts.advance(_now,dt)
	for i in WORDS:
		if _age[i] >= _life[i]:
			continue
		var label := _labels[i]
		_age[i] += dt
		var u := _age[i]/_life[i]
		label.visible = u < 1.0
		label.position.y += dt*(1.2-u)
		label.scale = Vector3.ONE*maxf(0.001,minf(1.0+sin(u*16.0)*0.08,minf(u*12.0,4.0-u*4.0)))

func exposure(source: StringName = &"") -> float:
	return blasts.exposure(_now, source)

func _light(p: Vector3,c: Color,power: float,reach: float = 14.0,secs: float = 0.35) -> void:
	blasts.light(_now,p,c,power,reach,secs)

## Floor under a point, for what lies on it or bounces off it.
func _ground(p: Vector3) -> float:
	return ctx.grid.floor_at(p+Vector3.UP*0.5) if ctx and ctx.get("grid") else 0.0

func _random() -> Vector3:
	return Vector3(_rng.randf_range(-1,1),_rng.randf_range(-0.25,1),_rng.randf_range(-1,1))

func _count(n: int) -> int:
	return clampi(roundi(n*_budget),0,80)

func tracer(a: Vector3,b: Vector3,c: Color = GOLD,life: float = 0.09) -> void:
	bolts.line(_now,a,b,c,0.017,life)

## Behind something that flies: a ribbon of light, wider than a tracer.
func trail(a: Vector3,b: Vector3,c: Color = GOLD,width: float = 0.05,life: float = 0.22) -> void:
	bolts.line(_now,a,b,c,width,life)

func beam(a: Vector3,b: Vector3,c: Color = BLUE,life: float = 0.3,width: float = 0.115) -> void:
	bolts.line(_now,a,b,c,width*0.42,life*1.2)

## Light out of the floor: somebody came, left, got up again.
func pillar(p: Vector3,c: Color = BLUE,r: float = 1.0,high: float = 7.0,life: float = 0.7) -> void:
	bolts.line(_now,p,p+Vector3.UP*high,c,0.2*r,life)
	blasts.flash(_now,p+Vector3.UP*1.0,2.6*r,c,0.45,false)
	blasts.wave(_now,p+Vector3.UP*0.05,2.4*r,c,0.55,0.25*r)
	blasts.wave(_now,p+Vector3.UP*0.05,1.5*r,c.lightened(0.4),0.5,0.5*r,0.08)
	_light(p+Vector3.UP*1.5,c,5.0,11.0,0.5)
	for i in _count(12): # sparks climb with it
		var a := _rng.randf()*TAU
		blasts.streak(_now,p+Vector3(cos(a),0.1,sin(a))*r*_rng.randf_range(0.3,0.9),Vector3.UP*_rng.randf_range(3.0,7.0),0.03,0.09,c,_rng.randf_range(0.4,0.8)*_span,p.y,2.0,_rng.randf()*0.2)

func muzzle(p: Vector3,c: Color = GOLD) -> void:
	blasts.flash(_now,p,0.42,c,0.06,true)
	blasts.flash(_now,p,0.9,c,0.12,false)
	_light(p,c,2.4,8.0,0.12)
	sparks(p,c,3)

func blood(p: Vector3,dir: Vector3 = Vector3.ZERO,n: int = 8) -> void:
	if _confetti:
		confetti(p,n)
		return
	for i in _count(n):
		var v := dir*_rng.randf_range(0.8,3.0)+_random()*1.8
		var b := Basis.from_scale(Vector3.ONE*_rng.randf_range(0.045,0.135))
		_pools[GOO].emit(_now,p,b,v,LIME if i%3 else PINK,_rng.randf_range(0.35,0.6)*_span)

func gib(p: Vector3,n: int = 8,power: float = 1.0) -> void:
	if _confetti:
		confetti(p,n*2)
		return
	blood(p,Vector3.UP,n)
	for i in _count(n):
		var v := (_random()*3.6+Vector3.UP*1.6)*power
		var b := Basis.from_scale(Vector3(0.14,0.22,0.12)*_rng.randf_range(0.5,1.3))
		_pools[PAPER].emit(_now,p,b,v,LIME if i%2 else PINK,1.15*_span)

func burst(p: Vector3,c: Color = BLUE,n: int = 16,speed: float = 4.0,size: float = 0.13) -> void:
	for i in _count(n):
		var v := _random()*speed
		_pools[GOO].emit(_now,p,Basis.from_scale(Vector3.ONE*size),v,c,_rng.randf_range(0.32,0.7)*_span)

func confetti(p: Vector3,n: int = 24,tones: Array = CANDY) -> void:
	for i in _count(n):
		var v := _random()*3.2+Vector3.UP*1.9
		_pools[PAPER].emit(_now,p,Basis.from_scale(Vector3(0.055,0.128,0.015)),v,tones[i%tones.size()],_rng.randf_range(0.8,1.4)*_span)

func sparks(p: Vector3,c: Color = GOLD,n: int = 8) -> void:
	var ground := _ground(p)
	for i in _count(n):
		blasts.streak(_now,p,_random()*_rng.randf_range(2.5,5.0),0.018,0.05,c,_rng.randf_range(0.18,0.42)*_span,ground)

func smoke(p: Vector3,c: Color = SMOKE,n: int = 8,spread: float = 0.5,size: float = 1.0) -> void:
	for i in _count(n):
		var offset := _random()*spread
		var v := offset*0.8+Vector3.UP*_rng.randf_range(0.4,1.0)
		_pools[MIST].emit(_now,p+offset,Basis.from_scale(Vector3.ONE*size),v,c,_rng.randf_range(0.7,1.4)*_span)

func ring(p: Vector3,r: float = 2.0,c: Color = BLUE,life: float = 0.5) -> void:
	blasts.wave(_now,p+Vector3.UP*0.05,r,c,life,minf(r*0.05,0.4))

## An upright hoop that flies off: a push of air, a bang out of a barrel. way: where it goes and how far.
func hoop(p: Vector3,way: Vector3,r: float = 2.0,c: Color = LIME,life: float = 0.5) -> void:
	blasts.hoop(_now,p,way,r,c,life)

## The other way round: rings run in, sparks fall towards the middle.
func implode(p: Vector3,r: float = 3.0,c: Color = PINK,life: float = 0.35,n: int = 14) -> void:
	for i in 3:
		blasts.wave(_now,p+Vector3.UP*(0.5*i-0.4),-r*(1.0-0.16*i),c if i != 1 else c.lightened(0.55),life*(0.85+0.15*i),0.12,0.05*i)
	for i in _count(n):
		var v := _random()
		v.y *= 0.7
		v = v.normalized()*r*_rng.randf_range(0.7,1.1)
		blasts.streak(_now,p+v,-v/life*0.8,0.035,0.09,c,life*_rng.randf_range(0.7,1.0),p.y-3.0,0.0,_rng.randf()*0.12)
	blasts.flash(_now,p,r*0.55,c,0.09,true,life*0.8)
	blasts.flash(_now,p,r*1.3,c,0.3,false,life*0.8)

## One ring that runs inwards over the floor.
func pull(p: Vector3,r: float = 3.0,c: Color = BLUE,life: float = 0.6) -> void:
	blasts.wave(_now,p,-r,c,life,0.05)

func shockwave(p: Vector3,r: float = 4.0,c: Color = BLUE,life: float = 0.5) -> void:
	blasts.wave(_now,p+Vector3.UP*0.05,r,c,life,minf(r*0.12,0.9))
	blasts.wave(_now,p+Vector3.UP*0.05,r*0.72,c.lightened(0.4),life*0.8,r*0.05,0.05)
	_streaks(p+Vector3.UP*0.1,c,10,r*1.3,0.03,p.y)

## One explosion for all of them: a star for two frames, lumps of fire that turn to smoke, a ring, chunks with hot tails, sparks, light, soot.
## r: how far it hurts. power: 1 a grenade, 0.4 a small pop, 1.6 the end of the world. o: {soot = false: leaves nothing, chunks = how many, smoke = colour}
func explosion(p: Vector3,r: float = 4.0,c: Color = FIRE,power: float = 1.0,o: Dictionary = {}) -> void:
	if _now-_last_boom < 0.25 and p.distance_squared_to(_blast_pos) < 1.5:
		return
	exposure(&"blast")
	_last_boom = _now
	_blast_pos = p
	# The fire never swallows the camera: at arm's length it would hide every zombie behind one flat colour.
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(p) if cam else 10.0
	var s := minf(r,maxf(0.5,far*0.62))
	var ground := _ground(p)
	var low := p.y-ground < r*0.8
	var dark: Color = o.get("smoke",SOOT.lerp(c,0.06))
	var lift := Vector3.UP*s*(0.4 if low else 0.0) # the floor must not cut the star in half
	blasts.flash(_now,p+lift,s*1.7,c,0.085,true,0.0,ground)
	blasts.flash(_now,p+lift,s*2.5,c,0.34,false,0.0,ground)
	_light(p+Vector3.UP*0.8,c,9.0*power,clampf(r*3.4,7.0,18.0),0.42)
	blasts.puff(_now,p,Vector3.UP*s*0.7,s*0.38,1.25,c,dark,0.42,0.75*_span,0.9)
	var n := clampi(roundi((6.0+4.0*power)*(0.35+0.65*_budget)),4,14)
	for i in n: # a wreath of lumps, fast at first, then it hangs
		var a := (i+_rng.randf()*0.6)*TAU/n
		var v := Vector3(cos(a),_rng.randf_range(0.15,1.0),sin(a))*s*_rng.randf_range(2.0,3.4)
		blasts.puff(_now,p+v*0.03,v,s*_rng.randf_range(0.15,0.27),1.5,c,dark,_rng.randf_range(0.2,0.44),_rng.randf_range(0.6,0.95)*_span,1.1)
	for i in _count(3):
		blasts.puff(_now,p+_random()*s*0.2,Vector3.UP*s*_rng.randf_range(1.6,3.0),s*0.2,2.1,c,dark,0.16,_rng.randf_range(0.8,1.15)*_span,1.5,0.05)
	_streaks(p,c,roundi(20*minf(power,1.5)),r*3.3,0.05+r*0.012,ground)
	for i in _count(roundi(float(o.get("chunks",7*minf(power,1.6))) * lerpf(0.35, 1.0, exposure()))):
		var v := (_random()*Vector3(1,0.4,1)+Vector3.UP*1.1)*r*_rng.randf_range(1.2,2.2)
		blasts.chunk(_now,p,v,_rng.randf_range(0.16,0.34)*(0.6+r*0.1),RUBBLE,c,_rng.randf_range(0.9,1.4)*_span,ground)
		blasts.streak(_now,p,v,0.06+r*0.01,0.22,c,0.7,ground,13.0)
	if low:
		blasts.wave(_now,Vector3(p.x,ground+0.06,p.z),r*1.15,c.lerp(Color.WHITE,0.35),0.42,r*0.13)
		if o.get("soot",true):
			blasts.scar(_now,Vector3(p.x,ground,p.z),r*0.55,c,6.0*_span,false)

func _streaks(p: Vector3,c: Color,n: int,speed: float,width: float,ground: float) -> void:
	for i in _count(roundi(n * lerpf(0.24, 1.0, exposure()))):
		var v := (_random()+Vector3.UP*0.25)*speed*_rng.randf_range(0.7,1.3)
		blasts.streak(_now,p,v,width*_rng.randf_range(0.6,1.2),0.085,c,_rng.randf_range(0.35,0.8)*_span,ground)

## A small one that comes with others at the same moment: no light of its own, no soot, so a dozen of them cost little.
func pop(p: Vector3,r: float = 1.6,c: Color = FIRE,power: float = 0.4,smoke_c: Color = SOOT) -> void:
	blasts.flash(_now,p,r*0.9,c,0.08,true,0.0,_ground(p))
	blasts.flash(_now,p,r*1.7,c,0.26,false,0.0,_ground(p))
	for i in clampi(roundi((2.0+4.0*power)*(0.4+0.6*_budget)),2,6):
		var v := _random()*r*_rng.randf_range(1.6,3.0)
		blasts.puff(_now,p+v*0.04,v,r*_rng.randf_range(0.22,0.34),1.5,c,smoke_c,_rng.randf_range(0.16,0.3),_rng.randf_range(0.5,0.8)*_span,1.0)
	_streaks(p,c,roundi(8.0*power+3.0),r*3.0,0.03+r*0.008,_ground(p))

## Lumps of nothing but smoke, dust, steam or fluff, with volume. Where smoke() is a veil, this is a body.
func dust(p: Vector3,c: Color = SMOKE,n: int = 5,spread: float = 1.0,size: float = 0.5,life: float = 0.9) -> void:
	for i in _count(n):
		var a := (i+_rng.randf())*TAU/n
		var v := Vector3(cos(a),_rng.randf_range(0.1,0.7),sin(a))*spread*_rng.randf_range(2.0,4.0)
		blasts.puff(_now,p,v,size*_rng.randf_range(0.6,1.1),1.7,c,c,0.01,life*_rng.randf_range(0.7,1.2)*_span,0.7)

## Bits of what was hit, thrown out of a hole.
func rubble(p: Vector3,r: float = 3.0,c: Color = RUBBLE,n: int = 6) -> void:
	var ground := _ground(p)
	for i in _count(n):
		var v := (_random()*Vector3(1,0.4,1)+Vector3.UP)*r*_rng.randf_range(1.0,2.0)
		blasts.chunk(_now,p,v,_rng.randf_range(0.2,0.45)*(0.6+r*0.08),c,Color.BLACK,_rng.randf_range(0.9,1.5)*_span,ground)

## A thunderhead for one bolt: dark lumps, lit from inside when it goes off after `lead` seconds.
func cloud(p: Vector3,size: float = 1.0,c: Color = VOLT,lead: float = 0.1) -> void:
	for i in clampi(roundi(5*(0.4+0.6*_budget)),3,5):
		var a := i*TAU/5.0+_rng.randf()
		var off := Vector3(cos(a)*0.75,_rng.randf_range(-0.1,0.35),sin(a)*0.75)*size*(0.0 if i == 0 else 1.0)
		blasts.puff(_now,p+off,off*0.4,size*_rng.randf_range(0.6,0.85),1.25,c,Color("7d7bb4"),-lead-0.001,_rng.randf_range(0.85,1.2),0.25)
	blasts.flash(_now,p-Vector3.UP*size*0.3,size*2.6,c,0.36,false,lead)

## A bullet meets a wall: a wink of light, sparks off the surface, a puff of plaster.
func impact(p: Vector3,normal: Vector3 = Vector3.UP,c: Color = Color("ffb45a")) -> void:
	var at := p+normal*0.05
	blasts.flash(_now,at,0.2,c,0.06,true)
	var ground := _ground(p)
	for i in _count(5):
		blasts.streak(_now,at,(normal*1.4+_random())*_rng.randf_range(1.5,4.0),0.014,0.05,c,_rng.randf_range(0.15,0.4)*_span,ground)
	if _budget >= 0.5:
		blasts.puff(_now,at,normal*1.5,0.07,2.4,c,Color("a89cb8"),0.01,0.42*_span,0.4)

## Sparks that climb round somebody.
func rise(p: Vector3,c: Color = GOLD,n: int = 16,r: float = 1.0) -> void:
	for i in _count(n):
		var a := _rng.randf()*TAU
		blasts.streak(_now,p+Vector3(cos(a),_rng.randf()*0.5,sin(a))*r*_rng.randf_range(0.6,1.1),Vector3(-sin(a)*1.5,_rng.randf_range(3.0,6.5),cos(a)*1.5),0.028,0.1,c,_rng.randf_range(0.5,0.9)*_span,p.y-1.0,2.5,_rng.randf()*0.3)

## A star and a glow, nothing else: something small goes off or lights up.
func flare(p: Vector3,c: Color = GOLD,size: float = 0.5) -> void:
	blasts.flash(_now,p,size,c,0.08,true,0.0,_ground(p))
	blasts.flash(_now,p,size*2.0,c,0.26,false,0.0,_ground(p))

## Light on the room for a moment.
func shine(p: Vector3,c: Color = GOLD,power: float = 6.0,reach: float = 14.0,secs: float = 0.35) -> void:
	_light(p,c,power,reach,secs)

## Burnt floor. electric: it still crackles for a second.
func scorch(p: Vector3,r: float = 1.0,c: Color = FIRE,life: float = 6.0,electric: bool = false) -> void:
	blasts.scar(_now,Vector3(p.x,_ground(p),p.z),r,c,life*_span,electric)

func _boom(e: Dictionary) -> void:
	if not e.has("pos"):
		return
	var w := str(e.get("w",""))
	explosion(e.pos,e.get("r",4.0),BOOMS.get(w,FIRE))

## Lightning from a to b. o: width (of the white core, metres), life, lead (a leader feels its way for that long before the strike), again (how often it forks
## anew), branches, wild; hit = true: goes in with light, sparks, a ring and a scar that crackles; glow = false: no star at the end.
func lightning(a: Vector3,b: Vector3,c: Color = VOLT,o: Dictionary = {}) -> void:
	var p := {"width":0.11,"life":0.42,"lead":0.0,"again":2,"branches":4}
	p.merge(o,true)
	p.branches = roundi(int(p.branches)*clampf(0.4+0.6*_budget,0.0,1.25))
	var gain := exposure()
	p.width *= lerpf(0.42, 1.0, gain)
	p.again = roundi(float(p.again)*gain)
	bolts.strike(_now,a,b,c,p)
	var width: float = p.width
	var lead: float = p.lead
	var low := _ground(b)
	if o.get("glow",true):
		blasts.flash(_now,b,width*7.0,c,0.09,true,lead,low)
		blasts.flash(_now,b,width*15.0,c,0.3,false,lead,low)
	if o.get("hit",false):
		var ground := low
		var foot := Vector3(b.x,ground+0.05,b.z)
		for i in _count(9):
			var v := (_random()+Vector3.UP*0.5)*_rng.randf_range(2.5,6.0)
			blasts.streak(_now,b,v,0.022,0.06,c,_rng.randf_range(0.25,0.6)*_span,ground,14.0,lead)
		blasts.wave(_now,foot,width*16.0,c,0.32,width*2.2,lead)
		blasts.scar(_now,foot,width*9.0,c,3.2*_span,true,lead)
		_light(b+Vector3.UP*1.2,c.lerp(Color.WHITE,0.35),8.0,15.0,0.32)

## Small arcs round a point: what is still charged. n arcs of about r metres that last for one blink.
func crackle(at: Vector3,r: float = 0.6,c: Color = VOLT,n: int = 3) -> void:
	for i in clampi(roundi(n*(0.4+0.6*_budget)),1,12):
		var u := _random()*r
		var v := u.rotated(Vector3.UP,_rng.randf_range(0.7,2.2))+Vector3.UP*_rng.randf_range(-0.3,0.3)*r
		bolts.strike(_now,at+u,at+v,c,{"width":0.026,"life":0.13,"again":0,"branches":0,"wild":1.7})

## The picture lights up, for the biggest things only. Obeys the setting for flashes, never more than three a second.
func glare(c: Color = Color.WHITE,strength: float = 0.4,secs: float = 0.25) -> void:
	blasts.glare(_now,c,strength,secs)

# Accept weapon decals (normal, kind) and goo decals (colour, width).
func decal(p: Vector3,color_or_normal: Variant = LIME,width_or_kind: Variant = 0.45,life: float = 9.0,normal: Vector3 = Vector3.UP) -> void:
	var c := LIME
	var size := 0.45
	if color_or_normal is Vector3:
		normal = color_or_normal
		c = Color("261e39")
		size = 0.092
	else:
		c = color_or_normal
		size = float(width_or_kind)
	var rot := Basis(Quaternion(Vector3.UP,normal.normalized())) if not normal.is_zero_approx() else Basis.IDENTITY
	_pools[MARK].emit(_now,p+normal*0.009,rot*Basis.from_scale(Vector3(size,1,size)),Vector3.ZERO,c,life*_span)

func footprints(p: Vector3,yaw: float = 0.0,c: Color = SMOKE,life: float = 4.5) -> void:
	var b := Basis(Vector3.UP,yaw)*Basis.from_scale(Vector3(0.125,1,0.28))
	_pools[MARK].emit(_now,p+Vector3.UP*0.008,b,Vector3.ZERO,c,life*_span)

func text3d(p: Vector3,word: String,c: Color = GOLD,life: float = 0.65) -> void:
	var label := _labels[_word]
	label.position = p
	label.modulate = c
	label.text = word
	label.scale = Vector3.ONE*0.12
	label.visible = true
	_age[_word] = 0.0
	_life[_word] = maxf(life,0.05)
	_word = (_word+1)%WORDS
