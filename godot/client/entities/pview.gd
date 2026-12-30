class_name PView
extends RefCounted
## Another player as the client sees it (or myself, watched from outside).

var id: int
var pos: Vector3
var vel: Vector3                # measured, for animation
var yaw: float
var pitch: float
var flags: int                  # E.F bits
var weapon: String = "pistol"
var pap: bool = false
var tier: int = 0
var emote: String = ""
var emote_t: float = 0.0        # seconds left
var fire_t: float = 0.0         # recoil 1..0
var slash_t: float = 0.0
var body: Node3D = null         # RemotePlayer
enum H { GUN, EMPTY, FISTS }    # what client/toys says the hands do: hold the gun, wait for the lid, box
var hands: int = H.GUN
var punch_r: float = 0.0        # with FISTS: 1 = stretched out, below 0 = wound back
var punch_l: float = 0.0

var cast: String = ""           # what the left arm does for a spell: throw, push, up, hold (client/abilities)
var cast_t: float = 0.0         # seconds left of it
var ride: float = 0.0           # 1 = stands on an ice path like on a board
var bank: float = 0.0           # and leans this far into the turn

var p0: Vector3
var p1: Vector3
var y0: float
var y1: float
var t0: float
var t1: float
var stamp: int = 0

func has(flag: String) -> bool:
	return flags & int(E.F[flag]) != 0
