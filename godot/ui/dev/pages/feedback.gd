extends "res://ui/dev/dev_page.gd"
## Notes Sam took in the game (dev_feedback.gd), whether they arrived, and the address of the thread they go to.

const Feedback := preload("res://ui/dev/dev_feedback.gd")
var _said: String = ""

func title() -> String:
	return "Feedback"

func columns() -> Array:
	return [{"key": "name", "title": "Note"}, {"key": "sent", "title": "Sent", "width": 60}]

func rows() -> Array:
	var out: Array = [{"id": "new", "cells": {"name": "Take one / connect", "sent": ""}}]
	for n: Dictionary in Feedback.notes():
		var words: String = str(n.get("words", "")).replace("\n", " ")
		out.append({"id": n["dir"], "cells": {"name": words if words != "" else "(only drawn)", "sent": "yes" if n.get("sent", false) else "no"}})
	return out

func detail(id: String) -> Control:
	return _connect() if id == "new" else _note(id)

func _connect() -> Control:
	var linked: bool = Feedback.good_address(Feedback.address())
	var field := LineEdit.new()
	field.secret = true
	field.placeholder_text = "Paste the webhook address here"
	field.custom_minimum_size.x = 460
	var kids: Array = [UiD.heading("Say something about what you see"),
		UiD.para("Press F6 anywhere, in the game or in a menu. The picture freezes, you draw on it, write a line and press Enter.", 560.0),
		UiD.row([UiD.button("Take one now (F6)", win.host.take_feedback)]), Ui.gap(0, 8),
		UiD.heading("Connected to the thread" if linked else "Not connected to the thread yet"),
		UiD.para("Notes go straight into the chat thread." if linked else "Notes are saved, and their text is copied for you to paste into the thread. To send them there by themselves, paste the address once: T3 Code, Settings, Scheduled tasks, \"Dead Silly: feedback from inside the game\".", 560.0),
		UiD.row([field, UiD.button("Save", func() -> void:
			if not Feedback.good_address(field.text.strip_edges()):
				_say("An address starts with http:// or https://")
				return
			Feedback.set_address(field.text)
			_say("Saved. Send a test to be sure."))])]
	if linked:
		kids.append(UiD.row([UiD.button("Send a test", func() -> void:
			var why: String = await Feedback.deliver(win.host, "", {"words": "Test from the dev panel"}, true)
			_say("It arrived." if why == "" else "That did not work: %s" % why)), UiD.button("Disconnect", func() -> void:
			Feedback.set_address("")
			_say("Disconnected."))]))
	kids.append(UiD.label(_said, "Strong"))
	return UiD.col(kids, 8)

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
	for f: String in ["shot_marked.png", "shot.png"]:
		if FileAccess.file_exists(dir.path_join(f)):
			var img: Image = Image.load_from_file(dir.path_join(f))
			if img != null:
				pic.texture = ImageTexture.create_from_image(img)
				break
	var buttons: Array = [UiD.button("Copy text", func() -> void:
		DisplayServer.clipboard_set(Feedback.paste_text(n, dir)))]
	if not n.get("sent", false) and Feedback.good_address(Feedback.address()):
		buttons.append(UiD.button("Send now", func() -> void:
			await win.host.send_feedback(dir, n)
			win.rebuild()))
	return UiD.col([pic, UiD.para(str(n.get("words", "")), 640.0), UiD.note("%s, %s %s" % [n.get("time", ""), n.get("map", ""), n.get("room_name", "")]), UiD.row(buttons)], 8)
