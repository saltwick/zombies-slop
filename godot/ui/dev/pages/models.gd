extends "res://ui/dev/dev_page.gd"
## Every entry of data/assets.json in a viewer: animations, triangles, LODs.

const Viewer := preload("res://ui/dev/dev_viewer.gd")

func title() -> String:
	return "Models"

func list_width() -> float:
	return 360.0

func columns() -> Array:
	return [{"key": "name", "title": "Name"}, {"key": "group", "title": "group", "width": 64}, {"key": "lods", "title": "LODs", "width": 44, "align": HORIZONTAL_ALIGNMENT_RIGHT}]

func rows() -> Array:
	var out: Array = []
	for group: String in Data.t("assets"):
		var list: Variant = Data.t("assets")[group]
		if not list is Dictionary:
			continue
		for id: String in list:
			if _is_lod(list, id):
				continue
			out.append({"id": "%s:%s" % [group, id], "cells": {"name": id, "group": group, "lods": float(_lods(group, id).size())}})
	return out

static func _is_lod(list: Dictionary, id: String) -> bool:
	var at: int = id.rfind("_lod")
	return at > 0 and id.substr(at + 4).is_valid_int() and list.has(id.left(at))

## [[name, path]] from the full model down: listed entries first, then files beside it.
static func _lods(group: String, id: String) -> Array:
	var list: Dictionary = Data.t("assets").get(group, {})
	var path: String = str(list.get(id, ""))
	var out: Array = [["lod0", path]]
	for n: int in range(1, 4):
		var key: String = "%s_lod%d" % [id, n]
		var file: String = str(list.get(key, path.get_basename() + "_lod%d.glb" % n))
		if ResourceLoader.exists(file):
			out.append(["lod%d" % n, file])
	return out

func detail(key: String) -> Control:
	var group: String = key.get_slice(":", 0)
	var id: String = key.get_slice(":", 1)
	var lods: Array = _lods(group, id)
	var path: String = lods[0][1]
	var box: VBoxContainer = UiD.col([UiD.title(id, group)], 8)
	box.add_child(UiD.note(path))
	if not ResourceLoader.exists(path):
		box.add_child(UiD.note("MISSING: the file is not there."))
		return box
	var rows_: Array = []
	for l: Array in lods:
		var node: Node = (load(l[1]) as PackedScene).instantiate()
		var meshes: int = node.find_children("*", "MeshInstance3D", true, false).size()
		var surfaces: int = 0
		for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			surfaces += m.mesh.get_surface_count() if m.mesh else 0
		rows_.append([l[0], str(Viewer.tris(node)), str(meshes), str(surfaces), str(l[1]).get_file()])
		node.free()
	box.add_child(Viewer.make((load(path) as PackedScene).instantiate(), Vector2(0, 420)))
	box.add_child(UiD.table(["LOD", "triangles", "meshes", "surfaces", "file"], rows_))
	return box
