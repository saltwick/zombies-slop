class_name ClientModules
extends RefCounted
## The client's features. OPEN file: one line per module, loaded when the file exists. Script (extends Node) or scene, with `setup(ctx: Ctx)`.
## Order = order of setup and of _process every frame. A broken one is reported and skipped.
## Put yourself on ctx in setup (ctx.fx = self ...). Entities and the player come first and are not listed here.

const LIST: Array[String] = [
	"res://client/audio.gd",
	"res://client/fx/fx.gd",
	"res://world/view/world_view.gd",
	"res://client/slide_view.gd",
	"res://client/crowd/crowd.gd",
	"res://client/boss/boss_view.gd",
	"res://client/boss/idiot_talk.gd",
	"res://client/quest_fx.gd",
	"res://client/fun/attractions.gd", # springboards, currents, giant wave, steam room
	"res://client/weapons/weapons.gd",
	"res://client/toys/toys.gd",
	"res://client/sip.gd",
	"res://client/abilities/abilities.gd",
	"res://client/spell_keys.gd",
	"res://ui/hud/hud.gd",
	"res://client/interact.gd",
	"res://world/view/spots_view.gd",
	"res://ui/dev/dev_panel.gd",
	"res://client/greybox.gd", # last: only draws what nobody above took over
]
