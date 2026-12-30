class_name TestCase
extends RefCounted
## Base for tests/test_*.gd. Every method starting with test_ runs on a fresh instance; it may await.

var fails: PackedStringArray = []
var tree: SceneTree

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails.append(what)

func eq(got: Variant, want: Variant, what: String) -> void:
	ok(got == want, "%s: got %s, want %s" % [what, got, want])

func near(got: float, want: float, eps: float, what: String) -> void:
	ok(absf(got - want) <= eps, "%s: got %f, want %f +- %f" % [what, got, want, eps])
