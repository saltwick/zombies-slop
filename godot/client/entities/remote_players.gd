extends Node
## Keeps one body (RemotePlayer) per entry in ctx.players and hands it the events that concern it.

const HELP_REACH := 3.2               # m: whoever stands this close to somebody being helped up is the one who helps
const WIN_DANCE := 9.0

var ctx: Ctx
var cost: float = 0.0                 # ms of the last frame, all bodies together
var _help_t: float = 0.0

func setup(c: Ctx) -> void:
	ctx = c
	ctx.on("player_gone", func(e: Dictionary) -> void:
		if e["q"].body:
			e["q"].body.queue_free()
			e["q"].body = null)
	ctx.on("fire", func(e: Dictionary) -> void: _with(e, func(q: PView) -> void: q.fire_t = 1.0))
	ctx.on("slash", func(e: Dictionary) -> void: _with(e, func(q: PView) -> void: q.slash_t = 0.4))
	ctx.on("blade", func(e: Dictionary) -> void: _with(e, func(q: PView) -> void: q.slash_t = 0.5))
	ctx.on("nade", func(e: Dictionary) -> void: _with(e, func(q: PView) -> void: _body(q, func(b: PlayerBody) -> void: b.gesture("throw", 0.7))))
	ctx.on("blip", func(e: Dictionary) -> void: _with(e, func(q: PView) -> void: _body(q, func(b: PlayerBody) -> void: b.pop(9.0))))
	ctx.on("tp", func(e: Dictionary) -> void: _with(e, func(q: PView) -> void: _body(q, func(b: PlayerBody) -> void: b.pop(9.0))))
	ctx.on("revived", func(e: Dictionary) -> void: _with(e, func(q: PView) -> void: _body(q, func(b: PlayerBody) -> void: b.pop(5.0))))
	ctx.on("emote", func(e: Dictionary) -> void: _with(e, func(q: PView) -> void:
		q.emote = str(e.get("e", ""))
		q.emote_t = 4.0 if q.emote == "dance" else 1.6))
	ctx.on("win", func(e: Dictionary) -> void:
		for q: PView in ctx.players.values():
			q.emote = "victory"
			q.emote_t = float(e.get("dur", WIN_DANCE)))

func _with(e: Dictionary, fn: Callable) -> void:
	var q: PView = ctx.players.get(int(e.get("pid", -1)))
	if q:
		fn.call(q)

func _body(q: PView, fn: Callable) -> void:
	if q.body:
		fn.call((q.body as RemotePlayer).body)

func _process(dt: float) -> void:
	if ctx == null:
		return
	var t0: int = Time.get_ticks_usec()
	_help_t -= dt
	if _help_t <= 0.0:
		_help_t = 0.15
		_who_helps()
	for q: PView in ctx.players.values():
		if q.body == null:
			var b := RemotePlayer.new()
			b.setup(ctx, q)
			ctx.scene.add_child(b)
			q.body = b
		(q.body as RemotePlayer).update(dt)
	cost = (Time.get_ticks_usec() - t0) * 0.001

## The server says that somebody is being helped up, not by whom: it is the nearest one on their feet.
func _who_helps() -> void:
	for q: PView in ctx.players.values():
		_body(q, func(b: PlayerBody) -> void: b.reviving = false)
	for row: Dictionary in ctx.G.get("players", []):
		if not row.get("down", false) or float(row.get("rev", 0.0)) <= 0.0:
			continue
		var pid: int = int(row.get("id", -1))
		var at: Vector3 = ctx.player.pos if pid == ctx.my_id else (ctx.players[pid].pos if ctx.players.has(pid) else Vector3.INF)
		var best: PView = null
		var near: float = HELP_REACH
		for q: PView in ctx.players.values():
			if q.id != pid and q.flags & (int(E.F["DOWN"]) | int(E.F["DEAD"])) == 0 and q.pos.distance_to(at) < near:
				near = q.pos.distance_to(at)
				best = q
		if best and (pid == ctx.my_id or ctx.player.pos.distance_to(at) > near or ctx.players.has(ctx.my_id)):
			_body(best, func(b: PlayerBody) -> void: b.reviving = true)
