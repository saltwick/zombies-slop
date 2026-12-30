class_name SurgeView
extends Node3D
## The show of the rooms that clear themselves: alarm, wave, steam, and what they do to me. The host decides (sim/surges.gd), this follows its events, also when I come in late.

const AMBER := Color("#ffb03a")

class Show:
	extends RefCounted
	var z: SurgeZone
	var a: String = ""                 # warn, go, "" = nothing on
	var at: float = 0.0                # ctx.time when this began
	var by: int = 0
	var ride: SurgeRide
	var wave: WaveMesh
	var steam: SteamView
	var roar: int = 0
	var was_hit: bool = false
	var drained: bool = false

var ctx: Ctx
var shows: Array[Show] = []
var dive: DiveOverlay
var _lamps: Array[OmniLight3D] = []
var _under: int = 0
var _washing: bool = false

func setup(c: Ctx) -> void:
	ctx = c
	name = "SurgeView"
	for z: SurgeZone in SurgeZone.all(ctx.grid):
		var s := Show.new()
		s.z = z
		if str(z.row["shape"]) == "wave":
			s.wave = WaveMesh.of(ctx, z)
			add_child(s.wave)
		else:
			s.steam = SteamView.of(ctx, z)
			add_child(s.steam)
		shows.append(s)
	if shows.is_empty():
		set_process(false)
		return
	dive = DiveOverlay.new()
	add_child(dive)
	for i: int in 2:
		var l := OmniLight3D.new()
		l.light_color = AMBER
		l.visible = false
		add_child(l)
		_lamps.append(l)
	ctx.on("surge", _on_surge)
	ctx.on("welcome", func(_e: Dictionary) -> void: _all_off())
	ctx.on("phase", func(_e: Dictionary) -> void: _all_off())

func _all_off() -> void:
	for s: Show in shows:
		s.a = ""
		s.by = 0
		s.ride = null
		if s.wave:
			s.wave.visible = false
	_dry()

func _on_surge(e: Dictionary) -> void:
	for s: Show in shows:
		if s.z.id == str(e.get("id", "")):
			_begin(s, str(e["a"]), float(e.get("dur", 0.0)), e)

func _begin(s: Show, a: String, ago: float, e: Dictionary) -> void:
	var what: String = str(s.z.item["surge"])
	var button: Vector3 = s.z.item["pos"] + Vector3.UP * 1.4
	s.at = ctx.time - ago
	s.a = a if a != "end" else ""
	match a:
		"warn":
			s.by = int(e.get("pid", 0))
			if ago < 0.3:
				ctx.sound("wave_alarm" if s.wave else "steam_warn", {"pos": s.z.point(s.z.long * 0.5, 0.5) + Vector3.UP * 2.5 if s.wave else s.steam.stove + Vector3.UP})
			if _near(s) and ctx.hud:
				ctx.hud.announce(Data.text("surge_%s_warn" % what), Data.text("surge_%s_warn_sub" % what), AMBER, 2.0)
		"go":
			s.by = int(e.get("pid", 0))
			s.ride = SurgeRide.new()
			s.was_hit = false
			s.drained = false
			if ago < 0.5:
				s.roar = ctx.audio.play("wave_roar" if s.wave else "steam_blow", {"pos": s.z.point(0.0, 0.5) + Vector3.UP * 2.0 if s.wave else s.steam.stove + Vector3.UP}) if ctx.audio else 0
		"end":
			s.ride = null
			_dry()
			var n: int = int(e.get("n", 0))
			if s.by > 0 and ctx.hud:
				ctx.hud.feed([{"icon": "power"}, _name(s.by), Data.text("surge_%s_%s" % [what, "end" if n > 0 else "none"], {"n": n})])

func _name(pid: int) -> Array:
	var row: Dictionary = ctx.row(pid)
	return [str(row.get("name", "")), E.COLORS[clampi(int(row.get("color", 0)), 0, E.COLORS.size() - 1)]]

func _near(s: Show) -> bool:
	return s.z.rect.grow(4.0).has_point(Vector2(ctx.player.pos.x, ctx.player.pos.z)) and absf(ctx.player.pos.y - s.z.y) < 6.0

## Out of the water: nothing pulls, nothing is muffled.
func _dry() -> void:
	if _washing:
		_washing = false
		ctx.player.mover.extra.wash = Vector2.ZERO
	dive.water = 0.0
	if _under != 0 and ctx.audio:
		ctx.audio.stop(_under, true)
	_under = 0

func _process(dt: float) -> void:
	var lit: Show = null
	dive.steam = 0.0
	for s: Show in shows:
		var t: float = ctx.time - s.at
		if s.wave:
			if s.a == "go":
				_wave(s, t, dt)
			elif s.wave.visible:
				s.wave.visible = false
		elif s.a != "" or s.steam.thick > 0.0:
			s.steam.steam(s.a, t, dt)
			if s.z.holds(ctx.player.eye_pos(), 3.4) and not ctx.player.dead:
				dive.steam = maxf(dive.steam, s.steam.thick)
		if s.a == "warn" or s.a == "go" and s.wave:
			lit = s
	_lights(lit)

func _wave(s: Show, t: float, dt: float) -> void:
	s.wave.roll(t, dt)
	var front: float = t * float(s.z.row["speed"])
	if s.roar != 0 and ctx.audio:
		ctx.audio.move(s.roar, s.z.point(minf(front, s.z.long), 0.5) + Vector3.UP * 2.0)
	if not s.drained and front > s.z.long:
		s.drained = true
		ctx.sound("wave_drain", {"pos": s.z.point(s.z.long * 0.6, 0.5)})
	var p: Player = ctx.player
	if s.ride == null or p.dead:
		_dry()
		return
	var me: Dictionary = s.z.row["me"]
	s.ride.step(s.z, p.pos, t, dt, p.rig.eye)
	if s.ride.hit and not s.was_hit:
		s.was_hit = true
		p.rig.shake(float(me["shake"]))
		p.rig.roll += float(me["roll"]) * (1.0 if randf() < 0.5 else -1.0) * float(Settings.value("shake"))
		ctx.sound("splash_big", {"pos": p.pos})
	_washing = _washing or s.ride.pull != Vector2.ZERO
	if _washing:
		p.mover.extra.wash = s.ride.pull
		var share: float = s.ride.pull.length() / float(me["drag"])
		p.yaw = wrapf(p.yaw + sin(t * 4.0) * float(me["turn"]) * share * dt * float(Settings.value("shake")), -PI, PI)
	dive.water = 1.0 if s.ride.wet else 0.0
	if s.ride.wet and _under == 0 and ctx.audio:
		_under = ctx.audio.loop("wave_under", {})
	elif not s.ride.wet and _under != 0:
		ctx.audio.stop(_under, true)
		_under = 0

## Slow amber sweeps, not a strobe: two a second at most, softer with the flash setting.
func _lights(s: Show) -> void:
	for i: int in _lamps.size():
		var l: OmniLight3D = _lamps[i]
		l.visible = s != null and float(Settings.value("flashes")) > 0.01
		if not l.visible:
			continue
		l.position = s.z.item["pos"] + Vector3.UP * 2.4 if i == 0 else s.z.point(s.z.long * 0.5, 0.5) + Vector3.UP * (5.0 if s.wave else 2.4)
		l.omni_range = 9.0 if i == 0 or s.steam else 24.0
		l.light_energy = (1.2 + sin(ctx.time * 9.0 + i * PI)) * (1.6 if i == 0 or s.steam else 2.6) * float(Settings.value("flashes"))
