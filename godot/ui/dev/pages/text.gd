extends "res://ui/dev/dev_page.gd"
## Every string key, and the keys the code asks for that no file has.

const Lint := preload("res://ui/dev/dev_lint.gd")

var only_missing: bool = false

func title() -> String:
	return "Text"

func list_width() -> float:
	return 760.0

func columns() -> Array:
	return [{"key": "name", "title": "Key", "width": 230}, {"key": "status", "title": "status", "width": 90}, {"key": "text", "title": "Text"}]

func rows() -> Array:
	var out: Array = []
	var missing: Dictionary = Lint.missing_keys()
	for key: String in missing:
		out.append({"id": key, "color": Pal.RED, "color_column": 1, "cells": {"name": key, "status": "MISSING", "text": "used in " + ", ".join(missing[key])}})
	if only_missing and win.query == "":
		return out
	var keys: Array = Data.strings.keys()
	keys.sort()
	for key: String in keys:
		var v: Variant = Data.strings[key]
		var status: String = "%d variants" % v.size() if v is Array else "%d entries" % v.size() if v is Dictionary else "ok"
		out.append({"id": key, "cells": {"name": key, "status": status, "text": " / ".join(v) if v is Array else str(v)}})
	return out

func toolbar() -> Control:
	var missing: int = Lint.missing_keys().size()
	return UiD.row([UiD.toggle("only missing", only_missing, func(v: bool) -> void:
		only_missing = v
		win.rebuild.call_deferred()), UiD.label("%d keys, %d missing" % [Data.strings.size(), missing], "OnNight")])

func detail(key: String) -> Control:
	var box: VBoxContainer = UiD.col([UiD.title(key, "string key")], 8)
	if Data.strings.has(key):
		var v: Variant = Data.strings[key]
		for line: Variant in v if v is Array else [v]:
			box.add_child(UiD.card(UiD.para(str(line), 360), "SunkPanel"))
		if v is Array:
			box.add_child(UiD.note("A list: Data.text picks one at random."))
	else:
		box.add_child(UiD.note("No data/strings file has this key. Players would see the key itself."))
	return box
