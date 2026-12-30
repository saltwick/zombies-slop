extends "res://ui/dev/dev_page.gd"
## Every entry of data/sounds.json with a play button.

var _player: AudioStreamPlayer
var playing: String = ""
var _icon: Texture2D

func title() -> String:
	return "Sounds"

func list_width() -> float:
	return 640.0

func columns() -> Array:
	return [{"key": "name", "title": "Name"}, {"key": "group", "title": "group", "width": 90}, {"key": "bus", "title": "bus", "width": 70},
		{"key": "files", "title": "files", "width": 44, "align": HORIZONTAL_ALIGNMENT_RIGHT}, {"key": "volume", "title": "dB", "width": 44, "align": HORIZONTAL_ALIGNMENT_RIGHT},
		{"key": "alias", "title": "alias", "width": 110}]

func rows() -> Array:
	var out: Array = []
	for id: String in Data.t("sounds"):
		var r: Variant = Data.t("sounds")[id]
		if not r is Dictionary:
			continue
		var files: Array = r.get("files", [])
		out.append({"id": id, "button": _play_icon(), "cells": {"name": id, "group": str(r.get("group", "")), "bus": str(r.get("bus", "")), "files": float(files.size()), "volume": float(r.get("volume", 0)), "alias": str(r.get("alias", ""))}})
	return out

## A Tree draws button textures at their own size, so I shrink one.
func _play_icon() -> Texture2D:
	if _icon == null:
		var img: Image = UiIcon.tex("play").get_image()
		img.resize(18, 18, Image.INTERPOLATE_LANCZOS)
		_icon = ImageTexture.create_from_image(img)
	return _icon

func button_pressed(id: String) -> void:
	play(id)

func _files(id: String) -> Array:
	var r: Dictionary = Data.row("sounds", id)
	if (r.get("files", []) as Array).is_empty() and r.has("alias"):
		r = Data.row("sounds", str(r["alias"]))
	return r.get("files", [])

func play(id: String, file: String = "") -> bool:
	var files: Array = _files(id)
	if file == "":
		if files.is_empty():
			return false
		file = str(files.pick_random())
	if not ResourceLoader.exists(file):
		return false
	if _player == null or not is_instance_valid(_player):
		_player = AudioStreamPlayer.new()
		win.add_child(_player)
	var r: Dictionary = Data.row("sounds", id)
	var pitch: Array = r.get("pitch", [1, 1])
	_player.stream = load(file)
	_player.volume_db = float(r.get("volume", 0))
	_player.pitch_scale = randf_range(float(pitch[0]), float(pitch[1]))
	_player.bus = str(r.get("bus", "Master")) if AudioServer.get_bus_index(str(r.get("bus", ""))) >= 0 else "Master"
	_player.play()
	playing = id
	return true

func stop() -> void:
	if _player != null and is_instance_valid(_player):
		_player.stop()

func leave() -> void:
	stop()

func detail(id: String) -> Control:
	var r: Dictionary = Data.row("sounds", id)
	if r.is_empty():
		return null
	var box: VBoxContainer = UiD.col([UiD.title(id, str(r.get("group", "")))], 8)
	box.add_child(UiD.row([UiD.button("Play (random file, random pitch)", func() -> void: play(id)), UiD.button("Stop", stop)]))
	for f: String in _files(id):
		var there: bool = ResourceLoader.exists(f)
		var length: String = "%.2f s" % (load(f) as AudioStream).get_length() if there else "MISSING"
		box.add_child(UiD.row([UiD.button("Play", func() -> void: play(id, f), "", not there), UiD.label(f.trim_prefix("res://assets/audio/"), "", 14), UiD.label(length, "Note")]))
	if _files(id).is_empty():
		box.add_child(UiD.note("No files."))
	box.add_child(UiD.raw(r, ["files"]))
	return box
