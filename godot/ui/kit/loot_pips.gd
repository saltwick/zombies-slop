class_name LootPips
extends Control
## Rarity of knives and gloves: one to five stars, so it reads without colour.

const ORDER: Array[String] = ["grey", "blue", "purple", "pink", "gold"]
var rare: String = "grey"

static func make(id: String) -> LootPips:
	var p := LootPips.new()
	p.rare = id
	p.custom_minimum_size = Vector2(16.0 * (ORDER.find(id) + 1) + 6, 20)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = MOUSE_FILTER_IGNORE
	return p

func _draw() -> void:
	for i: int in ORDER.find(rare) + 1:
		Sketch.shape(get_canvas_item(), Sketch.star(Vector2(10 + i * 16, 10), 9, 4.4, 5, i), Pal.LOOT.get(rare, Pal.GREY), 2.0, Vector2.ZERO)
