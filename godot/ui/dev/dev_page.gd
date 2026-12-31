extends RefCounted
## One page of the dev panel. A list page returns columns, rows and a detail view; a full page returns full().

const Actions := preload("res://ui/dev/dev_actions.gd")
const UiD := preload("res://ui/dev/dev_ui.gd")
const Glossary := preload("res://ui/dev/dev_glossary.gd")

var win: Control           # dev_window.gd
var page_id: String
var selected: String = ""

func title() -> String:
	return "?"

func list_width() -> float:
	return 330.0

func columns() -> Array:
	return [{"key": "name", "title": "Name"}]

## [{id, cells, icon?, tip?}]. Also what the search field looks through.
func rows() -> Array:
	return []

## Built above the list (filters).
func toolbar() -> Control:
	return null

func detail(_id: String) -> Control:
	return null

## Non null: the page takes all the room itself.
func full() -> Control:
	return null

func button_pressed(_id: String) -> void:
	pass

func tick(_dt: float) -> void:
	pass

## Called when the page is left or the panel closes.
func leave() -> void:
	pass

var ctx: Ctx:
	get: return win.host.ctx if win != null else null

func in_game() -> bool:
	return ctx != null and ctx.playing() and not ctx.me.is_empty()

func dev(cmd: String, opts: Dictionary = {}) -> void:
	win.send(Actions.action("", cmd, opts).message)

func actions(id: String) -> Array:
	var buttons: Array = []
	for a: Dictionary in Actions.for_row(page_id, id):
		buttons.append(win.action_button(a.label, win.send.bind(a.message), a.tip, a.message.cmd == "start_test"))
	return buttons

## Rows of a plain table of named things: {id: {name, ...}}.
static func named_rows(table: Dictionary, icon_family: String, extra: Callable = Callable()) -> Array:
	var out: Array = []
	for id: String in table:
		if not table[id] is Dictionary:
			continue
		var r: Dictionary = table[id]
		var cells: Dictionary = {"name": str(r.get("name", id)), "id": id}
		if extra.is_valid():
			cells.merge(extra.call(id, r), true)
		out.append({"id": id, "cells": cells, "icon": UiIcon.tex(str(r.get("icon", icon_family + id)))})
	return out
