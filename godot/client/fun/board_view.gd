class_name BoardView
extends Node3D
## The springboards: a board that bends under feet, throws and wobbles, the kick in my own camera, and what the landing looks and sounds like.
## The throw itself is client/fun/map_motion.gd. Numbers: data/attractions.json.

const CREAM := Color("#f2e6c8")
const GRIP := Color("#4fb7b0")
const TIP := Color("#e8505a")
const STEEL := Color("#8fa3ad")

class Plank:
	extends RefCounted
	var b: Springboards.Board
	var mat: ShaderMaterial
	var bend: float = 0.0              # metres down at the tip
	var v: float = 0.0
	var push: float = 0.0              # what the feet that are about to jump press it to
	var push_t: float = 0.0

var ctx: Ctx
var planks: Array[Plank] = []
var _c: Dictionary
var _s: Dictionary
var _kick: float = 0.0                 # seconds left of the wider view
var _flew: float = 0.0                 # seconds left in which my landing belongs to a board
var _up: Dictionary[int, Vector2] = {} # others in the air: pid -> (seconds left, height last frame)

func setup(c: Ctx) -> void:
	ctx = c
	name = "BoardView"
	_c = Data.row("attractions", "springboard")
	_s = Data.row("attractions", "splash")
	var motion: MapMotion = ctx.player.mover.extra
	if motion.boards.is_empty():
		set_process(false)
		return
	for b: Springboards.Board in motion.boards:
		planks.append(_build(b))
	motion.loaded.connect(_on_loaded)
	motion.thrown.connect(_on_thrown)
	ctx.on("spring", _on_spring)
	ctx.on("landed", _on_landed)

func _build(b: Springboards.Board) -> Plank:
	var p := Plank.new()
	p.b = b
	var at := Node3D.new()
	at.position = b.root
	at.rotation.y = atan2(-b.dir.y, b.dir.x)
	add_child(at)
	var wide: float = b.wide - 0.3
	var deck := FunBlocks.new()
	deck.box(Vector3(b.len + 0.15, 0.1, wide), Vector3(b.len * 0.5 + 0.075, -0.05, 0), CREAM, Basis.IDENTITY, 14)
	deck.box(Vector3(b.len - 0.9, 0.012, wide - 0.5), Vector3(b.len * 0.5 - 0.2, 0.004, 0), GRIP, Basis.IDENTITY, 12)
	deck.box(Vector3(0.34, 0.014, wide + 0.01), Vector3(b.len - 0.1, 0.005, 0), TIP, Basis.IDENTITY, 2)
	var mi: MeshInstance3D = deck.commit(ctx.world.mats, "springboard")
	p.mat = mi.material_override
	p.mat.set_shader_parameter("span", b.len)
	mi.custom_aabb = AABB(Vector3(0, -1.6, -b.wide), Vector3(b.len + 0.5, 3.0, b.wide * 2.0))
	at.add_child(mi)
	var stand := FunBlocks.new()           # roller and struts, held by the edge of the deck behind
	stand.pipe(Vector3(b.len * 0.24, -0.2, -wide * 0.5 - 0.1), Vector3(b.len * 0.24, -0.2, wide * 0.5 + 0.1), 0.1, TIP, 10)
	for s: float in [-1.0, 1.0]:
		var z: float = s * (wide * 0.5 - 0.12)
		stand.pipe(Vector3(b.len * 0.24, -0.24, z), Vector3(-0.05, -1.3, z), 0.06, STEEL)
		stand.pipe(Vector3(b.len * 0.24, -0.26, z), Vector3(-0.05, -0.26, z), 0.05, STEEL)
		z = s * (b.wide * 0.5 - 0.06)
		stand.pipe(Vector3(0.05, -0.1, z), Vector3(0.05, 0.95, z), 0.035, STEEL)
		stand.pipe(Vector3(0.05, 0.95, z), Vector3(1.05, 0.95, z), 0.035, STEEL)
		stand.pipe(Vector3(1.05, 0.95, z), Vector3(1.05, -0.1, z), 0.035, STEEL)
	at.add_child(stand.commit(ctx.world.mats))
	return p

func _of(id: String) -> Plank:
	for p: Plank in planks:
		if p.b.id == id:
			return p
	return null

func _tip(p: Plank) -> Vector3:
	return p.b.root + Vector3(p.b.dir.x, 0.0, p.b.dir.y) * p.b.len

# ---- me

func _on_loaded(b: Springboards.Board, share: float) -> void:
	var p: Plank = _of(b.id)
	p.push = (float(_c["bend"]) + ctx.player.mover.extra.level * float(_c["bend_grow"])) * share
	p.push_t = float(_c["load"])
	ctx.player.rig.land(3.0 + 5.0 * share)
	ctx.sound("board_load", {"pos": _tip(p), "vol": 0.5 + 0.5 * share})

func _on_thrown(b: Springboards.Board, share: float, level: int) -> void:
	_throw(_of(b.id), share, level)
	ctx.send({"t": "spring", "id": b.id, "k": share, "l": level})
	ctx.player.rig.shake(float(_c["shake"]) * share)
	_kick = float(_c["fov_secs"])
	_flew = 5.0

func _on_landed(e: Dictionary) -> void:
	var speed: float = e["speed"]
	if speed >= float(_s["min"]):
		_land(e["pos"], speed, _flew > 0.0)
	_flew = 0.0

# ---- everybody

func _on_spring(e: Dictionary) -> void:
	var p: Plank = _of(str(e.get("id", "")))
	var pid: int = int(e.get("pid", 0))
	if p == null or pid == ctx.my_id:
		return
	_throw(p, float(e["k"]), int(e["l"]))
	var q: PView = ctx.players.get(pid)
	if q:
		_up[pid] = Vector2(5.0, q.pos.y)

func _throw(p: Plank, share: float, level: int) -> void:
	p.push_t = 0.0
	p.bend = maxf(p.bend, (float(_c["bend"]) + level * float(_c["bend_grow"])) * share)
	p.v = 0.0
	ctx.sound("board_boing", {"pos": _tip(p), "vol": 0.45 + 0.55 * share, "rate": 1.0 + 0.07 * level})

## Water, ice or tiles. `far`: it was a real flight, so bare floor gets a slap too.
func _land(at: Vector3, speed: float, far: bool) -> void:
	var top: float = ctx.grid.water_at(at)
	if top > at.y:
		var big: bool = speed >= float(_s["big"])
		var on := Vector3(at.x, top + 0.05, at.z)
		ctx.sound("splash_big" if big else "splash_small", {"pos": on})
		if ctx.fx:
			ctx.fx.ring(on, 2.6 if big else 1.3, Color("#dffcff"), 0.6)
			ctx.fx.burst(on, Color("#bdf3f7"), 26 if big else 9, 5.0 if big else 2.6, 0.13)
			ctx.fx.smoke(on, Color("#e9fdff"), 8 if big else 2, 0.7, 1.0 if big else 0.6)
	elif far:
		var ice: bool = ctx.ground != null and str(ctx.ground.at(at).get("element", "")) == "ice"
		ctx.sound("slap_floor", {"pos": at})
		if ice:
			ctx.sound("iceCrack", {"pos": at, "vol": 0.7})
		if ctx.fx:
			ctx.fx.burst(at, Color("#d8f6ff") if ice else Color("#cfd8d4"), 10, 3.0, 0.08)
			ctx.fx.smoke(at, Color("#e6eef0"), 4, 0.4, 0.6)

func _process(dt: float) -> void:
	_camera(dt)
	for p: Plank in planks:
		_bend(p, dt)
	for pid: int in _up.keys():
		var q: PView = ctx.players.get(pid)
		var was: Vector2 = _up[pid]
		if q == null or was.x <= 0.0:
			_up.erase(pid)
			continue
		var speed: float = (was.y - q.pos.y) / maxf(dt, 0.001)
		var y: float = ctx.grid.floor_at(q.pos + Vector3.UP * 0.3)
		if was.x < 4.6 and q.pos.y - y < 0.12 and speed > -0.5:
			_land(q.pos, 12.0, true)
			_up.erase(pid)
		else:
			_up[pid] = Vector2(was.x - dt, q.pos.y)

func _camera(dt: float) -> void:
	_flew = maxf(0.0, _flew - dt)
	if _kick <= 0.0:
		return
	_kick -= dt
	if ctx.player.mover.tube.riding():
		_kick = 0.0
		return
	var k: float = clampf(_kick / float(_c["fov_secs"]), 0.0, 1.0)
	ctx.player.rig.fov_add = float(_c["fov"]) * k * float(Settings.value("shake"))

func _bend(p: Plank, dt: float) -> void:
	var want: float = 0.0
	want += _weight(p, ctx.player.pos) if ctx.player.on_ground else 0.0
	for id: int in ctx.players:
		if id != ctx.my_id:
			want += _weight(p, ctx.players[id].pos)
	want = minf(want, 0.3)
	if p.push_t > 0.0:
		p.push_t -= dt
		want = p.push
	var n: int = maxi(1, ceili(dt / 0.008))
	for i: int in n:
		p.v += ((want - p.bend) * float(_c["stiff"]) - p.v * float(_c["damp"])) * dt / n
		p.bend += p.v * dt / n
	p.mat.set_shader_parameter("bend", p.bend)
	for id: int in ctx.players:                # their feet stay on it
		var q: PView = ctx.players[id]
		var k: float = p.b.along(q.pos)
		if k > 0.0 and q.body and not q.has("DEAD"):
			q.body.position.y -= p.bend * k * k * (3.0 - k) * 0.5

func _weight(p: Plank, at: Vector3) -> float:
	var k: float = p.b.along(at)
	return float(_c["sag"]) * k * k if k > 0.0 else 0.0
