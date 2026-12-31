class_name Zom
extends RefCounted
## One zombie in the sim. Plain fields only, this is the hottest object in the game. Port of the object made in server/game.js addZombie.

var id: int
var ty: String
var type_ix: int
var pos: Vector3
var node: int = -1            # nav node under the feet
var yaw: float
var state: int = 0            # E.ZS
var hp: float
var max_hp: float
var speed: float              # m/s after difficulty
var dmg: float                # per swing after difficulty
var radius: float
var height: float
var born: float
var seed: int                 # look variant
var scale: float = 1.0
var act: int = 0              # small animation hint for the client (dummy thinking, tripping, ...)
var big: bool = false         # boss, llama, heart: no knockback, reduced statuses
var heavy: bool = false       # big ones and brutes: not thrown around by ordinary knockback
var tiny: bool = false        # shrunk; owned by sim/status.gd
var gone: bool = false        # dead or removed, kept true for whoever still holds a reference

# timers, all in sim time
var rise_t: float
var atk_t: float
var los_t: float
var tgt_t: float
var stun_t: float
var stuck_t: float
var far_t: float
var aim_t: float

var tgt: SimPlayer
var atk: Dictionary = {}      # {at, end, spit, done}
var win: Dictionary = {}      # the window it is tearing at
var hop: Dictionary = {}      # vaulting through it
var climb: Dictionary = {}    # climbing a ledge
var aim: Dictionary = {}      # where it walks: {pos, node, follow}

var vel: Vector3              # smoothed walking direction
var knock_v: Vector3
var knock_t: float
var ok_pos: Vector3           # last position known to be free
var last_pos: Vector3
var path_d: float
var status: Dictionary = {}   # id -> {end, power, p, next}; owned by sim/status.gd
var status_bits: int = 0
var cold: float = 0.0         # Ice Cold Take, shared by all the beams on this body
var flame_end: float = 0.0    # Violet can end before the burning status
var status_t: float = INF     # earliest expiry or damage tick
var slow: float = 1.0         # product of all slows this tick; owned by sim/status.gd
var held: bool = false        # cannot act this tick (frozen, pinned, fallen); owned by sim/status.gd
var last_by: SimPlayer        # who hurt it last
var data: Dictionary = {}     # room for special types (boss, llama, dummy)

func outside() -> bool:       # behind a window: cannot be moved by effects
	return not win.is_empty() or not hop.is_empty()

## Where to aim at it.
func chest() -> Vector3:
	return Vector3(pos.x, pos.y + height * (0.15 if tiny else 0.55), pos.z)
