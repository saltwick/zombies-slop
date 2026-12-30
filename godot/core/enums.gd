class_name E
extends RefCounted
## Wire orders, enums and flags shared by sim and client. Append only: the index goes over the wire.

const WEAPONS: Array[String] = [
	"pistol", "smg", "shotgun", "rifle", "ak", "minigun", "crossbow", "raygun", "goose", "voidstaff", "blade", "golden", "seeker", "deagle", "bigiron", "p90", "famas", "m60", "awp", "inlaws", "dualies", "gust", "freezer", "hole", "bees", "shrink", "yeet", "shield", "cards", "violet",
]

const KNIVES: Array[String] = [
	"bowie", "huntsman", "flip", "gut", "falchion", "m9", "butterfly", "karambit", "gold",
]

const GLOVES: Array[String] = [
	"plain", "wraps", "driver", "moto", "specialist", "bloodhound", "sport", "hydra", "midas",
]

const ZTYPES: Array[String] = [
	"walker", "runner", "brute", "hound", "spitter", "boss", "llama", "dummy", "heart",
]

const TIERS: Array[String] = ["common", "uncommon", "rare", "epic", "unreal", "bananas"]
const COLORS: Array[Color] = [Color("#ff5a4f"), Color("#4fc3ff"), Color("#ffd84f"), Color("#7dff6b"), Color("#ff7ae0"), Color("#b18bff"), Color("#ff9d3d"), Color("#e8f0ff")]
const HANDGUNS: Array[String] = ["pistol","golden","deagle","bigiron","dualies"]

## Zombie state on the wire. DEAD rows are never in a snapshot.
enum ZS { SPAWN, WINDOW, CHASE, ATTACK, CLIMB, STUN, FROZEN, DEAD, TINY, TINY_FROZEN }
## Player flags bitmask, same bits as the browser game.
const F := {"DOWN":1,"DEAD":2,"SPRINT":4,"ADS":8,"SHADE":16,"RELOAD":32,"AIR":64,"EMOTE":128,"SIT":256,"ICE":512,"BLOCK":1024,"SLIDE":2048}

static func weapon_index(id: String) -> int:
	return WEAPONS.find(id)
