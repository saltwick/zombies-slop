class_name UiIcon
extends TextureRect
## Icons by data id: UiIcon.tex("jug"), UiIcon.make("fireball", 40). Unknown ids fall back by family, then to a plain star, with one warning.

const DIR := "res://assets/icons/"
const GUNS := {
	"pistol": "gun_pistol", "golden": "gun_pistol", "deagle": "gun_pistol", "bigiron": "gun_pistol", "dualies": "gun_pistol", "smg": "gun_smg", "p90": "gun_smg",
	"shotgun": "gun_shotgun", "inlaws": "gun_shotgun", "rifle": "gun_rifle", "ak": "gun_rifle", "famas": "gun_rifle", "awp": "gun_sniper", "minigun": "gun_heavy", "m60": "gun_heavy",
	"crossbow": "gun_bow", "seeker": "gun_launcher", "raygun": "gun_wonder", "goose": "goose", "voidstaff": "glow_ability", "blade": "gun_blade", "gust": "gun_wonder", "freezer": "gun_wonder",
	"hole": "gun_wonder", "bees": "bee", "shrink": "tiny", "yeet": "gun_wonder", "shield": "gun_shield", "cards": "gun_cards", "violet": "gun_launcher",
}
## Ids from the tables that share a picture with something else.
const SAME := {
	"big_freeze": "frozen", "fanned_flames": "firewall", "fire_on_holy": "burning", "flaming_dome": "bubble", "gas_bang": "bomb", "hole_geyser": "pocket_hole", "holy_fire": "smite", "live_water": "shocked",
	"overcharge": "lightning", "paper_planes": "thunderclap", "shatter": "ice_lance", "shatter_cold": "ice_lance", "speed_ball": "lightning_sprint", "steam_bath": "fog", "tesla_dome": "bubble", "water_on_ice": "ice_patch",
	"flame_dome": "bubble", "gas": "fog", "steam": "fog", "water": "wet", "hole": "pocket_hole", "blinded": "eye", "pinned": "lock", "tripped": "floor",
	"boss": "skull", "brute": "zombie", "dummy": "target", "heart": "hp", "llama": "pinata", "runner": "zombie", "spitter": "zombie", "walker": "zombie",
	"bill": "coins", "bunny": "gun_cards", "clamp": "gun_cards", "debt": "coins", "gary": "goose", "kettle": "gun_cards", "mat": "gun_cards", "moth": "gun_cards", "nurse": "revive", "rent": "coins",
}
static var _cache: Dictionary = {}

static func has(id: String) -> bool:
	return ResourceLoader.exists(DIR + id + ".svg")

static func tex(id: String, fallback: String = "credits") -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var name: String = _resolve(id)
	if name == "":
		push_warning("no icon: " + id)
		name = fallback
	var t: Texture2D = load(DIR + name + ".svg")
	_cache[id] = t
	return t

## Data tables name icons "weapon_pistol", "status_wet", "glow_spring_heels", sources "up:fire.wide_wall": take the most exact picture there is.
static func _resolve(id: String) -> String:
	if has(id):
		return id
	if id.contains(":"):
		id = id.get_slice(":", 1)
	if has(id):
		return id
	if id.contains("."):
		return _resolve(id.get_slice(".", 1)) if _resolve(id.get_slice(".", 1)) != "" else _resolve(id.get_slice(".", 0))
	if GUNS.has(id):
		return GUNS[id]
	var cut: int = id.find("_")
	if cut > 0:
		var family: String = id.left(cut)
		var rest: String = id.substr(cut + 1)
		match family:
			"weapon": return GUNS.get(rest, "gun_rifle")
			"knife": return "knife"
			"glove", "gloves": return "gloves"
			"crate": return "crate"
			"mod", "sig": return _resolve(rest) if _resolve(rest) != "" else "glow_weapon"
			"glow": return _resolve(rest) if _resolve(rest) != "" else "glow"
			"perk", "powerup", "status", "surface", "school", "spell", "tier", "zombie", "card", "react":
				return SAME[rest] if SAME.has(rest) else _resolve(rest)
	return ""

static func gun(id: String) -> Texture2D:
	return tex("weapon_" + id) if has("weapon_" + id) else tex(GUNS.get(id, "gun_rifle"))

static func make(id: String, px: float = 32.0, turn: float = 0.0) -> UiIcon:
	var n := UiIcon.new()
	n.texture = tex(id)
	n.set_px(px)
	if turn != 0.0:
		n.offset_transform_enabled = true
		n.offset_transform_rotation = deg_to_rad(turn)
		n.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	return n

func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER

func set_px(px: float) -> void:
	custom_minimum_size = Vector2(px, px)

func show_id(id: String) -> void:
	texture = tex(id)
