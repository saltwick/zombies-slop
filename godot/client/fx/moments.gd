extends Node
## Moments of the game that are only light and noise: the nuke, power-ups, the power lever, people who arrive, leave or get up again. Also the small arcs on
## everything that is still charged. Uses the toolbox in client/fx/fx.gd, decides nothing.

const VIOLET := Color("a155ff")
const MINT := Color("55ff99")
const GOLD := Color("ffc93d")
const VOLT := Color("ffd23f")
const SHOCKED := 1 << 4            # data/statuses.json
const LIVE_WATER := 2              # place in GroundView.KINDS
const ARCS := 5                    # zombies that crackle at the same time

var ctx
var fx
var _later: Array[Array] = []      # [time, what to do]
var _spark: float = 0.0
var _nuked: float = -9.0
var _nuke_at := Vector3.ZERO
var _bursts: int = 0
var _burst_t: float = -9.0

func setup(c, toolbox) -> void:
	name = "Moments"
	ctx = c
	fx = toolbox
	ctx.on("powerup", _on_powerup)
	ctx.on("poweron", func(_e: Dictionary) -> void: _on_power())
	ctx.on("tp", _on_tp)
	ctx.on("zdie", _on_die)
	ctx.on("gunbreak", _on_gunbreak)
	ctx.on("respawn", func(e: Dictionary) -> void: _arrive(int(e.get("pid", -1)), e.get("pos", Vector3.INF), MINT))
	ctx.on("revived", func(e: Dictionary) -> void: _arrive(int(e.get("pid", -1)), _place(int(e.get("pid", -1))), MINT))

func after(secs: float, what: Callable) -> void:
	_later.append([secs, what])

func _place(pid: int) -> Vector3:
	if pid == ctx.my_id:
		return ctx.player.pos if ctx.player else Vector3.INF
	return ctx.players[pid].pos if ctx.players.has(pid) else Vector3.INF

## A borrowed gun is used up: it goes to pieces of gold in my hands.
func _on_gunbreak(e: Dictionary) -> void:
	var pid: int = int(e.get("pid", -1))
	var at: Vector3 = _place(pid) + Vector3.UP * 1.3
	var cam: Camera3D = get_viewport().get_camera_3d()
	if pid == ctx.my_id and cam:
		at = cam.global_transform * Vector3(0.22, -0.2, -0.9)
	if not at.is_finite():
		return
	fx.burst(at, GOLD, 26, 3.2, 0.06)
	fx.sparks(at, GOLD, 14)
	fx.flare(at, GOLD, 0.35)
	fx.shine(at, GOLD, 6.0, 9.0, 0.35)

## Others stand in a pillar of light. I stand in it myself: a ring runs away from my feet and sparks climb past me.
func _arrive(pid: int, at: Vector3, c: Color) -> void:
	if not at.is_finite():
		return
	if pid != ctx.my_id:
		fx.pillar(at, c)
		return
	fx.shockwave(at, 5.0, c, 0.6)
	fx.rise(at, c, 22, 1.6)
	fx.glare(c, 0.16, 0.35)

func _on_tp(e: Dictionary) -> void:
	var pid: int = int(e.get("pid", -1))
	var to: Vector3 = e.get("pos", Vector3.INF)
	if pid != ctx.my_id:
		var from: Vector3 = _place(pid)
		if from.is_finite() and to.is_finite() and from.distance_squared_to(to) > 4.0:
			fx.pillar(from, VIOLET)
	_arrive(pid, to, VIOLET)

func _on_powerup(e: Dictionary) -> void:
	var by: int = int(e.get("by", -1))
	var at: Vector3 = _place(by)
	if not at.is_finite():
		at = _place(ctx.my_id)
	if not at.is_finite():
		return
	var kind: String = str(e.get("kind", ""))
	if kind == "nuke":
		_nuke(at)
		return
	var c := Color(str(Data.row("powerups", kind).get("color", "#ffffff")))
	fx.shockwave(at, 4.2, c, 0.65)
	fx.rise(at, c, 30, 1.5)
	fx.shine(at + Vector3.UP * 1.5, c, 6.0, 11.0, 0.7)
	fx.flare(at + Vector3.UP * 1.0, c, 2.4 if by != ctx.my_id else 1.2)
	fx.confetti(at + Vector3.UP * 1.2, 14)
	if by != ctx.my_id:
		fx.pillar(at, c, 0.8)

## A white moment, a ring that runs through the whole room, and everybody goes up one after the other as it reaches them.
func _nuke(at: Vector3) -> void:
	fx.exposure(&"nuke")
	fx.glare(Color("ffe9b0"), 0.62, 0.55)
	fx.shine(at + Vector3.UP * 4.0, Color("ffb347"), 20.0, 40.0, 1.1)
	fx.ring(at, 34.0, Color("ffb347"), 1.1)
	fx.ring(at + Vector3.UP * 0.2, 26.0, Color("fff1c8"), 0.9)
	fx.ring(at, 16.0, Color("ff7a2a"), 0.7)
	if ctx.player:
		ctx.player.shake(0.7)
	_nuked = ctx.time
	_nuke_at = at

func _on_die(e: Dictionary) -> void:
	if str(e.get("how", "")) != "nuke" or not e.get("pos") is Vector3:
		return
	if ctx.time - _burst_t > 1.0:
		_burst_t = ctx.time
		_bursts = 0
	_bursts += 1
	if _bursts > 12:
		return
	var p: Vector3 = (e["pos"] as Vector3) + Vector3.UP * 0.7
	var from: Vector3 = _nuke_at if ctx.time - _nuked < 1.0 else _place(ctx.my_id)
	after(clampf(p.distance_to(from) * 0.02, 0.0, 0.5), func() -> void: fx.pop(p, 2.3, Color("ff8a2a"), 0.6))

func _on_power() -> void:
	for it: Dictionary in ctx.grid.items.values() if ctx.get("grid") else []:
		if str(it.get("kind", "")) != "power":
			continue
		lever(it["pos"])
	fx.glare(Color("9fe8ff"), 0.22, 0.5)

## Everything that lever has been holding back comes out at once.
func lever(foot: Vector3) -> void:
	var at: Vector3 = foot + Vector3.UP * 1.6
	var c := Color("66e6ff")
	fx.shine(at, c, 12.0, 20.0, 0.7)
	fx.flare(at, c, 2.4)
	fx.sparks(at, Color("ffe27a"), 30)
	for i: int in 6:
		var way := Vector3(randf_range(-3.5, 3.5), randf_range(-1.4, 2.6), randf_range(-3.5, 3.5))
		var far: float = ctx.grid.ray(at, way.normalized(), way.length()) if ctx.grid else way.length()
		after(i * 0.07, func() -> void: fx.lightning(at, at + way.normalized() * maxf(0.5, far), c, {"width": 0.07, "branches": 3}))
	for i: int in 5: # and it goes on spitting for a moment
		after(0.6 + i * 0.22, func() -> void: fx.crackle(at, 0.9, c, 4))
	fx.ring(foot, 22.0, c, 1.1)

func _process(dt: float) -> void:
	for i: int in range(_later.size() - 1, -1, -1):
		_later[i][0] -= dt
		if _later[i][0] <= 0.0:
			var what: Callable = _later[i][1]
			_later.remove_at(i)
			what.call()
	_spark -= dt
	if _spark <= 0.0 and ctx and ctx.camera:
		_spark = 0.09
		_charged()

## Shocked zombies carry small arcs, live water sends some up. The nearest few, picked anew every time so that all of them get their turn.
func _charged() -> void:
	var eye: Vector3 = ctx.camera.global_position
	var n: int = 0
	var most: int = maxi(1, roundi(ARCS * minf(1.0, Settings.fx_quality)))
	for id: int in ctx.zombies:
		var z: ZView = ctx.zombies[id]
		if z.status & SHOCKED and randf() < 0.55 and z.pos.distance_squared_to(eye) < 484.0:
			fx.crackle(z.pos + Vector3.UP * z.height * randf_range(0.3, 0.9), 0.42 * z.scale, VOLT, 2)
			n += 1
			if n >= most:
				return
	var ground: Variant = ctx.abilities.get("ground") if ctx.get("abilities") else null
	if ground == null:
		return
	for p: Variant in ground.patches.values():
		if p.kind == LIVE_WATER and n < most and randf() < 0.3 and (p.pos as Vector3).distance_squared_to(eye) < 324.0:
			n += 1
			var a: float = randf() * TAU
			fx.crackle(p.pos + Vector3(cos(a), 0.0, sin(a)) * p.r * sqrt(randf()) * 0.85 + Vector3.UP * 0.2, 0.5, VOLT, 2)
