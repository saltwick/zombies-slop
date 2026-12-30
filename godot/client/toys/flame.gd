extends Toy
## The violet flamethrower: one stream of painted fire per player, bent when they turn. Mine starts with the trigger, theirs with the server's word.

const HOLD := 0.24                 # a remote stream lives this long after the last message (one every 0.14 s)
const FLIGHT := 0.42
const MANY := 8

class Jet:
	var ray: float = 0.0           # until the next look at what is in the way
	var free: float = 2.0
	var pid: int = -1
	var mesh: MeshInstance3D
	var on: bool = false
	var t: float = 0.0             # since the last word
	var gone: float = 9.0          # since it was shut off
	var d: Vector3 = Vector3.FORWARD
	var late: Vector3 = Vector3.FORWARD
	var len: float = 8.0
	var lick: float = 0.0
	var snd: int = -1

var _jets: Array[Jet] = []
var _mesh: ArrayMesh
var _mat: ShaderMaterial
var _pap: ShaderMaterial
var _soot: float = 0.0
var _range: float = 13.0
var _lit: float = -1.0
var _lamp := OmniLight3D.new()     # one for all streams, mine first: it stands two metres down the stream and breathes, it never blinks
var _lamp_on: float = 0.0
var _lamp_at := Vector3.ZERO

func ready_up() -> void:
	_range = float(Data.row("weapons", "violet").get("range", 13.0))
	_mesh = PuffMesh.build(42, true, true)
	_mat = PuffMesh.material(Color("6411eb"), Color("fc99ff"), 0.42, Color(0.16, 0.06, 0.32, 0.75))
	_mat.set_shader_parameter("glow", 1.0)
	_pap = PuffMesh.material(Color("2f3bff"), Color("8ffff0"), 0.42, Color(0.35, 0.08, 0.6, 0.75))
	_pap.set_shader_parameter("glow", 1.0)
	_lamp.omni_range = 9.0
	_lamp.omni_attenuation = 1.1
	_lamp.shadow_enabled = false
	_lamp.visible = false
	add_child(_lamp)
	ctx.on("flame", _pour)
	ctx.on("flame_local", _pour)
	ctx.on("flame_stop", func(e: Dictionary) -> void:
		for j: Jet in _jets:
			if j.pid == int(e["pid"]):
				_shut(j))
	ctx.on("ignite", _ignite)

func reset() -> void:
	for j: Jet in _jets:
		_shut(j)
		j.gone = 9.0
		j.mesh.visible = false

func _of(pid: int) -> Jet:
	var free: Jet = null
	for j: Jet in _jets:
		if j.pid == pid:
			return j
		if not j.on and j.gone > 1.0:
			free = j
	if free == null:
		if _jets.size() >= MANY:
			return _jets[0]
		free = Jet.new()
		free.mesh = MeshInstance3D.new()
		free.mesh.mesh = _mesh
		free.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		free.mesh.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
		add_child(free.mesh)
		_jets.append(free)
	free.pid = pid
	return free

func _pour(e: Dictionary) -> void:
	var pid: int = int(e.get("pid", -1))
	if not toys.known(pid):
		return
	var j: Jet = _of(pid)
	j.d = e["d"]
	j.t = 0.0
	if j.on:
		return
	j.on = true
	j.late = j.d
	j.len = 2.0
	j.mesh.material_override = _pap if e.get("pap", false) else _mat
	j.mesh.visible = true
	j.mesh.set_instance_shader_parameter(&"born", ctx.time)
	j.mesh.set_instance_shader_parameter(&"cut", 1e6)
	toys.sound("violet", Vector3.INF if toys.mine(pid) else toys.pos_of(pid), 0.6)
	j.snd = toys.loop("flame_loop", Vector3.INF if toys.mine(pid) else toys.pos_of(pid), 0.8)

func _shut(j: Jet) -> void:
	if not j.on:
		return
	j.on = false
	j.gone = 0.0
	j.mesh.set_instance_shader_parameter(&"cut", ctx.time)
	j.snd = toys.loop_end(j.snd)

func _nozzle(pid: int) -> Vector3:
	if toys.mine(pid) and ctx.weapons and ctx.weapons.view and ctx.weapons.view.visible:
		return ctx.weapons.view.muzzle_world()
	return toys.hand_of(pid) + toys.look_of(pid) * 0.45

func tick(dt: float) -> void:
	var best: Jet = null
	for j: Jet in _jets:
		if not j.on and j.gone > 0.6:
			if j.mesh.visible:
				j.mesh.visible = false
			continue
		_blow(j, dt)
		if j.on and (best == null or toys.mine(j.pid)):
			best = j
	_lamp_on = move_toward(_lamp_on, 1.0 if best else 0.0, dt * (9.0 if best else 4.0))
	if best:
		_lamp_at = best.mesh.position + best.d * clampf(best.len * 0.45, 0.8, 4.0) + Vector3(0, 0.3, 0)
		_lamp.light_color = Color("5ff0ff") if best.mesh.material_override == _pap else Color("d04bff")
	_lamp.visible = _lamp_on > 0.0 and float(Settings.value("flashes")) > 0.0
	_lamp.position = _lamp_at
	_lamp.light_energy = 3.0 * _lamp_on * (1.0 + 0.12 * sin(ctx.time * 11.0) * float(Settings.value("flashes")))

func _blow(j: Jet, dt: float) -> void:
	var me: bool = toys.mine(j.pid)
	if j.on:
		j.t += dt
		if (not me and j.t > HOLD) or not toys.known(j.pid):
			_shut(j)
	else:
		j.gone += dt
	var from: Vector3
	var eye: Vector3
	var d: Vector3 = j.d
	if me:
		from = _nozzle(j.pid)
		eye = toys.eye_of(j.pid)
		d = toys.look_of(j.pid)
	else:
		var q: PView = ctx.players.get(j.pid)
		if q == null:
			return
		eye = q.pos + Vector3(0.0, 1.5, 0.0)
		from = q.pos + Vector3(d.x * 0.95 - d.z * 0.2, 1.22 + d.y * 0.45, d.z * 0.95 + d.x * 0.2) # the gun in front of the chest
	j.late = j.late.lerp(d, damp(9.0, dt)).normalized()
	j.ray -= dt
	if j.ray <= 0.0: # teammates turn ten times a second as far as I know
		j.ray = 0.0 if me else 0.1
		j.free = minf(_range, ctx.grid.ray(eye, d, _range) if ctx.grid else _range)
	j.len = lerpf(j.len, j.free, damp(12.0, dt))
	var way: Vector3 = eye + d * maxf(0.8, j.len - 0.35) - from
	var m: MeshInstance3D = j.mesh
	m.position = eye
	m.set_instance_shader_parameter(&"now", ctx.time)
	m.set_instance_shader_parameter(&"from", from)
	m.set_instance_shader_parameter(&"way", way)
	m.set_instance_shader_parameter(&"late", eye + j.late * maxf(0.8, j.len - 0.35) - from)
	m.set_instance_shader_parameter(&"shape", Vector4(0.073, 0.48 + 0.075 * j.len, FLIGHT * clampf(j.len / _range, 0.45, 1.0), 0.45))
	if not me:
		toys.loop_at(j.snd, from)
	if not j.on:
		return
	j.lick -= dt
	if j.lick <= 0.0: # fire that meets a wall or the floor crawls along it
		j.lick = 0.09
		if j.len < _range - 0.3:
			var end: Vector3 = eye + d * (j.len - 0.15)
			toys.fx(&"burst", [end, Color("d25cff"), 3, 3.0, 0.16])
			toys.fx(&"sparks", [end, Color("ff9cff"), 3])
			if ctx.time > _soot:
				_soot = ctx.time + 0.7
				if end.y - toys.floor_under(end) < 0.6:
					toys.fx(&"scorch", [end, 0.8, Color("c03bff"), 4.0])

## These caught fire: a violet puff on each, never more than a few per moment.
func _ignite(e: Dictionary) -> void:
	var n: int = 0
	for id: Variant in e.get("i", []):
		var z: ZView = ctx.zombies.get(int(id))
		if z and n < 6:
			n += 1
			var heart: Vector3 = z.pos + Vector3(0, z.height * 0.5, 0)
			toys.fx(&"burst", [heart, Color("c46bff"), 7, 2.6, 0.17])
			toys.fx(&"flare", [heart, Color("d25cff"), 0.45])
			toys.fx(&"rise", [z.pos, Color("ff8cf6"), 6, 0.4])
	if n > 0 and ctx.time - _lit > 0.3:
		_lit = ctx.time
		toys.sound("flame", ctx.zombies[int(e["i"][0])].pos if ctx.zombies.has(int(e["i"][0])) else Vector3.INF, 0.5)
