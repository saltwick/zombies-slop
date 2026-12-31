class_name SimPlayer
extends RefCounted
## One player in the sim. Fields follow server/game.js freshStats. Everything here survives a reconnect.

var id: int
var token: String
var verified: bool = false       # this connection proved ownership, independent of lobby roles
var name: String
var color: int
var online: bool = false
var bot: bool = false
var gone_at: float
var ping: int

var pos: Vector3
var yaw: float
var pitch: float
var node: int = -1
var flags: int
var vel: Vector3              # measured from the last two inputs

var points: int
var kills: int
var heads: int
var downs: int
var revives: int
var hp: float
var max_hp: float
var down: bool
var dead: bool
var bleed: float
var rev: float                # 0..1 progress of being revived
var reviving: int = -1
var safe_t: float             # cannot be hurt until
var loads: bool               # a real client that builds the map before it can play (says so when it joins)
var load_t: float             # still building until its first position arrives, or until this time: nobody sees or hurts it
var hurt_t: float = -99.0
var god: bool

var weapons: Array[Dictionary] = []   # [{id, tier, pap, el, mods, sig, ...}]
var cur: int
var lately: Array[String] = []
var recent: Dictionary = {}   # guns lost a moment ago whose shots may still land
var knife: String = "bowie"
var gloves: String = "plain"
var perks: Array[String] = []
var glow: Array[String] = []  # glow-up ids, repeats allowed when they stack
var schools: Dictionary = {}  # upgrades bought at the tutor: {blip: {ups: []}}
var spells: Array[String] = ["", ""]  # one per slot, "" = empty. Changed only by Loadout (sim/loadout.gd)
var bought: Array[String] = []        # spells paid for once: taking them again is free
var bananas: int

var stats: Stats = Stats.new()        # rebuilt by sim.refresh_stats(p)
var wstats: Dictionary = {}   # weapon id -> Stats of its mods and signature, rebuilt with stats
var buffs: Dictionary = {}    # key -> {source, stat, tag, add, mul, end, stacks, uses, gun}; owned by sim/buffs.gd
var counts: Dictionary = {}   # event -> glow-up quests that listen to it; owned by sim/quests.gd
var mana: float = 0.0         # as the client last said, for `damage_to_mana`
var hidden_t: float = 0.0     # zombies do not see this player until
var moved_t: float = 0.0      # last time it walked, for "standing still"
var was_flags: int = 0        # flags of the tick before
var linked_n: int = 0         # hits made by hooks in this tick
var linked_t: int = -1
var tp_t: float               # just teleported: ignore old positions until
var kout: bool                # knife in hand, looks only
var buckets: Dictionary = {}  # rate limits
var cds: Dictionary = {}
var mem: Dictionary = {}      # per module room: mem["gum"] = {...}. Cleared on a new game

func alive() -> bool:
	return online and not down and not dead

func airborne() -> bool:
	return flags & int(E.F["AIR"]) != 0

func weapon() -> Dictionary:
	return weapons[cur] if cur < weapons.size() else {}

func slots() -> int:
	return int(stats.ask("weapon_slots", 3.0))

const PRICE_TAGS: Array[String] = ["door", "gun", "perk", "box", "altar", "bench", "wash", "crate"]

## What things cost this player: {"": factor for everything, tag: factor}, {} = full price. In the `g` row, core/rules.gd reads it on both sides.
func prices() -> Dictionary:
	if not stats.has("price"):
		return {}
	var out: Dictionary = {"": stats.ask("price", 1.0)}
	for tag: String in PRICE_TAGS:
		out[tag] = stats.ask("price", 1.0, [tag])
	return out

## The gun with this id, also one lost a moment ago (its bullets are still flying). {} when never owned.
func owned(id: String, now: float) -> Dictionary:
	for w: Dictionary in weapons:
		if w["id"] == id:
			return w
	var r: Dictionary = recent.get(id, {})
	return r["w"] if not r.is_empty() and float(r["t"]) > now else {}
