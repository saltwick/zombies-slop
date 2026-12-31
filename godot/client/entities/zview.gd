class_name ZView
extends RefCounted
## One zombie as the client sees it. Plain fields, updated by NetClient's snapshot reader; drawn by client/crowd.

var id: int
var type: String = "walker"
var type_ix: int = 0
var pos: Vector3                # feet, interpolated for this frame
var yaw: float                  # use as rotation.y
var state: int                  # E.ZS
var hp: int = 100               # percent
var status: int = 0             # bits, data/statuses.json
var cold: float = 0.0
var act: int = 0
var seed: int = 0               # look variant
var scale: float = 1.0
var radius: float = 0.45
var height: float = 1.8
var speed: float = 0.0          # m/s along the ground, for the walk clip
var born: float = 0.0           # ctx.time it appeared
var view: Variant = null        # free slot for the renderer (instance index, node, ...)

# the two snapshot samples this frame lies between
var p0: Vector3
var p1: Vector3
var y0: float
var y1: float
var stamp: int = 0              # snapshot number that last listed it
