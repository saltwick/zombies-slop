extends RefCounted
## What the pretend people want, in order. The first wish that is not fulfilled is the one they save for.
## gun <ids>: a wall gun, becomes the main gun · keep: the pistol is the main gun · power · perk <id> · school <id> · spell <school>: the next spell ·
## up <school> <n>: n upgrades · wash · tier <n> (0-5) · mod <n> · box <rolls>: until something good comes out · toy: until one of TOYS comes out · blip <id> · perks <n>: any · knife

const TOYS: Array[String] = ["blade", "shield", "cards", "seeker", "gust", "freezer", "bees", "shrink", "yeet", "hole", "goose"]
const WALL: Array[String] = ["ak", "smg", "rifle", "shotgun"]

const PLANS := {
	"pistol": [["keep"], ["power"], ["perk", "jug"], ["tier", 1], ["mod", 1], ["perk", "dtap"], ["tier", 2], ["wash"], ["mod", 2], ["perk", "speed"], ["tier", 3], ["mod", 3], ["mod", 4], ["perk", "stam"], ["tier", 4], ["perks", 5], ["tier", 5]],
	"wall": [["gun", ["smg", "rifle", "shotgun"]], ["power"], ["perk", "jug"], ["gun", ["ak", "smg"]], ["perk", "dtap"], ["tier", 1], ["mod", 1], ["wash"], ["perk", "speed"], ["tier", 2], ["mod", 2], ["tier", 3], ["mod", 3], ["perk", "stam"], ["tier", 4], ["mod", 4], ["perks", 5], ["tier", 5]],
	"box": [["gun", ["smg", "rifle", "shotgun"]], ["power"], ["box", 3], ["perk", "jug"], ["box", 6], ["perk", "dtap"], ["wash"], ["perk", "speed"], ["box", 9], ["mod", 1], ["tier", 4], ["perk", "stam"], ["mod", 2], ["perks", 5], ["tier", 5]],
	"toys": [["gun", ["smg", "rifle", "shotgun"]], ["power"], ["perk", "jug"], ["toy"], ["perk", "stam"], ["knife"], ["wash"], ["mod", 1], ["perk", "bounce"], ["tier", 4], ["mod", 2], ["perks", 5], ["tier", 5]],
	"mixed": [["gun", ["smg", "rifle", "shotgun"]], ["power"], ["perk", "jug"], ["school", "any"], ["perk", "dtap"], ["gun", ["ak", "smg"]], ["spell", 2], ["wash"], ["mod", 1], ["perk", "speed"], ["tier", 2], ["up", 1], ["blip", "quick"], ["tier", 3], ["spell", 3], ["up", 3], ["perk", "mana"], ["mod", 2], ["school2", "any"], ["tier", 4], ["perks", 5], ["tier", 5]],
	"school": [["gun", ["smg", "rifle", "shotgun"]], ["power"], ["perk", "jug"], ["school", "mine"], ["perk", "mana"], ["spell", 2], ["up", 1], ["spell", 3], ["up", 2], ["perk", "dtap"], ["up", 3], ["up", 9], ["wash"], ["mod", 1], ["tier", 2], ["perk", "speed"], ["tier", 3], ["mod", 2], ["tier", 4], ["perks", 5], ["tier", 5]],
}
## After the list, over and over, whatever comes first.
const TAIL: Array = [["mod", 9], ["tier", 5], ["spell", 9], ["up", 9], ["blip", "quick"], ["blip", "far"], ["blip", "elbows"], ["blip", "spare"], ["perks", 9], ["school2", "any"], ["spell2", 9], ["up2", 9], ["knife"], ["reroll"]]

const MODS: Array[String] = ["crowd_pleaser", "slow_fat", "needle", "ricochet", "fifth_bang", "overtime", "snack_reload", "headbanger", "mercy_rule", "hot_sauce", "last_word", "nosy", "puddle", "vampire", "bouncer", "jogger", "pinata", "sky_feed"]
const PERKS: Array[String] = ["jug", "dtap", "speed", "stam", "mana", "luck", "revive", "magnet", "bounce"]
## Roughly how much people want a card, 1 = fine. What a class or a school asks for only comes up when it fits.
const GLOW := {
	"thick_skin": 1.6, "light_feet": 1.4, "steady_hands": 1.1, "heavy_handed": 1.5, "loud_noises": 0.7, "coupon_book": 1.0, "brain_juice": 0.9, "sharp_objects": 0.6, "new_customer": 1.0,
	"high_ground": 0.4, "slide_reload": 0.4, "soft_landing": 0.6, "hotter": 1.4, "cold_feet": 0.8, "jump_start": 0.7, "good_vibes": 1.0, "soft_spot": 1.3, "bubble_wrap": 1.0,
	"sore_loser": 0.4, "talk_over": 1.6, "doorman": 1.1, "long_story": 1.1, "leg_day": 1.2, "fat_payload": 1.4, "weird_flex": 0.8, "double_jump": 0.4, "frequent_flyer": 0.7, "bum_rush": 0.3,
	"human_bomb": 0.3, "good_neighbour": 0.4, "through_everybody": 1.5, "big_game": 1.2, "chemistry": 0.8, "spicy_rounds": 1.5, "water_cooler": 0.8, "hot_landing": 0.9, "glass_ego": 1.1, "pyramid_scheme": 0.8,
	"body_double": 1.0, "leftover_damage": 1.2, "mana_shield": 1.1, "savings_account": 0.8, "crowd_surfer": 0.3, "pocket_pistolero": 1.6, "drive_by": 0.9, "buffet": 1.2, "couch_potato": 0.8, "second_bang": 1.5,
	"show_off": 0.9, "point_out": 1.2, "class_act": 1.7, "ugly_duckling": 1.8, "pilot_light": 0.8, "cold_open": 1.3, "thunder_thighs": 0.4, "sin_bin": 1.1, "flat_rate": 0.8, "spiky": 0.9,
	"everything_gun": 1.8, "nepotism": 1.8, "second_stomach": 1.4, "moon_boots": 0.9, "triple_major": 1.3, "on_the_house": 1.4, "pet_goose": 1.2, "undo_button": 0.8, "not_today": 1.6,
	"hydra_breath": 1.8, "avalanche": 1.5, "main_fuse": 1.5, "divine_delivery": 1.5, "low_ceiling": 1.5, "mosh_pit": 1.2,
}
