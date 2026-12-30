class_name Hit
extends RefCounted
## One attempt to hurt one zombie. Every source of damage fills one of these and calls sim.hit(h). See ARCHITECTURE.md for the resolve order.

# Read-only defaults. Assign a weapon, status list or event payload only when needed.
const NONE: Array = []
const EMPTY: Dictionary = {}

var z: Zom
var p: SimPlayer              # null = nobody gets points (traps, llama stepping on friends, nuke)
var amount: float = 0.0       # base damage before any modifier
var tags: PackedStringArray = []  # bullet explosive melee ability card fire ice shock holy toon shield ...
var how: String = "gun"       # what the death looks like: gun boom melee blade power nuke card gust sting stomp crush burn shatter ...
var head: bool = false
var dir: Vector3 = Vector3.ZERO   # flat push direction
var knock: float = 0.0        # m/s away along dir, ignored by big ones
var knock_time: float = 0.3   # seconds it slides
var stun: float = 0.0         # seconds it stands there after the shove
var weapon: Dictionary = EMPTY   # the weapon instance, {} when none
var instakill: bool = false
var boss_dmg: float = 0.0     # replaces amount against big ones when > 0
var linked: bool = false      # made by a hook or an echo: does not trigger hooks again
var quiet: bool = false       # no points, no drops
var no_points: bool = false   # no "hit" points when it survives
var statuses: Array = NONE      # [[id, seconds, power], ...] applied when it survives
var extra: Dictionary = EMPTY    # added to the zdie event, for looks ({"gum": "rocket"})
var pellets: int = 1          # bullets of one shot in this body
var nth: int = 0              # 0 = first zombie this bullet met, 1 = second...
var last_round: bool = false  # the last bullet of the magazine
var bodies: int = 1           # zombies this one shot or blast touched
var raw: bool = false         # amount already has every bonus in it (a share of another hit): no tier, wash, `damage` or head again
var no_tier: bool = false     # amount is a share of a walker's health: `damage` bonuses count, tier and wash do not
var card_budget: Dictionary = EMPTY # direct damage already dealt per boss by the source deck
var boss_cap: float = 0.0     # above 0: a big one loses at most this share of its full health
var cast: Variant = null      # damage of a paid spell: {spell, mana: what it cost, back: 0.0, kills: 0}, one Dictionary per cast

# filled by the resolver
var bits: int = -1            # status bits of the zombie before this hit, ask with Hooks.had()
var hp_before: float = 0.0
var scaled: float = 1.0       # product of all `scale` actions so far
var dealt: float = 0.0        # hp actually taken
var over: float = 0.0         # damage beyond what the kill needed
var paid: int = 0             # points this kill gave

static func make(z_: Zom, p_: SimPlayer, amount_: float, tags_: PackedStringArray, how_: String = "gun") -> Hit:
	var h := Hit.new()
	h.z = z_
	h.p = p_
	h.amount = amount_
	h.tags = tags_
	h.how = how_
	return h

func has_tag(tag: String) -> bool:
	return tags.has(tag)
