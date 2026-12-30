class_name GunFeel
extends RefCounted
## data/gun_feel.json: class defaults plus what one gun overrides.

static var _cache: Dictionary = {}

static func of(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var t: Dictionary = Data.t("gun_feel")
	var classes: Dictionary = t.get("classes", {})
	var own: Dictionary = (t.get("guns", {}) as Dictionary).get(id, {})
	var out: Dictionary = (classes.get("base", {}) as Dictionary).duplicate(true)
	_merge(out, classes.get(str(own.get("class", "rifle")), {}))
	_merge(out, own)
	_cache[id] = out
	return out

static func _merge(into: Dictionary, from: Dictionary) -> void:
	for k: String in from:
		into[k] = from[k] # parts and anims are replaced as a whole, so a table row says all there is

static func forget() -> void:
	_cache.clear()

static func v3(a: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	return Vector3(a[0], a[1], a[2]) if a is Array and (a as Array).size() >= 3 else fallback

static func rad3(a: Variant) -> Vector3:
	return v3(a) * (PI / 180.0)
