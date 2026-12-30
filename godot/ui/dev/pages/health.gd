extends "res://ui/dev/dev_page.gd"
## Data health: the content lint checks run here in GDScript, on the tables the game has loaded.

const Lint := preload("res://ui/dev/dev_lint.gd")

var severity: String = "all"
var _found: Array = []

func title() -> String:
	return "Data health"

func list_width() -> float:
	return 860.0

func columns() -> Array:
	return [{"key": "status", "title": "", "width": 56}, {"key": "check", "title": "check", "width": 90}, {"key": "where", "title": "where", "width": 200}, {"key": "name", "title": "what"}]

func results() -> Array:
	if _found.is_empty():
		_found = Lint.run()
	return _found

func rows() -> Array:
	var out: Array = []
	var list: Array = results()
	for i: int in list.size():
		var r: Dictionary = list[i]
		if severity != "all" and win.query == "" and r["severity"] != severity:
			continue
		out.append({"id": str(i), "color": Pal.RED if r["severity"] == "error" else Pal.GOLD, "color_column": 0, "tip": r["what"], "cells": {"status": r["severity"], "check": r["check"], "where": r["where"], "name": r["what"]}})
	return out

func toolbar() -> Control:
	var errors: int = results().filter(func(r: Dictionary) -> bool: return r["severity"] == "error").size()
	return UiD.row([UiD.choice(["all", "error", "warn"], severity, func(v: String) -> void:
		severity = v
		win.rebuild.call_deferred()), UiD.button("Run again", func() -> void:
		if not in_game() and App.server == null and App._loading == null and App._retired == null:
			Data.reload()
		_found = []
		win.rebuild.call_deferred(), "Outside a game this reads the files again"),
		UiD.label("%d errors, %d warnings" % [errors, results().size() - errors] if not results().is_empty() else "all clean", "OnNight")], 10)

func detail(id: String) -> Control:
	var i: int = int(id)
	if i >= results().size():
		return null
	var r: Dictionary = results()[i]
	return UiD.col([UiD.title(r["where"], r["check"], "", [UiD.chip(r["severity"], Pal.RED if r["severity"] == "error" else Pal.GOLD)]), UiD.para(r["what"], 360),
		UiD.note("tools/content_lint.mjs checks more of the wording rules; this page checks what the running game can see.", 360)], 8)
