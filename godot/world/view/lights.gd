class_name WorldLights
extends Node3D
## Lamps: where they hang, their real lights near the camera, and the power grid (off, waking with a flicker, on, blackout).
## The baked LightVolume carries most of the light; the real ones add shadows and shine.

var lamps: Array[Dictionary] = []         # {pos, color, energy, range, power, light: OmniLight3D or null}
var mats: WorldMats
var level: float = 0.0                    # 0 dark .. 1 on, what the shaders see
var dim: float = 1.0                      # house rule: blackout
var _target: float = 0.0
var _wake: float = -1.0
var _pool: Array[OmniLight3D] = []
var _near: Array[int] = []
var _usable: Array[int] = []              # lamps in rooms that can be seen from here
var _scan: float = 0.0
var _max_shadows: int = 3
var _max_lights: int = 14
var _look: Dictionary = {}                # the darker look: stronger and warmer lamps, a few that stutter
var _clock: float = 0.0
signal waking(progress: float)

## extra: light sources the dressing brought along (bulb strings, set pieces): same fields as lamps, bare = no halo of its own.
func plan(shell: WorldShell, trims: WorldTrims, extra: Array[Dictionary]) -> void:
	var g: MapGrid = shell.g
	var bin: MeshBin = shell.bin
	var own: Dictionary = {}              # rooms the map lights itself
	for l: Dictionary in g.map.get("lights", []):
		if not l.has("at"):
			continue
		var at: Vector3 = MapCompiler.vec(l["at"])
		var room: String = str(l.get("room", g.room_at(at)))
		var th: Dictionary = shell.theme_of(room)
		own[room] = true
		shell.bin.room = shell.room_ix(room)
		_add(room, at, Color(str(l.get("color", th["light"][0]))), float(l.get("energy", th["light"][1])), float(l.get("range", th["light"][2])), bool(l.get("power", false)))
		_hang(shell, str(l.get("lamp", th["lamp"])), at, th, bool(l.get("power", false)))
	for room: String in g.rooms:
		bin.room = shell.room_ix(room)
		if own.has(room) or (str(g.rooms[room].get("theme", "")) == "void" and room != "forge"):
			continue
		if g.rooms[room].get("sky", false) and room != "forge":
			_on_walls(shell, trims, room)
		else:
			_on_ceiling(shell, room)
	for l: Dictionary in extra:
		lamps.append(l)
	for l: Dictionary in lamps:
		bin.room = shell.room_ix(l["room"])
		if l.get("bare", false):
			continue
		var code: float = 2.0 if l["power"] else 1.0
		bin.halo(l["pos"], 1.5, l["tint"], 0.42, code, l.get("facing", Vector3.UP))
		bin.cone(l["pos"] - Vector3(0, 0.2, 0), 2.3, 0.18, 1.5, l["tint"], 0.13, code)

func _add(room: String, pos: Vector3, color: Color, energy: float, reach: float, power: bool) -> void:
	lamps.append({"room": room, "pos": pos, "color": color.lerp(Color.WHITE, 0.32).srgb_to_linear(), "tint": color, "energy": energy, "range": reach, "power": power, "light": null})

## A share of the lamps burns without power, spread evenly over the room.
func _powered(th: Dictionary, n: int) -> bool:
	var a: float = th.get("always", 0.5)
	return floorf((n + 1) * a + 0.001) <= floorf(n * a + 0.001)

func _on_ceiling(shell: WorldShell, room: String) -> void:
	var g: MapGrid = shell.g
	var th: Dictionary = shell.theme_of(room)
	var l: Array = th["light"]
	var ix: int = g.room_ids.find(room)
	var n: int = 0
	for s: int in g.node_count():
		if g.span_room[s] != ix or shell.is_door(s):
			continue
		var i: int = g.span_cell[s]
		var x: int = i % g.width
		var z: int = i / g.width
		var part: Dictionary = _part(g.rooms[room], x, z)
		var w: int = int(part["x1"]) - int(part["x0"]) + 1
		var d: int = int(part["z1"]) - int(part["z0"]) + 1
		if not (_is_spot(x - int(part["x0"]), w) and _is_spot(z - int(part["z0"]), d)):
			continue
		var top: float = shell.top_of(s)
		var y: float = minf(shell.base[s] + maxf(float(l[3]), 2.7), top - 0.55)
		if top - shell.base[s] < 2.6:
			continue
		var at := Vector3(x * 2.0 + 1.0, y, z * 2.0 + 1.0)
		# Keep the lamp and its chain away from the wall signs, set pieces
		# and beams. Stay on the same flat ceiling when moving sideways.
		var every: int = th.get("beam", 0)
		var across := Vector3.BACK if shell.turned(s) else Vector3.RIGHT
		var under_beam := every > 0 and (z if shell.turned(s) else x) % every == 0
		var found := false
		for delta: Vector3 in [Vector3.ZERO, across, -across, Vector3.RIGHT * 2, Vector3.LEFT * 2, Vector3.BACK * 2, Vector3.FORWARD * 2, Vector3(-3, 0, -2), Vector3(3, 0, 2)]:
			var q := at + delta
			if under_beam and absf(delta.dot(across)) < 0.9:
				continue
			var t := g.node_at(q - Vector3.UP)
			if t < 0 or g.span_room[t] != ix or absf(shell.top_of(t) - top) > 0.05 or y < shell.base[t] + 2.35:
				continue
			if shell.clear_at(q + Vector3.UP * ((top - y) * 0.5), Vector3(1.9, top - y + 1.25, 1.25)):
				at = q
				found = true
				break
		if not found:
			continue
		var power: bool = _powered(th, n)
		n += 1
		_add(room, at, Color(str(l[0])), l[1], l[2], power)
		_hang(shell, th["lamp"], at, th, power)

static func _part(row: Dictionary, x: int, z: int) -> Dictionary:
	for p: Variant in row.get("rects", [row]):
		var r: Dictionary = MapCompiler.rect(p)
		if x >= int(r["x0"]) and x <= int(r["x1"]) and z >= int(r["z0"]) and z <= int(r["z1"]):
			return r
	return {"x0": x, "x1": x, "z0": z, "z1": z}

## Lamps every ~3 cells, centred: positions k of n cells.
static func _is_spot(k: int, n: int) -> bool:
	var count: int = maxi(1, roundi(n / 3.6))
	for j: int in count:
		if floori((j + 0.5) * n / count) == k:
			return true
	return false

func _on_walls(shell: WorldShell, trims: WorldTrims, room: String) -> void:
	var th: Dictionary = shell.theme_of(room)
	var l: Array = th["light"]
	var n: int = 0
	var walls: Array[Dictionary] = shell.walls.filter(func(w: Dictionary) -> bool:
		return w["room"] == room and w["kind"] != WorldShell.HEADER and w["window"] == "" and float(w["hi"]) - float(w["lo"]) >= 3.6 and w["level"])
	var there: Dictionary = {}
	for w: Dictionary in walls:
		there[Vector3i((w["pos"] * 2.0).round())] = true
	for w: Dictionary in walls:
		var side := Vector3(w["n"].z, 0, -w["n"].x)
		var line: int = roundi((w["pos"].x if absf(side.x) > 0.5 else w["pos"].z) * 0.5 - 0.5)
		if line % 3 != 0:
			continue
		var y: float = float(w["lo"]) + 3.0
		# Taken by a sign, a door leaf or a pipe: a little further along the same wall.
		var at := Vector3.INF
		for step: float in [0.0, 0.75, -0.75, 2.0, -2.0, 1.4, -1.4]:
			var q := Vector3(w["pos"].x, y, w["pos"].z) + side * step
			if absf(step) > 0.8 and not there.has(Vector3i(((w["pos"] + side * 2.0 * signf(step)) * 2.0).round())):
				continue
			if shell.clear_at(q, Vector3(0.55, 0.9, 0.55)):
				at = q
				break
		if not at.is_finite():
			continue
		var power: bool = _powered(th, n)
		n += 1
		if w["sea"]: # a low quay, nothing to hang on: a post on its edge
			at -= w["n"] * 0.3
			shell.bin.put("sets", "timber", Vector3(at.x, w["lo"], at.z), w["yaw"], Vector3(0.75, 3.0, 0.75))
			shell.bin.put("common", "lamp_lantern", at + Vector3.UP * 0.3, w["yaw"], Vector3.ONE * 1.2)
			_add(room, at + Vector3.UP * 0.3, Color(str(l[0])), l[1], l[2], power)
			continue
		_add(room, at + w["n"] * 0.42, Color(str(l[0])), l[1], l[2], power)
		lamps.back()["facing"] = w.n
		shell.bin.put("common", "lamp_wall", at + w["n"] * 0.12, w["yaw"], Vector3.ONE * 1.35)

func _hang(shell: WorldShell, part: String, at: Vector3, th: Dictionary, power: bool) -> void:
	shell.bin.put("common", part + ("_p" if power and WorldKit.has("common", part + "_p") else ""), at)
	var top: float = shell.g.ceil_at(at - Vector3(0, 1.0, 0))
	if part == "lamp_tube":
		for hand: int in [-1, 1]:
			shell.bin.put("common", "rod", at + Vector3(0.62 * hand, 0.1, 0), 0, Vector3(1.65, maxf(0.05, top - at.y - 0.1), 1.65))
		return
	var y: float = at.y + 0.06
	while y < top - 0.05 and y < at.y + 12.0:
		shell.bin.put("common", "chain" if y < at.y + 1.0 else "rod", Vector3(at.x, y, at.z), 0.0, Vector3(1, minf(1.0, top - y), 1))
		y += 1.0

# ---- running

func start(m: WorldMats, on: bool) -> void:
	mats = m
	_target = 1.0 if on else 0.0
	level = _target
	mats.set_power(level)
	apply_look()

func apply_look() -> void:
	_look = WorldLook.rows()["lamps"]
	for o: OmniLight3D in _pool:
		if int(o.get_meta("lamp", -1)) >= 0:
			o.light_color = _tint(lamps[o.get_meta("lamp")])
		o.omni_attenuation = lerpf(1.35, float(_look["falloff"]), WorldLook.amount())

func _tint(l: Dictionary) -> Color:
	return (l["color"] as Color).linear_to_srgb().lerp(Color(str(_look["warm"])), float(_look["warm_share"]) * WorldLook.amount())

## Every sixth lamp has a bad contact: two short dips every few seconds.
func _stutter(k: int) -> float:
	if k % 6 != 2:
		return 1.0
	var t: float = fmod(_clock + k * 1.7, 5.3)
	return 0.35 if t < 0.07 or (t > 0.16 and t < 0.27) else 1.0

func apply_settings() -> void:
	_max_shadows = int(Settings.value("shadow_lights")) if Settings.value("shadows") != "off" else 0
	_max_lights = {"low": 5, "medium": 8, "high": 11, "ultra": 20}.get(Settings.value("quality"), 11)
	while _pool.size() < _max_lights:
		var o := OmniLight3D.new()
		o.omni_attenuation = lerpf(1.35, float(WorldLook.rows()["lamps"]["falloff"]), WorldLook.amount())
		o.shadow_bias = 0.06
		o.shadow_normal_bias = 1.4
		o.light_specular = 0.7
		o.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
		o.light_energy = 0.0
		o.visible = false
		add_child(o)
		_pool.append(o)
	for i: int in _pool.size():
		_pool[i].visible = false
		_pool[i].set_meta("lamp", -1)

func set_power(on: bool, instant: bool = false) -> void:
	if on == (_target > 0.5):
		return
	_target = 1.0 if on else 0.0
	_wake = 0.0
	if instant:
		level = _target
		_wake = -1.0

func set_dim(v: float) -> void:
	dim = v
	mats.set_light({"light_gain": v})

## Tubes cough three times before they stay on.
static func wake_curve(t: float) -> float:
	if t > 1.9:
		return 1.0
	var steps: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.12, 0.75), Vector2(0.2, 0.08), Vector2(0.55, 0.0), Vector2(0.6, 0.9), Vector2(0.72, 0.15), Vector2(1.05, 0.25), Vector2(1.1, 1.15), Vector2(1.3, 0.55), Vector2(1.9, 1.0)]
	for i: int in range(steps.size() - 1, -1, -1):
		if t >= steps[i].x:
			var b: Vector2 = steps[mini(i + 1, steps.size() - 1)]
			return lerpf(steps[i].y, b.y, clampf((t - steps[i].x) / maxf(b.x - steps[i].x, 0.01), 0.0, 1.0))
	return 0.0

func tick(dt: float, eye: Vector3) -> void:
	if _wake >= 0.0:
		_wake += dt
		var flashes: float = clampf(float(Settings.value("flashes")), 0.0, 1.0)
		if _target > 0.5:
			level = lerpf(smoothstep(0.0, 1.6, _wake), wake_curve(_wake), flashes)
			waking.emit(_wake / 1.9)
			if _wake > 1.95:
				_wake = -1.0
				level = 1.0
		else:
			level = maxf(0.0, 1.0 - _wake * 3.0)
			if level <= 0.0:
				_wake = -1.0
		mats.set_power(level)
	_clock += dt
	var dark: float = WorldLook.amount()
	var gain: float = lerpf(1.0, float(_look["energy"]), dark) * float(WorldLook.values().lamps)
	var shy: float = dark * clampf(float(Settings.value("flashes")), 0.0, 1.0)
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.25
		_assign(eye)
	for i: int in _pool.size():
		var o: OmniLight3D = _pool[i]
		var k: int = o.get_meta("lamp", -1)
		if k < 0:
			continue
		var l: Dictionary = lamps[k]
		var keep: float = 1.0 if _near.has(k) else 0.0
		var fade: float = move_toward(float(o.get_meta("fade", 0.0)), keep, dt * 2.5)
		o.set_meta("fade", fade)
		if fade <= 0.0 and keep == 0.0:
			o.set_meta("lamp", -1)
			o.visible = false
			continue
		o.light_energy = l["energy"] * 0.55 * fade * dim * (level if l["power"] else 1.0) * gain * (lerpf(1.0, _stutter(k), shy) if dark > 0.0 else 1.0)

func show_rooms(sight: RoomSight, from: int, shell: WorldShell) -> void:
	_usable.clear()
	for i: int in lamps.size():
		if not lamps[i].get("baked", false) and sight.sees(from, shell.room_ix(lamps[i]["room"])):
			_usable.append(i)
	_scan = 0.0

## The nearest lamps get a real light. A lamp keeps the one it has, so nothing pops.
func _assign(eye: Vector3) -> void:
	var order: Array = _usable.duplicate()
	order.sort_custom(func(a: int, b: int) -> bool: return lamps[a]["pos"].distance_squared_to(eye) < lamps[b]["pos"].distance_squared_to(eye))
	_near.assign(order.slice(0, _max_lights))
	var used: Dictionary = {}
	for o: OmniLight3D in _pool:
		used[o.get_meta("lamp", -1)] = o
	for k: int in _near:
		if used.has(k):
			continue
		for o: OmniLight3D in _pool:
			if int(o.get_meta("lamp", -1)) == -1:
				var l: Dictionary = lamps[k]
				o.set_meta("lamp", k)
				o.set_meta("fade", 0.0)
				o.position = l["pos"] - Vector3(0, 0.25, 0)
				o.light_color = _tint(l)
				o.omni_range = l["range"]
				o.visible = true
				used[k] = o
				break
	var n: int = 0
	for k: int in _near:
		if used.has(k):
			var real: bool = not lamps[k].get("bare", false)         # a glow of a set piece is mood: only real lamps are worth a shadow
			(used[k] as OmniLight3D).shadow_enabled = real and n < _max_shadows
			n += int(real)
