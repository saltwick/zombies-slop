extends "res://ui/dev/dev_page.gd"
## A narrow dock keeps the scene in view. The game clock may be paused while the shaders update.
const SLIDERS := {
	"strength": ["Strength", 0.0, 1.0], "exposure": ["Exposure", 0.4, 1.8],
	"contrast": ["Contrast", 0.5, 1.8], "saturation": ["Saturation", 0.0, 2.0],
	"density": ["Fog density", 0.0, 3.0], "lamps": ["Lamp brightness", 0.0, 2.5],
	"bloom": ["Bloom", 0.0, 3.0], "outline": ["Outline strength", 0.0, 3.0],
	"vignette": ["Vignette", 0.0, 1.0], "grain": ["Film grain", 0.0, 0.5],
}
var _name: Label

func title() -> String:
	return "Shaders"

func rows() -> Array:
	var out: Array = []
	for id: String in WorldLook.PRESETS:
		out.append({"id": id, "cells": {"name": id}})
	return out

func detail(id: String) -> Control:
	return UiD.row([UiD.button("Use " + id, _pick.bind(id))])

func _pick(id: String) -> void:
	WorldLook.apply(WorldLook.PRESETS[id])
	win.answer("Using " + id)
	win.rebuild.call_deferred()

func _change(value: Variant, key: String) -> void:
	var settings := WorldLook.values().duplicate()
	settings[key] = "#" + value.to_html(false) if value is Color else value
	WorldLook.apply(settings)
	_name.text = "Custom"

func _copy() -> void:
	DisplayServer.clipboard_set("Dead Silly shaders " + JSON.stringify(WorldLook.values(), "", true, false))
	win.answer("Copied shader values")

func full() -> Control:
	var v := WorldLook.values()
	_name = UiD.label("Custom", "Big")
	var choices: Array = []
	for id: String in WorldLook.PRESETS:
		if WorldLook.DEFAULTS.merged(WorldLook.PRESETS[id], true) == v:
			_name.text = id
		choices.append(UiD.button(id, _pick.bind(id)))
	var box := UiD.col([_name, UiD.flow(choices), UiD.row([UiD.button("Back to default", _pick.bind("Darker")),
		UiD.button("Copy these values", _copy)])], 8)
	for key: String in SLIDERS:
		var row: Array = SLIDERS[key]
		var line := UiD.slider(row[0], row[1], row[2], 0.01, v[key], _change.bind(key), 188)
		line.get_child(0).custom_minimum_size.x = 124
		box.add_child(line)
	var colors := UiD.row([], 12)
	for key: String in ["shadows", "lights", "fog"]:
		var picker := ColorPickerButton.new()
		picker.edit_alpha = false
		picker.color = Color(str(v[key]))
		picker.custom_minimum_size = Vector2(115, 35)
		picker.color_changed.connect(_change.bind(key))
		colors.add_child(UiD.col([UiD.label(key.capitalize(), "Strong"), picker]))
	box.add_child(colors)
	if not Settings.value("glow"):
		box.add_child(UiD.note("Bloom is off in picture settings."))
	box.add_child(UiD.note("Saved on this computer." if Args.identity != null else "Preview only in this session."))
	if ctx == null and App.state == "menu":
		box.add_child(UiD.label("Start alone with this look", "Strong"))
		box.add_child(UiD.flow(MapLoader.ids().map(func(id: String) -> Button: return UiD.button(str(Data.map(id).get("name", id)), func() -> void:
			win.host.close()
			App.quick_play({"map": id})))))
	var dock := Ui.scroll(UiD.card(box, ""))
	dock.custom_minimum_size.x = 424
	dock.size_flags_horizontal = Control.SIZE_FILL
	return UiD.row([dock, Ui.spring()])
