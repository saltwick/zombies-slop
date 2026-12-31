class_name WeaponSlot
extends RefCounted
## One gun in my hands: what the server says it is (id, tier, mods...) and the ammo only my client counts.

var id: String = ""
var inst: Dictionary = {}          # the row from the server {id, tier, pap, el, mods, sig, n?}
var def: Dictionary = {}           # its row in weapons.json
var kind: String = "hitscan"
var stats: Stats = Stats.new()     # my sources plus those of this gun alone
var tags: PackedStringArray = []
var pap: bool = false
var mag: int = 0
var capacity: int = 1
var reserve: int = 0
var reserve_max: int = 0

# after stats, read every shot
var gap: float = 0.1               # seconds between shots
var auto: bool = false
var pellets: int = 1
var pierce: int = 1
var spread: float = 0.0
var hip: float = 0.0               # spread without the scope, 0 = no scope
var recoil: float = 0.5
var reload_time: float = 1.0
var speed_mul: float = 1.0         # projectiles
var homing: float = 0.0            # radians a shot may bend towards a zombie
var bullet_size: float = 0.0
var walk: float = 1.0              # walking speed with this gun up, my own perks not counted
var sprint_fire: bool = false
var shots: int = 0

var _mine: Array[String] = []
var _own: Array[String] = []

static func make(row: Dictionary, player_sources: Array[String], buffs: Array = []) -> WeaponSlot:
	var s := WeaponSlot.new()
	s.id = str(row["id"])
	s.pap = bool(row.get("pap", false))
	s.refresh(row, player_sources, buffs)
	s.fill()
	return s

## New tier, mod or perk: recount without touching what is in the magazine. A bigger pouch hands you the difference.
func refresh(row: Dictionary, player_sources: Array[String], buffs: Array = []) -> void:
	inst = row
	if id == "cards":
		mag = int(row.get("n", 0))
	var own: Array[String] = Guns.sources(row)
	own.append("tier:%d" % Guns.tier_of(row)) # no effects behind it, but a new tier must recount
	var buffed: bool = stats.sync_buffs(buffs, str(row.get("id", "")))
	if not def.is_empty() and own == _own and player_sources == _mine and not buffed:
		return
	_mine = player_sources.duplicate()
	_own = own
	var all: Array[String] = player_sources.duplicate()
	all.append_array(own)
	stats.rebuild(all)
	def = Guns.def(id)
	kind = str(def.get("kind", "hitscan"))
	tags = Guns.tags(row)
	auto = bool(def.get("auto", false))
	gap = 60.0 / maxf(1.0, stats.value("fire_rate", float(def.get("rpm", 300.0)), tags))
	if def.has("ray"): # rate bonuses increase cold per second, fuel always ticks at the same pace
		gap = 60.0 / float(def["rpm"])
	pellets = maxi(1, roundi(stats.value("pellets", float(def.get("pellets", 1.0)), tags)))
	pierce = maxi(1, roundi(stats.value("pierce", float(def.get("pierce", 1.0)), tags)))
	spread = maxf(0.0, stats.value("spread", float(def.get("spread", 0.0)), tags))
	hip = float(def.get("hip", 0.0))
	recoil = stats.value("recoil", float(def.get("recoil", 0.5)), tags)
	reload_time = maxf(0.05, stats.value("reload_time", float(def.get("reload", 1.0)), tags))
	speed_mul = stats.value("projectile_speed", 1.0, tags)
	homing = deg_to_rad(stats.value("homing", 0.0, tags))
	bullet_size = stats.value("bullet_size", 0.0, tags)
	sprint_fire = stats.value("sprint_fire", 0.0, tags) > 0.0
	var slow: float = float(def.get("slow", 1.0))
	walk = lerpf(1.0, slow, stats.value("weapon_slow", 1.0, tags)) if slow < 1.0 else slow
	var bare := Stats.new()
	bare.rebuild(own)
	walk *= bare.value("move_speed", 1.0, tags)
	if kind == "cards":
		capacity = Guns.mag(row)
		reserve_max = 0
		reserve = 0
		return
	var was_cap: int = capacity
	var was_max: int = reserve_max
	capacity = 1 if id == "golden" else maxi(1, roundi(stats.value("mag_size", float(Guns.mag(row)), tags)))
	reserve_max = maxi(0, roundi(stats.value("reserve", float(Guns.reserve(row)), tags)))
	if was_max > 0:
		reserve = clampi(reserve + maxi(0, reserve_max - was_max), 0, maxi(reserve_max, reserve))
		if capacity < was_cap:
			mag = mini(mag, capacity)

func fill() -> void:
	if kind == "cards":
		return
	mag = capacity
	reserve = reserve_max

func load_mag() -> void:
	var n: int = mini(capacity - mag, reserve)
	mag += n
	reserve -= n

func gain(n: int, pay: bool) -> void:
	if kind == "cards":
		return
	n = mini(maxi(0, n), capacity - mag)
	if pay:
		n = mini(n, reserve)
		reserve -= n
	mag += n

func full() -> bool:
	return mag >= capacity
