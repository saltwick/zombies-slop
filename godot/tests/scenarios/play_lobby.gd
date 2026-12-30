extends Scenario
## (The real pointer belongs to the desktop, so the shift is set by hand.)
## The painted night has to stay behind the lobby wherever the pointer is: its layers follow the mouse and once left the screen with it.

func needs_game() -> bool:
	return false

func run(_c: Ctx) -> void:
	App.host({"closed": true})
	await until(func() -> bool: return App.state == "lobby", 8.0)
	await wait(0.6)
	for at: Vector2 in [Vector2(0.1, 0.1), Vector2(0.9, 0.9), Vector2(0.5, 0.95)]:
		var b: PaperBackdrop = (App.ui as UiRoot).base.get_child(0) as PaperBackdrop
		b._shift = at - Vector2(0.5, 0.5)
		b.set_process(false)
		for i: int in b._layers.size():
			b._layers[i].position = -b._shift * (4.0 + i * 9.0)
		await wait(0.1)
		await shot("lobby_%d_%d" % [int(at.x * 100), int(at.y * 100)])
		var img: Image = get_viewport().get_texture().get_image()
		var c: Color = img.get_pixel(int(img.get_width() * 0.47), 4)
		check(absf(c.b - c.r) > 0.03, "painted background with the pointer at %s: %s" % [at, c])
