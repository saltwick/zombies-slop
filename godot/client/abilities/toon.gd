extends SpellSchool
## Toon: the rules of old chase cartoons. A shadow that grows, a whistle, and then something heavy; a mallet nobody could carry; a flag that says sorry;
## a hole you can throw. Everything squashes, bounces and overshoots, and big things leave big dents. All sizes come from the radius.

const PINK := Color("ff8be0")

class Drop:
	var node: Node3D
	var at: Vector3
	var r: float
	var high: float
	var secs: float
	var t: float = 0.0
	var what: String
	var down: bool = false
	var id: int = 0               # summon id when it stays as a decoy
	var stay: float = 0.55

class Punch:
	var glove: Node3D
	var coils: Array[Node3D] = []
	var o: Vector3
	var d: Vector3
	var far: float
	var t: float = 0.0
	var pid: int
	var hit: bool = false
	var hand: Vector3

## The giant mallet over somebody's shoulder.
class Swing:
	var node: Node3D
	var feet: Vector3
	var yaw: float
	var len: float
	var wide: float
	var secs: float
	var t: float = 0.0
	var hit: float = -1.0
	var own: bool = false

## A piano key on its way round the room.
class Ivory:
	var node: Node3D
	var pts: Array
	var far: float = 0.0
	var speed: float = 12.0
	var turn: float = 0.0
	var down: float = -1.0
	var due: float = 0.0
	var mine: bool = false

const TOON := SpellVfx.Pal8.TOON
const HOLE := SpellVfx.Pal8.HOLE
const WIND_UP := 0.18            # seconds the hand shakes the die, whatever comes
const SIZE := {"anvil": 2.1, "piano": 1.5, "safe": 1.5, "fridge": 1.35, "cow": 1.45}
const COILS := 14

var my_hole := Vector3.INF
var _drops: Array[Drop] = []
var _swings: Array[Swing] = []
var _keys: Array[Ivory] = []
var _waits: Array[SpellShow] = []     # mine, the die is still in the air
var _flags: Array = []                # over other people's hands: [prop, player, seconds left]
var _pulls: Dictionary = {}           # hole id -> {pos, r, reach, end, whirl, floor, loop, due}
var _punches: Array[Punch] = []
var _exit: MeshInstance3D = null
var _exit_id: int = 0

func ready_up() -> void:
	ctx.on("rain", func(e: Dictionary) -> void: _plop(e.get("pos", Vector3.INF)))
	ctx.on("surf", _on_surf)
	ctx.on("fall", _on_fall)

func begin(s: SpellShow) -> void:
	match s.spell:
		"anvil":
			if s.mine:
				ab.sound("anvil_cast")
				if not s.free:
					ab.marks.warn(s.at, s.n("r"), SpellMarks.SHADOW, PINK, s.n("delay", 0.7) + 0.1)
					s.bag["told"] = true
		"toon_trouble":
			if s.mine and not s.free:
				ab.sound("toon_trouble_cast")
				s.bag["held"] = false
				ab.busy(s, false)
				_waits.append(s)
		"pocket_hole":
			if s.mine:
				ab.sound("pocket_hole_cast")
				if not s.free:
					my_hole = s.at
		"boxing_glove":
			if s.mine:
				ab.sound("boxing_glove_cast")
				ctx.player.kick(1.2)
			_punch(s)

func confirmed(s: SpellShow, _e: Dictionary) -> void:
	if s.spell == "pocket_hole":
		ab.link = s.n("link", 5.0)

func refused(s: SpellShow, why: String) -> void:
	super(s, why)
	_waits.erase(s)
	if s.spell == "pocket_hole":
		my_hole = Vector3.INF

func heard(s: SpellShow, e: Dictionary) -> void:
	match [str(e.get("spell", s.spell if s else "")), str(e.get("a", ""))]:
		["toon_trouble", "roll"]: _roll(s, e)
		["toon_trouble", "land"]:
			if str(e.get("what", "")) == "mallet":
				_bonk(e)
			else:
				_land(e)
		["toon_trouble", "keys"]: _fly_keys(e)
		["toon_trouble", "end"]: pass
		["anvil", "tell"]: _fall(s, e)
		["anvil", "land"]: _land(e)
		["pocket_hole", "exit"]:
			_poof(e["pos"], 1.2, ab.mine(e))
			ab.sound("pocket_hole_impact", e["pos"], 0.7)
			if ab.mine(e):
				ab.link = 0.0
		["pocket_hole", "pop"]: _through(e)
		["boxing_glove", "land"]: _glove_lands(s, e)

# ---- Toon Trouble ----
## The host has decided. The hand has shaken the die long enough or goes on until it has; what falls does not wait for it.
func _roll(s: SpellShow, e: Dictionary) -> void:
	var what: String = str(e.get("what", "anvil"))
	if s and s.mine and not s.free:
		_waits.erase(s)
		ab.vfx.later(maxf(0.0, WIND_UP - s.t), func() -> void:
			ab.done(s)
			ab.hand.cast("toon_" + ("anvil" if what == "piano" else what)))
	var mine: bool = ab.mine(e)
	match what:
		"mallet":
			var w := Swing.new()
			w.node = ab.props.take("mallet")
			w.feet = e["pos"]
			w.yaw = float(e["yaw"])
			w.len = float(e["len"])
			w.wide = float(e["width"])
			w.secs = maxf(0.12, float(e["secs"]))
			w.own = mine and not ctx.player.free_cam
			w.node.visible = false
			_swings.append(w)
			ab.sound("toon_swing", w.feet + Vector3.UP * 1.5 if not mine else Vector3.INF)
		"fizzle":
			ab.vfx.later(maxf(0.0, WIND_UP - (s.t if s else 1.0)), _sorry.bind(s, int(e.get("pid", 0)), float(e.get("secs", 1.2)), mine))
		_:
			e["what"] = what
			_fall(s, e)

func _sorry(s: SpellShow, pid: int, secs: float, mine: bool) -> void:
	var own: bool = mine and not ctx.player.free_cam
	var at: Vector3 = ab.hand_at(pid)
	if not at.is_finite():
		return
	ab.vfx.whose(mine)
	ab.vfx.smoke(at, 0.22 if own else 0.4, Color("8d8794"), 6.0, 0.9, 0.05)
	ab.vfx.stars(at, 0.35, TOON, 4.0, 0.03 if own else 0.07)
	ab.sound("toon_fizzle", Vector3.INF if own else at)
	if not own:
		var f: Node3D = ab.props.take("flag")
		_flags.append([f, pid, secs])
	for i: int in 4: # the tune sinks to the floor
		ab.vfx.later(0.05 + i * 0.26, func() -> void:
			var h: Vector3 = ab.hand_at(pid)
			if h.is_finite():
				ab.vfx.bit(SpellVfx.NOTE, HOLE, h + Vector3.UP * (0.1 if own else 0.35), Vector3(randf_range(-0.2, 0.5), 0.55 - 0.12 * i, 0).rotated(Vector3.UP, ctx.player.yaw), 0.05 if own else 0.13, 0.06 if own else 0.15, 1.1, -0.9, 0.8, 1.0, Color(0.8, 0.85, 1.2), 1.0))

# ---- BONK ----
func _run_swings(dt: float) -> void:
	var i: int = _swings.size() - 1
	while i >= 0:
		var w: Swing = _swings[i]
		w.t += dt
		var n: Node3D = w.node
		n.visible = true
		var b := Basis(Vector3.UP, w.yaw)
		var reach: float = w.len * 0.64                         # from the hands to the middle of the head
		var k: float = clampf(w.t / w.secs, 0.0, 1.0)
		var lift: float = k * k * k                               # it hangs behind the shoulder, then there is no holding it
		var tilt: float = lerpf(1.25, -PI * 0.5, lift)            # +back, -down in front
		var grow: float = lerpf(0.55, 1.0, smooth(k * 1.4))
		var fat: float = w.wide / 0.57 / reach                    # the head is as wide as what it hits
		var root: Vector3 = w.feet + b * Vector3(0.75 if w.own else 0.35, lerpf(1.45, 0.55, lift), 0.35)
		var size := Vector3(reach * fat, reach, reach * fat * 0.8) * grow
		if w.hit >= 0.0 or w.t > w.secs + 0.35:
			if w.hit < 0.0:
				w.hit = 0.0
			w.hit += dt
			var q: float = 1.0 - 0.45 * exp(-w.hit * 10.0) * cos(w.hit * 34.0)
			var out: float = 1.0 - smooth((w.hit - 0.26) / 0.13)
			tilt = -PI * 0.5 + 0.10 * absf(sin(w.hit * 14.0)) * exp(-w.hit * 6.0)
			size = Vector3(size.x * (1.6 - 0.6 * q), size.y, size.z * q) * maxf(0.01, out)
			if w.hit > 0.39:
				ab.vfx.stars(w.feet + b * Vector3(0, 0.8, -w.len * 0.6), w.wide * 0.35, TOON, 6.0, 0.14)
				ab.vfx.smoke(w.feet + b * Vector3(0, 0.8, -w.len * 0.6), w.wide * 0.3, Color("efe4d2"), 5.0, 0.6, 0.02)
				ab.props.give(n)
				_swings.remove_at(i)
				i -= 1
				continue
		n.transform = Transform3D(b * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(size), root)
		i -= 1

func _bonk(e: Dictionary) -> void:
	var feet: Vector3 = e["pos"]
	var len: float = float(e["len"])
	var wide: float = float(e["width"])
	var f: Vector3 = AbilityRules.look(float(e["yaw"]), 0.0)
	for w: Swing in _swings:
		if w.hit < 0.0 and w.feet.distance_to(feet) < 1.0:
			w.hit = 0.0
			break
	var at: Vector3 = feet + f * len * 0.64
	at.y = ctx.grid.floor_at(at + Vector3.UP * 0.8)
	_dent(at, wide * 0.62, ab.mine(e), Data.text("spells.bonk"))
	ab.sound("toon_bonk", at)
	ab.shake(at, 0.75, 18.0)

## Something very heavy has arrived: the floor gives, everything jumps, stars.
func _dent(at: Vector3, r: float, mine: bool, word: String) -> void:
	var v: SpellVfx = ab.vfx
	v.whose(mine)
	v.mark(SpellVfx.Mark.CRACK, TOON, at, r * 1.25, 7.0, Vector3.UP, Color(0.0, 0.0, 0.0))
	v.mark(SpellVfx.Mark.FRONT, TOON, at, r * 1.5, 0.42, Vector3.UP, Color.WHITE)
	v.dust(at + Vector3.UP * 0.1, r * 1.05, Color("dccbb0"), 11.0 + 3.0 * r)
	v.smoke(at + Vector3.UP * 0.3, r * 0.45, Color("cdbca2"), 3.0 + r, 0.9, 0.05)
	v.chips(at + Vector3.UP * 0.1, r * 1.3, Color("8a6248"), 8.0 + 4.0 * r, 0.09 + 0.012 * r)
	v.stars(at + Vector3.UP * 0.8, r * 0.9, TOON, 6.0 + 2.5 * r, 0.15 + 0.012 * r)
	v.lamp(at + Vector3.UP * 1.2, TOON, 2.2, r * 3.0, 0.22, 1.5)
	ab.words.say(at + Vector3.UP * (1.9 + r * 0.3), word, Color("fff6dc"), 1.1 + 0.08 * r, 0.7, "", PINK)

## A puff of pink where a hole opens or lets somebody out.
func _poof(at: Vector3, r: float, mine: bool = true) -> void:
	ab.vfx.whose(mine)
	ab.vfx.mark(SpellVfx.Mark.FRONT, TOON, at, r * 1.2, 0.4)
	ab.vfx.smoke(at + Vector3.UP * 0.25, r * 0.5, Color("e8a8d4"), 5.0, 0.7, 0.03)
	ab.vfx.stars(at + Vector3.UP * 0.4, r * 0.7, TOON, 6.0, 0.10)

# ---- what falls ----
func _fall(s: SpellShow, e: Dictionary) -> void:
	var d := Drop.new()
	d.what = str(e.get("what", "anvil"))
	d.node = ab.props.take(d.what)
	d.node.visible = false
	d.at = e["pos"]
	d.r = float(e["r"])
	d.high = clampf(float(e.get("height", 8.0)) - 1.0, 2.0, 22.0)
	d.secs = float(e["secs"])
	_drops.append(d)
	if not (s and s.bag.get("told", false)) or d.what == "piano": # a piano is wider than the shadow I guessed
		ab.marks.warn(d.at, d.r, SpellMarks.SHADOW, PINK, d.secs + 0.05)
	if d.secs > 0.5:
		ab.sound("toon_fall", d.at + Vector3.UP * 2.0, 0.9, 0.7 / d.secs)

func _land(e: Dictionary) -> void:
	var at: Vector3 = e["pos"]
	var r: float = float(e["r"])
	for d: Drop in _drops:
		if not d.down and d.at.distance_to(at) < 0.5:
			d.down = true
			d.t = 0.0
			break
	var what: String = str(e.get("what", "anvil"))
	_dent(at, r * 0.85, ab.mine(e), Data.text("spells.clang" if what == "anvil" else "spells.bonk"))
	if what == "piano":
		for i: int in 7:
			ab.vfx.bit(SpellVfx.NOTE, i % 5 if i % 5 != 1 else 7, at + Vector3.UP * 1.2, Vector3(randf_range(-3, 3), randf_range(2, 5), randf_range(-3, 3)), 0.22, 0.26, randf_range(1.0, 1.6), -2.0, 1.6, 1.0, Color.WHITE, 1.0)
		ab.vfx.chips(at + Vector3.UP * 0.6, r * 1.4, Color("5a2f22"), 26.0, 0.17, 0.0, 2.4)
	ab.sound({"anvil": "toon_clang", "piano": "toon_piano"}.get(what, "heavy_things_impact"), at)
	ab.shake(at, minf(1.0, 0.45 + 0.09 * r), 14.0 + r * 1.5)

# ---- the keys of the piano ----
func _fly_keys(e: Dictionary) -> void:
	var i: int = 0
	for pts: Array in e.get("keys", []):
		if pts.size() < 2:
			continue
		var k := Ivory.new()
		k.node = ab.props.take("key_b" if i % 5 in [1, 3] else "key_w")
		k.pts = pts
		k.speed = float(e.get("speed", 12.0))
		k.turn = randf() * TAU
		k.mine = ab.mine(e)
		_keys.append(k)
		i += 1

func _run_keys(dt: float) -> void:
	var i: int = _keys.size() - 1
	while i >= 0:
		var k: Ivory = _keys[i]
		if k.down >= 0.0: # lies where it fell for a moment
			k.down += dt
			k.node.scale = Vector3.ONE * maxf(0.01, 1.0 - smooth((k.down - 1.4) / 0.3))
			if k.down > 1.7:
				ab.props.give(k.node)
				_keys.remove_at(i)
			i -= 1
			continue
		var was: float = k.far
		k.far += k.speed * dt
		var left: float = k.far
		var at: Vector3 = k.pts[-1]
		var over: bool = true
		var bounced: bool = false
		var run: float = 0.0
		for q: int in k.pts.size() - 1:
			var a: Vector3 = k.pts[q]
			var b: Vector3 = k.pts[q + 1]
			var l: float = a.distance_to(b)
			if q > 0 and was < run and k.far >= run:
				bounced = true
			run += l
			if left <= l:
				at = a.lerp(b, left / maxf(l, 0.001))
				over = false
				break
			left -= l
		k.turn += dt * 13.0
		var y: float = ctx.grid.floor_at(at)
		if over:
			k.down = 0.0
			k.node.transform = Transform3D(Basis(Vector3.UP, k.turn), Vector3(at.x, y + 0.06, at.z))
			i -= 1
			continue
		at.y += 0.45 * absf(sin(k.far * 0.9)) - 0.15
		k.node.transform = Transform3D(Basis(Vector3(0.3, 1.0, 0.2).normalized(), k.turn) * Basis(Vector3.RIGHT, k.turn * 0.6), at)
		if ab.vfx.near(at, 40.0):
			ab.vfx.whose(k.mine)
			k.due -= k.speed * dt
			if k.due <= 0.0:
				k.due = 1.1
				ab.vfx.bit(SpellVfx.NOTE, [4, 3, 7, 6][i % 4], at + Vector3.UP * 0.1, Vector3(0, 0.9, 0) + SpellVfx._ball() * 0.4, 0.13, 0.17, 0.8, 0.0, 1.0, 1.0, Color.WHITE, 1.0)
			if bounced:
				ab.vfx.stars(at, 0.5, TOON, 5.0, 0.09)
				ab.sound("toon_key", at, 0.7, [0.75, 0.84, 1.0, 1.12, 1.26, 1.5][randi() % 6])
		i -= 1

## The cow stays and moos at them: its picture is the cow that just fell, not a cut-out. True = this one is mine.
func cow_stays(id: int, at: Vector3, secs: float) -> bool:
	for d: Drop in _drops:
		if d.what == "cow" and d.at.distance_to(at) < 1.2 and d.id == 0:
			d.id = id
			d.stay = secs
			return true
	return false

func cow_end(id: int) -> void:
	for d: Drop in _drops:
		if d.id == id and id != 0:
			d.stay = minf(d.stay, d.t + 0.2)

func _run_drops(dt: float) -> void:
	var i: int = _drops.size() - 1
	while i >= 0:
		var d: Drop = _drops[i]
		d.t += dt
		var n: Node3D = d.node
		var size: float = minf(5.0, d.r * 0.82) if d.what == "anvil" else (minf(3.4, d.r * 0.5) if d.what == "piano" else SIZE.get(d.what, 1.5))
		if not d.down:
			var left: float = d.secs - d.t
			var fall: float = 0.42                      # seconds of it that can be seen
			var k: float = clampf(1.0 - left / fall, 0.0, 1.0)
			n.visible = left < fall
			n.position = d.at + Vector3.UP * d.high * (1.0 - k * k)
			n.scale = Vector3(0.88, 1.18, 0.88) * size
			n.rotation = Vector3(0.0, d.at.x, 0.12 * sin(d.t * 22.0) * (1.0 - k))
			if left < -0.4: # the word that it landed never came
				d.down = true
				d.t = 0.0
		else:
			var q: float = 1.0 - 0.55 * exp(-d.t * 9.0) * cos(d.t * 30.0)
			var out: float = smooth((d.stay - d.t) / 0.16)
			n.visible = true
			n.position = d.at
			n.scale = Vector3(2.0 - q, q, 2.0 - q).clampf(0.4, 1.7) * size * maxf(0.01, out)
			n.rotation = Vector3(0.0, d.at.x, 0.05 * sin(ab.clock * 4.0) if d.id != 0 else 0.0)
			if d.t >= d.stay:
				ab.vfx.stars(d.at + Vector3.UP * 0.6, d.r * 0.4, TOON, 6.0, 0.12)
				ab.vfx.smoke(d.at + Vector3.UP * 0.6, d.r * 0.4, Color("efe4d2"), 5.0, 0.6, 0.02)
				ab.props.give(n)
				_drops.remove_at(i)
		i -= 1

# ---- Pocket Hole ----
func _plop(at: Vector3) -> void:
	if at.is_finite() and at.distance_to(ctx.camera.global_position) < 40.0:
		ab.vfx.whose(false)
		ab.vfx.mark(SpellVfx.Mark.FRONT, TOON, at, 1.0, 0.3)
		ab.vfx.dust(at + Vector3.UP * 0.1, 0.6, Color("dccbb0"), 5.0)
		ab.sound("pocket_hole_end", at, 0.6, randf_range(0.9, 1.2))

## One of them is over the hole. A row of them goes in one after another, so each only gets a small sign.
func _on_fall(e: Dictionary) -> void:
	var at: Vector3 = e.get("pos", Vector3.INF)
	if not ab.vfx.near(at, 40.0):
		return
	if e.get("stuck", false): # too fat: one leg goes in
		_plop(at)
		return
	ab.vfx.later(0.44, func() -> void:
		ab.vfx.whose(false)
		ab.vfx.dust(at + Vector3.UP * 0.1, 0.5, Color("dccbb0"), 3.0)
		ab.sound("pocket_hole_end", at, 0.5, randf_range(0.9, 1.25)))

func _through(e: Dictionary) -> void:
	var to: Vector3 = e["pos"]
	var from: Vector3 = e.get("from", to)
	_poof(from, 1.2, ab.mine(e))
	_poof(to, 1.5, ab.mine(e))
	ab.words.say(to + Vector3.UP * 2.4, Data.text("spells.boing"), PINK, 0.8, 0.6)
	ab.sound("pocket_hole_impact", to)
	if ab.mine(e):
		ctx.player.mover.launch(Vector3(0.0, float(e.get("up", 6.0)), 0.0))
		ctx.player.rig.fov += 8.0 * float(ctx.setting("shake"))

## The way out keeps its mark as long as the hole is there; one hole at a time is enough for the eye, the nearest.
func _show_exit() -> void:
	var best: GroundView.Patch = null
	var least: float = 40.0
	for p: GroundView.Patch in ab.ground.patches.values():
		if p.kind == 6 and p.exit.is_finite():
			var d: float = minf(p.exit.distance_to(ctx.player.pos), p.pos.distance_to(ctx.player.pos))
			if d < least:
				least = d
				best = p
	if best == null:
		if _exit:
			ab.marks.give(_exit)
			_exit = null
			my_hole = Vector3.INF
		return
	if _exit == null:
		_exit = ab.marks.take()
	ab.marks.put(_exit, best.exit, 0.85, SpellMarks.EXIT, PINK, 1.0, ab.clock * 0.8)

# ---- the vortex: a hole that is hungry ----
func _on_surf(e: Dictionary) -> void:
	match str(e.get("a", "")):
		"add":
			if str(e.get("kind", "")) == "hole":
				_open(e)
		"morph":
			_shut(int(e.get("id", 0)))
		"end":
			for id: Variant in e.get("ids", []):
				_shut(int(id))
		"list":
			for id: int in _pulls.keys():
				_shut(id)
			for row: Dictionary in e.get("list", []):
				if str(row.get("kind", "")) == "hole":
					_open(row)

func _open(e: Dictionary) -> void:
	var id: int = int(e.get("id", 0))
	if _pulls.has(id):
		return
	var at: Vector3 = e["pos"]
	var r: float = float(e.get("r", 1.7))
	var reach: float = float(e.get("pull", 0.0))
	var ttl: float = float(e.get("ttl", 7.0))
	var q: Dictionary = {"pos": at, "r": r, "reach": reach, "end": ab.clock + ttl, "due": 0.0, "mine": int(e.get("by", 0)) == ctx.my_id, "loop": 0}
	if reach > 0.0:
		q["whirl"] = ab.looks.column(at + Vector3.UP * 0.05, 2.7, r * 1.75, 3, ttl, HOLE, 1.7)
		q["floor"] = ab.looks.swirl(at, reach, ttl, HOLE)
		q["loop"] = ab.loop("vortex_loop", at, 0.9)
		ab.sound("vortex_open", at)
	_pulls[id] = q
	if ab.vfx.near(at):
		ab.vfx.whose(q["mine"])
		_poof(at, r, q["mine"])
		ab.vfx.chips(at + Vector3.UP * 0.2, r, Color("b04a8c"), 7.0, 0.08, 0.4)

func _shut(id: int) -> void:
	if not _pulls.has(id):
		return
	var q: Dictionary = _pulls[id]
	_pulls.erase(id)
	ab.loop_end(q["loop"])
	for part: String in ["whirl", "floor"]:
		var t: SpellLooks.Thing = q.get(part)
		if t and t.life - t.t > 0.35:
			t.life = t.t + 0.35
			(t.node as GeometryInstance3D).set_instance_shader_parameter("life", t.life)
	ab.vfx.whose(q["mine"])
	ab.vfx.stars(q["pos"] + Vector3.UP * 0.2, float(q["r"]) * 0.7, TOON, 7.0, 0.1)

func _run_pulls(dt: float) -> void:
	for id: int in _pulls.keys():
		var q: Dictionary = _pulls[id]
		if ab.clock > float(q["end"]) + 0.5:
			_shut(id)
			continue
		var at: Vector3 = q["pos"]
		if not ab.vfx.near(at, 40.0):
			continue
		q["due"] = float(q["due"]) - dt
		if float(q["due"]) > 0.0:
			continue
		ab.vfx.whose(q["mine"])
		var a: float = randf() * TAU
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x)
		if float(q["reach"]) <= 0.0: # an ordinary one only breathes a little
			q["due"] = 0.14
			ab.vfx.bit(SpellVfx.WISP, TOON, at + out * float(q["r"]) * randf_range(0.7, 0.98), side * 0.8 + Vector3.UP * 0.7, 0.07, 0.15, 0.8, 0.2, 0.8, 1.6, Color.WHITE, 0.3)
			continue
		q["due"] = 0.022 / maxf(0.4, ab.vfx.many)
		var far: float = randf_range(0.45, 1.0) * float(q["reach"])
		var from: Vector3 = at + out * far
		from.y = ctx.grid.floor_at(from + Vector3.UP * 0.6) + randf_range(0.05, 0.9)
		var secs: float = 0.35 + far * 0.10
		var v: Vector3 = (-out * far * 1.05 + side * far * 0.55) / secs
		var what: float = randf()
		if what < 0.5:
			ab.vfx.bit(SpellVfx.WISP, HOLE, from, v, 0.16, 0.07, secs, 0.0, 0.15, 2.6, Color.WHITE, 0.35)
		elif what < 0.8:
			ab.vfx.bit(SpellVfx.SMOKE, 0, from, v, 0.10, 0.34, secs, 0.0, 0.15, 1.0, Color(0.42, 0.34, 0.40, 0.42), 1.0)
		else:
			ab.vfx.bit(SpellVfx.SPARK, TOON, from, v * 1.1, 0.035, 0.02, secs, 0.0, 0.1, 3.0, Color.WHITE, 0.4)

# ---- Long Arm of the Lol ----
const BIG := 2.2 # as wide as what it hits

func _punch(s: SpellShow) -> void:
	var p := Punch.new()
	p.pid = s.pid
	p.glove = ab.props.take("glove")
	for i: int in COILS:
		p.coils.append(ab.props.take("coil"))
	p.d = s.d if absf(s.d.y) < 0.9 else s.flat()
	p.o = s.o - Vector3.UP * 0.5
	p.far = ctx.grid.ray(p.o, p.d, s.n("range", 14.0))
	p.hit = false
	s.bag["punch"] = p
	_punches.append(p)

func _glove_lands(s: SpellShow, e: Dictionary) -> void:
	var at: Vector3 = e["pos"]
	var wall: bool = e.get("wall", false)
	if s and s.bag.has("punch"):
		(s.bag["punch"] as Punch).hit = true
	if wall or int(e.get("n", 0)) > 0:
		ab.words.say(at + Vector3.UP * 0.9, Data.text("spells.bonk"), Color("fff6dc"), 1.0, 0.6, "", Color("e23a4e"))
		ctx.fx.ring(at, 1.6, Color("fff6dc"), 0.3)
	if wall:
		ctx.fx.smoke(at, Color("d9cbb4"), 5, 0.6, 0.5)
	ab.sound("boxing_glove_impact", at)
	ab.shake(at, 0.35, 16.0)

func _run_punches(dt: float) -> void:
	var i: int = _punches.size() - 1
	while i >= 0:
		var p: Punch = _punches[i]
		p.t += dt
		var out: float = p.t / 0.35
		var reach: float
		if out < 1.0:
			reach = minf(p.far, 14.0 * out)
		else: # wobbles at the end of the spring, then back into the box
			var w: float = p.t - 0.35
			reach = p.far * (1.0 - smooth((w - 0.12) / 0.3)) + sin(w * 60.0) * 0.25 * exp(-w * 14.0)
		if p.t > 0.8:
			ab.props.give(p.glove)
			for c: Node3D in p.coils:
				ab.props.give(c)
			_punches.remove_at(i)
			i -= 1
			continue
		var hand: Vector3 = ab.hand_at(p.pid)
		if hand.is_finite():
			p.hand = hand
		var tip: Vector3 = p.o + p.d * maxf(0.4, reach - 0.35)
		var way: Vector3 = tip - p.hand
		var l: float = maxf(0.05, way.length())
		var b := Basis.looking_at(way / l, Vector3.UP if absf(way.y / l) < 0.98 else Vector3.RIGHT)
		var size: float = BIG * (0.25 + 0.75 * smooth(p.t / 0.16)) * (1.0 - 0.7 * smooth((p.t - 0.55) / 0.22))
		var squash: float = exp(-maxf(0.0, p.t - 0.35) * 16.0) * (1.0 if out >= 1.0 else 0.0)
		p.glove.position = tip
		p.glove.basis = b * Basis.from_scale(Vector3(1.0 + 0.35 * squash, 1.0 + 0.35 * squash, 1.0 - 0.4 * squash) * size)
		for k: int in COILS: # rings of the spring, closer together near the hand
			var u: float = (k + 0.5) / COILS
			var c: Node3D = p.coils[k]
			c.position = p.hand + way * u + b.y * sin(u * 9.0 + p.t * 40.0) * 0.06 * exp(-p.t * 4.0)
			var cr: float = lerpf(0.05, 0.4, u) * (size / BIG)
			c.basis = b * Basis(Vector3.RIGHT, 0.35 if k % 2 else -0.35) * Basis.from_scale(Vector3(cr, cr, cr))
		i -= 1

func tick(dt: float) -> void:
	_run_swings(dt)
	_run_keys(dt)
	_run_pulls(dt)
	for s: SpellShow in _waits.duplicate(): # the word never came
		if s.t > 2.5 or s.over:
			_waits.erase(s)
			ab.done(s)
	var i: int = _flags.size() - 1
	while i >= 0:
		var f: Array = _flags[i]
		f[2] -= dt
		var h: Vector3 = ab.hand_at(f[1])
		if f[2] <= 0.0 or not h.is_finite():
			ab.props.give(f[0])
			_flags.remove_at(i)
		else:
			(f[0] as Node3D).transform = Transform3D(Basis(Vector3.UP, ab.yaw_of(f[1])).scaled(Vector3.ONE * 3.2 * minf(1.0, f[2] * 6.0)), h)
		i -= 1
	_run_drops(dt)
	_run_punches(dt)
	_show_exit()

func reset() -> void:
	for w: Swing in _swings:
		ab.props.give(w.node)
	_swings.clear()
	for k: Ivory in _keys:
		ab.props.give(k.node)
	_keys.clear()
	for f: Array in _flags:
		ab.props.give(f[0])
	_flags.clear()
	_waits.clear()
	for id: int in _pulls.keys():
		_shut(id)
	for d: Drop in _drops:
		ab.props.give(d.node)
	_drops.clear()
	for p: Punch in _punches:
		ab.props.give(p.glove)
		for c: Node3D in p.coils:
			ab.props.give(c)
	_punches.clear()
	ab.marks.give(_exit)
	_exit = null
	my_hole = Vector3.INF
