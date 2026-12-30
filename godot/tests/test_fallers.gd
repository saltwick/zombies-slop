extends TestCase
## Zombies on their way down a Pocket Hole, client/crowd/fallers.gd.
const Fallers := preload("res://client/crowd/fallers.gd")
const Model := preload("res://client/crowd/model.gd")

func test_the_shader_still_fits() -> void:
	var code: String = Fallers.below(Model.SHADER.code)
	for part: String in ["depth_draw_always", "DEPTH = real_depth", "v_hole = vec4", "ALPHA = 1.0", "float dim"]:
		ok(code.contains(part), "has " + part)
	ok(not code.contains("VERTEX += COLOR.xyz"), "the place of the velocity holds the hole")

func test_the_way_down() -> void:
	var from := Vector3(1.8, 0, 0)
	var to := Vector3(0.6, 0, 0)
	near(Fallers.way(from, to, 0.0).x, 1.8, 0.001, "starts where it stood")
	near(Fallers.way(from, to, 0.2).x, 0.6, 0.001, "is over the hole")
	ok(Fallers.way(from, to, 0.3).y > 0.05, "hangs in the air")
	ok(Fallers.way(from, to, 0.44).y > -0.01, "until it notices")
	ok(Fallers.way(from, to, 1.0).y < -2.0, "and drops")
	ok(Fallers.way(from, to, 1.6).y < -Fallers.DEEP, "out of sight")
