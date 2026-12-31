extends "res://ui/dev/dev_page.gd"
## Notes Sam took in the game (dev_feedback.gd), whether they arrived, and the address of the thread they go to.

const Feedback := preload("res://ui/dev/dev_feedback.gd")
var _said: String = ""
var _progress: Label

func title() -> String:
	return "Feedback"

func columns() -> Array:
	return [{"key": "name", "title": "Note"}, {"key": "sent", "title": "Sent", "width": 60}]

func rows() -> Array:
	var out: Array = [{"id": "new", "cells": {"name": "Take one / connect", "sent": ""}}]
	for n: Dictionary in Feedback.notes():
		var words: String = _words(n).replace("\n", " ")
		out.append({"id": n["path"], "cells": {"name": words if words != "" else "(only drawn)", "sent": "yes" if n.get("sent", false) else "no"}})
	return out

func detail(id: String) -> Control:
	return _connect() if id == "new" else _note(id)

func _connect() -> Control:
	var linked: bool = Feedback.good_address(Feedback.address())
	var field := LineEdit.new()
	field.placeholder_text = "Explorer address, for example my-computer:8398"
	field.custom_minimum_size.x = 460
	var kids: Array = [UiD.heading("Say something about what you see"),
		UiD.para("Press F6 anywhere, in the game or in a menu. The picture freezes, you draw on it, write a line and press Enter.", 560.0),
		UiD.row([UiD.button("Take one now (F6)", win.host.take_feedback)]), Ui.gap(0, 8),
		UiD.heading("Connected to the thread" if linked else "Not connected to the thread yet"),
		UiD.para("New notes go straight to the explorer. Send a test to retry any that are waiting." if linked else "Save the explorer address to send all waiting notes with their pictures.", 560.0),
		UiD.row([field, UiD.button("Save", func() -> void:
			if not Feedback.good_address(field.text.strip_edges()):
				_say("Enter the explorer address.")
				return
			_set_address(field.text))])]
	if linked:
		kids.append(UiD.row([UiD.button("Send a test", func() -> void:
			var ok: bool = await win.host.outbox.test()
			_say("It arrived." if ok else "Could not reach the explorer.")), UiD.button("Disconnect", _set_address.bind(""))]))
	_progress = UiD.label(win.host.outbox.progress, "Strong")
	kids.append(_progress)
	kids.append(UiD.label(_said, "Strong"))
	return UiD.col(kids, 8)

func _set_address(url: String) -> void:
	if not Feedback.set_address(url):
		_say("Could not save the address.")
		return
	win.host.outbox.configure(url)
	_say("Disconnected." if url == "" else "Saved.")

func tick(_dt: float) -> void:
	if is_instance_valid(_progress):
		_progress.text = win.host.outbox.progress

static func _words(n: Dictionary) -> String:
	var by: String = "From %s (friend): " % n["from"] if n.has("from") else ""
	return by + str(n.get("words", ""))

func _say(text: String) -> void:
	_said = text
	if win != null:
		win.refresh_detail()

func _note(dir: String) -> Control:
	var n: Variant = Feedback.read_note(dir)
	if not n is Dictionary:
		return UiD.para("This note is gone.")
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(640, 360)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	for f: String in ["shot_marked.png", "shot.png", "shot.jpg"]:
		if FileAccess.file_exists(dir.path_join(f)):
			var img: Image = Image.load_from_file(dir.path_join(f))
			if img != null:
				pic.texture = ImageTexture.create_from_image(img)
				break
	var buttons: Array = [UiD.button("Copy text", func() -> void:
		DisplayServer.clipboard_set(Feedback.paste_text(n, dir)))]
	if not n.get("sent", false) and Feedback.good_address(Feedback.address()):
		buttons.append(UiD.button("Send now", func() -> void:
			win.host.outbox.retry()
			win.rebuild()))
	return UiD.col([pic, UiD.para(_words(n), 640.0), UiD.note("%s, %s %s" % [n.get("time", ""), n.get("map", ""), n.get("room_name", "")]), UiD.row(buttons)], 8)
