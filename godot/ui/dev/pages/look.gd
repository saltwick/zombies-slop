extends "res://ui/dev/dev_page.gd"
## Today's look or the darker one: picked before a game starts or in the middle of one. Kept for the next start with --dev.

const TODAY := "res://ui/dev/look_today.webp"
const DARK := "res://ui/dev/look_dark.webp"

func title() -> String:
	return "Look"

func rows() -> Array:
	return [{"id": "today", "cells": {"name": "Today's look"}}, {"id": "dark", "cells": {"name": "Darker look"}}]

func detail(_id: String) -> Control:
	return UiD.para("Open the Look page to pick one.")

func full() -> Control:
	var now: float = WorldLook.amount()
	var cards: HBoxContainer = UiD.row([_card("Today", "Bright and colourful, as it was.", TODAY, 0.0, now <= 0.0), _card("Darker", "Wet floors, peeling walls, pools of light, hollow eyes.", DARK, 1.0, now > 0.0)], 14)
	var kids: Array = [UiD.label("Which look?", "Heading", 24, Pal.PAPER), cards]
	if now > 0.0:
		kids.append(UiD.card(UiD.slider("How dark", 0.1, 1.0, 0.05, now, func(v: float) -> void: WorldLook.choose(v), 320.0, "1 is the full darker look"), ""))
	if ctx == null and App.state == "menu":
		kids.append(UiD.label("Start alone with this look", "OnNight"))
		kids.append(UiD.row(MapLoader.ids().map(func(id: String) -> Control: return UiD.button(str(Data.map(id).get("name", id)), func() -> void:
			win.host.close()
			App.quick_play({"map": id})))))
	kids.append(UiD.label("Changes at once, also in a running game. Only your own screen: friends pick for themselves.", "OnNight"))
	return Ui.scroll(UiD.col(kids, 12))

func _card(name: String, what: String, picture: String, amount: float, on: bool) -> Control:
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(480, 270)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists(picture):
		pic.texture = load(picture)
	var b: Button = UiD.button("In use" if on else "Use this", func() -> void:
		WorldLook.choose(amount)
		win.rebuild.call_deferred(), "", on)
	return UiD.card(UiD.col([pic, UiD.label(name, "Big"), UiD.note(what, 460.0), b], 8), "")
