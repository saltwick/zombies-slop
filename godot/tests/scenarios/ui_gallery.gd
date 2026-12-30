extends Scenario
## Every screen with mock data as pictures in .shots/ui_gallery. --only=hud,glow picks pages, --sizes=1920x1080,1280x720 picks sizes.

func needs_game() -> bool:
	return false

func run(_ctx: Ctx) -> void:
	var g := UiGallery.new()
	add_child(g)
	await g.run()
	check(true, "gallery done")
