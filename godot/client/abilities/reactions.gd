class_name SpellReactions
extends RefCounted
## When two things meet: one clear moment with its name over it, and below it what met what, so everybody near learns the table by playing.
## Looks per reaction in LOOKS; names in data/reactions.json; the elements' names in data/strings/spells.json.

const REACH := 34.0
## colour, second colour, how: steam bolt frost flame light geyser bang dome shards paper splash
const LOOKS := {
	"steam_bath": ["eaf7ff", "ff8a3c", "steam"], "ice_on_fire": ["eaf7ff", "6fdcf2", "steam"],
	"live_water": ["ffe14a", "4aa8ff", "bolt"], "overcharge": ["ffe14a", "4aa8ff", "bolt"],
	"big_freeze": ["bff1ff", "4aa8ff", "frost"], "water_on_ice": ["bff1ff", "4aa8ff", "frost"], "freeze_live": ["bff1ff", "ffe14a", "frost"],
	"splash": ["cfeeff", "4aa8ff", "splash"],
	"fanned_flames": ["ff9a3c", "ffe14a", "flame"], "holy_fire": ["ffe9a0", "ff8a3c", "light"], "fire_on_holy": ["ffe9a0", "ff8a3c", "light"],
	"hole_geyser": ["ff8be0", "ff8a3c", "geyser"], "gas_bang": ["c8e04a", "ff8a3c", "bang"],
	"tesla_dome": ["ffe14a", "62f0b4", "dome"], "flaming_dome": ["ff9a3c", "62f0b4", "dome"], "speed_ball": ["bff1ff", "62f0b4", "dome"],
	"shatter": ["bff1ff", "ff8a3c", "shards"], "shatter_cold": ["bff1ff", "ff8a3c", "shards"], "paper_planes": ["fff6dc", "ff8be0", "paper"],
}

var ab: SpellCasting
var ctx
var _kind: String = ""
var _last: Dictionary = {}        # kind -> clock, small ones do not shout every time

func setup(a: SpellCasting) -> void:
	ab = a
	ctx = a.ctx
	ctx.on("react", _on_react)

func reset() -> void:
	_last.clear()

func _on_react(e: Dictionary) -> void:
	var kind: String = str(e.get("kind", ""))
	var at: Vector3 = e.get("pos", Vector3.ZERO)
	var far: float = at.distance_to(ctx.player.pos)
	if far > REACH or not LOOKS.has(kind):
		return
	var l: Array = LOOKS[kind]
	var a := Color(str(l[0]))
	var b := Color(str(l[1]))
	var r: float = maxf(1.2, float(e.get("r", 2.0)))
	var row: Dictionary = Data.row("reactions", kind)
	if ab.clock - float(_last.get(kind, -9.0)) > (0.5 if str(row.get("when", "")) == "surface" else 2.0):
		_last[kind] = ab.clock
		var sub: String = Data.text("spells.recipe", {"a": Data.text("spells.el_" + str(row.get("a", ""))), "b": Data.text("spells.el_" + str(row.get("b", "")))})
		ab.words.say(at + Vector3.UP * 1.9, str(row.get("name", kind)), a.lerp(Color.WHITE, 0.35), 1.5, 1.8, sub, Color(b, 1.0))
	_kind = kind
	_show(str(l[2]), at, r, ab.mine({"pid": e.get("by", ctx.my_id)}))

func _show(how: String, at: Vector3, r: float, mine: bool) -> void:
	var v: SpellVfx = ab.vfx
	v.whose(mine)
	var up: Vector3 = at + Vector3.UP * 0.35
	match how:
		"steam": # a hissing white cloud that boils up from the floor
			v.lamp(up + Vector3.UP, SpellVfx.Pal8.FIRE, 1.8, r * 3.0, 0.5, 1.5)
			v.dust(at, r, Color("e6f3fa"), 14.0)
			for i: int in v.count(12.0 + r * 3.0):
				var d: Vector3 = SpellVfx._ball() * r * 0.55
				v.bit(SpellVfx.SMOKE, 0, at + Vector3(d.x, 0.15, d.z), Vector3(d.x * 0.5, randf_range(2.0, 4.6), d.z * 0.5), 0.3, randf_range(0.8, 1.5), randf_range(1.0, 1.9), 0.4, 1.3, 1.2, Color(0.80, 0.88, 0.93, 0.5), 1.0, randf() * 0.35)
			v.sparks(up, r, SpellVfx.Pal8.FROST, 12.0, Vector3.UP)
			v.mark(SpellVfx.Mark.SPLAT, SpellVfx.Pal8.FROST, at, r * 0.8, 3.0, Vector3.UP, Color("4f9cc4"))
		"bolt":
			ab.schools["lightning"].call("crackle", at, r)
			v.sparks(up, r, SpellVfx.Pal8.SHOCK, 22.0, Vector3.UP * 0.5)
			v.mark(SpellVfx.Mark.FRONT, SpellVfx.Pal8.SHOCK, at, r * 1.1, 0.35)
		"frost":
			ab.schools["ice"].call("cold_burst", up, r)
			v.whose(mine)
			v.mark(SpellVfx.Mark.FRONT, SpellVfx.Pal8.FROST, at, r * 1.2, 0.45)
		"splash": # a bucketful in the air, and what comes down again
			for i: int in v.count(26.0):
				var d: Vector3 = (SpellVfx._ball() + Vector3.UP * 0.9).normalized()
				v.bit(SpellVfx.WISP, SpellVfx.Pal8.FROST, at + Vector3(d.x, 0.1, d.z) * r * 0.4, d * randf_range(3.0, 7.5), randf_range(0.05, 0.11), 0.03, randf_range(0.5, 0.9), -11.0, 0.6, 2.6, Color(0.55, 0.85, 1.0, 0.9), 0.6)
			for i: int in v.count(9.0):
				var q: Vector3 = SpellVfx._ball() * r * 0.6
				v.bit(SpellVfx.SMOKE, 0, at + Vector3(q.x, 0.25, q.z), Vector3(q.x, randf_range(0.8, 2.2), q.z), 0.2, randf_range(0.5, 0.9), randf_range(0.4, 0.7), -1.5, 1.6, 1.2, Color(0.62, 0.80, 0.92, 0.45), 1.0)
			v.mark(SpellVfx.Mark.SPLAT, SpellVfx.Pal8.FROST, at, r, 2.5, Vector3.UP, Color("4f9cc4"))
		"flame": # the wind goes into it
			v.explode(up, r * 0.8, SpellVfx.Pal8.FIRE, 0.7)
			ab.looks.swirl(at, r * 1.1, 0.8, SpellVfx.Pal8.FIRE)
		"light":
			ab.looks.column(at, minf(6.0, AbilityRules.headroom(ctx.grid, at, 6.0)), r * 0.45, 0, 0.8, SpellVfx.Pal8.HOLY, 0.7)
			v.blaze(up, r * 0.7, SpellVfx.Pal8.HOLY, 10.0, 0.7, 0.8)
			v.stars(up, r, SpellVfx.Pal8.HOLY, 14.0)
			v.mark(SpellVfx.Mark.SHINE, SpellVfx.Pal8.HOLY, at, r, 1.6)
			v.lamp(up + Vector3.UP, SpellVfx.Pal8.HOLY, 3.0, r * 3.0, 0.7, 2.0)
		"geyser":
			ab.schools["fire"].call("geyser", at, r)
			ab.shake(at, 0.35)
		"bang":
			v.explode(up, r, SpellVfx.Pal8.FIRE, 1.2, Color("5f6a2a"))
			ab.shake(at, 0.5)
		"dome":
			var tone: int = {"tesla_dome": SpellVfx.Pal8.SHOCK, "flaming_dome": SpellVfx.Pal8.FIRE}.get(_kind, SpellVfx.Pal8.FROST)
			ab.looks.swirl(at, r * 1.1, 0.9, tone)
			v.mark(SpellVfx.Mark.FRONT, tone, at, r * 1.2, 0.5)
			v.sparks(up, r, tone, 18.0, Vector3.UP * 0.6)
			v.lamp(up + Vector3.UP, tone, 2.6, r * 3.0, 0.5, 2.0)
			if tone == SpellVfx.Pal8.SHOCK:
				ab.schools["lightning"].call("crackle", at, r)
		"shards":
			ab.schools["ice"].call("shatter", at, r)
			v.whose(mine)
			v.sparks(at + Vector3.UP, r, SpellVfx.Pal8.FIRE, 12.0)
		"paper":
			v.stars(at + Vector3.UP, r * 0.7, SpellVfx.Pal8.TOON, 8.0)
			if ctx.fx:
				ctx.fx.confetti(at + Vector3.UP, 16)
