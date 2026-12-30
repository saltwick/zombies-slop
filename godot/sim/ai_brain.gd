class_name AiBrain
extends RefCounted
## What one zombie remembers between ticks, next to the public fields of Zom. Owned by sim/zombies.gd.

var rad: float = 0.45         # body for walls and crowding, smaller than the hit radius
var wide: bool = false        # needs the roomier walk test
var ring: float = 1.2         # never closer than this to a player's centre
var reach: float = 1.5
var rate: float = 1.1
var windup: float = 0.42
var gap: float = 0.0          # one of this type starts a bite at the same victim at most this often
var spitter: bool = false
var special: SimModule = null # boss, llama, dummy: this module thinks first

var react_t: float = 0.0      # does nothing before this: just noticed somebody
var pace: float = 1.0         # drifts a little so a crowd does not march in step
var pace_t: float = 0.0
var side: float = 1.0         # which way it circles and flanks
var flank: bool = false

var win: AiMap.Win = null
var spot: Vector3 = Vector3.ZERO   # where it walks
var has_spot: bool = false
var follow: bool = false      # spot is the target itself
var next_node: int = -1       # the very next node when that is where it walks, for climbing and links
var from_node: int = -1       # node the decision was made on
var goal: AiSteer.Goal = null # who the decision was made for
var decoy: Dictionary = {}    # {pos, end, node}: fooled by this one

var near_d: float = INF       # shortest way left so far to somebody who stands still, and when that was: circling a machine is not getting anywhere
var near_t: float = 0.0
var near_seen: float = 0.0    # last decision: whoever was frozen or busy in between did not waste time
var near_at: Vector3 = Vector3.INF

var coast: int = 0            # ticks to keep walking the same way without thinking
var step: Vector3 = Vector3.ZERO
var rested: float = 1.0       # ticks since the last thought, for smoothing

var fire_t: float = 0.0       # standing in front of fire since
var brave_t: float = 0.0      # walks through fire until
var wander: float = 0.0
var wander_t: float = 0.0
