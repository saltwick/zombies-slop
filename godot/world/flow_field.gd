class_name FlowField
extends RefCounted
## Ways to one goal from everywhere. dist in cells (INF: no way), next = the node to walk to (-1 none, the goal points at itself).

var goal: int
var dist: PackedFloat32Array
var next: PackedInt32Array
