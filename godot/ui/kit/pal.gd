class_name Pal
extends RefCounted
## Every colour of the interface. Reserved: RED = danger to you, YELLOW = jump, CYAN = ice and help, MAGIC = mana and magic, TIER = weapon tiers only.

const INK := Color("#1b1430")
const NIGHT := Color("#2a2154")
const NIGHT_DEEP := Color("#191233")
const NIGHT_UP := Color("#3b2f73")
const PAPER := Color("#f6e7c6")
const PAPER_LIGHT := Color("#fff8e6")
const PAPER_DARK := Color("#e2c999")
const CARDBOARD := Color("#c4935a")
const RED := Color("#f2553d")
const RED_DARK := Color("#b8322a")
const ORANGE := Color("#ff9a3c")
const GOLD := Color("#ffc63f")
const GREEN := Color("#74c95a")
const TEAL := Color("#35c2b0")
const CYAN := Color("#6fdcf2")
const BLUE := Color("#5b97f2")
const MAGIC := Color("#d765e0")
const PINK := Color("#ff9cbc")
const GREY := Color("#b4bace")
const MUTED := Color("#584c77")        # quiet ink on paper
const MUTED_ON_NIGHT := Color("#b9aede")

const TIER := {
	"common": Color("#b4bace"), "uncommon": Color("#74c95a"), "rare": Color("#3f8cff"),
	"epic": Color("#a45cff"), "unreal": Color("#ff5a2e"), "bananas": Color("#ffd92e"),
}
## The browser game's five loot colours, for knives and gloves. Each is shown with its number of pips.
const LOOT := {"grey": Color("#b4bace"), "blue": Color("#3f8cff"), "purple": Color("#a45cff"), "pink": Color("#ff6fb8"), "gold": Color("#ffc63f")}
const RARITY := {"mild": Color("#5cc7b2"), "spicy": Color("#ff9a3c"), "unhinged": Color("#e8429a")}
const SCHOOL := {
	"fire": Color("#ff8a3c"), "ice": Color("#6fdcf2"), "lightning": Color("#ffd23f"), "holy": Color("#fff1b8"),
	"toon": Color("#ff7fb0"), "shield": Color("#35c2b0"), "blip": Color("#d765e0"),
}

static func tier(id: String) -> Color:
	return TIER.get(id, GREY)

static func player(index: int) -> Color:
	return E.COLORS[clampi(index, 0, E.COLORS.size() - 1)]

## Ink or paper, whichever reads better on this colour.
static func on(c: Color) -> Color:
	return INK if c.get_luminance() > 0.24 else PAPER_LIGHT

static func shade(c: Color, k: float) -> Color:
	return c.lerp(INK, k) if k >= 0.0 else c.lerp(Color.WHITE, -k)
