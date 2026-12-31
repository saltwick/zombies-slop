extends TestCase

func test_survey_cover() -> void:
	# Test the planner itself, with no renderer, uv or third-party packages.
	var code := """
from survey_cover import cover
masks = [0b001111, 0b010011, 0b101100, 0b101100]
for _ in range(2):
    # First pick covers four, then the two smaller views make it redundant.
    assert cover(masks, 1, 1) == ([1, 2], 63)
assert cover(masks, 0.6, 1) == ([0], 63)
assert cover(masks, 1, 2) == ([0], 63)
assert cover([], 1, 1) == ([], 0)
"""
	var output: Array = []
	var status := OS.execute("python3", ["-B", "-c", "import sys; sys.path.insert(0, 'tools/maps')\n" + code], output, true)
	eq(status, 0, "area cover, stable ties, reverse deletion and stopping " + "".join(output))
