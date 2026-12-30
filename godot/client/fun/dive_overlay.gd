class_name DiveOverlay
extends CanvasLayer
## My head under water (tint, wobble, bubbles, everything muffled) or in steam (milky, warm). Under the HUD: health and ammo stay readable.

const MUFFLED := 620.0                  # Hz
const WATER := {"tint": Color("#0f6f86"), "cover": 0.5, "wobble": 0.011, "bubbles": 1.0}
const STEAM := {"tint": Color("#f3e8dc"), "cover": 0.42, "wobble": 0.002, "bubbles": 0.0}

var water: float = 0.0                 # 0..1, set every frame
var steam: float = 0.0

var _rect := ColorRect.new()
var _m := ShaderMaterial.new()
var _low := AudioEffectLowPassFilter.new()
var _in_air: bool = true
var _k: float = 0.0
var _look: Dictionary = {}

func _init() -> void:
	layer = 1
	_m.shader = preload("res://client/fun/dive.gdshader")
	_rect.material = _m
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	add_child(_rect)
	_low.cutoff_hz = MUFFLED
	_low.resonance = 0.4

func _exit_tree() -> void:
	_muffle(false)

func _process(dt: float) -> void:
	var want: float = maxf(water, steam)
	_k = move_toward(_k, want, dt * (9.0 if want > _k else 3.5))
	_muffle(water > 0.5)
	_rect.visible = _k > 0.01
	if not _rect.visible:
		return
	if want > 0.0:
		_wear(WATER if water >= steam else STEAM)
	_m.set_shader_parameter("amount", _k)
	_m.set_shader_parameter("aspect", _rect.size.x / maxf(1.0, _rect.size.y))

func _wear(look: Dictionary) -> void:
	if look == _look:
		return
	_look = look
	for k: String in look:
		_m.set_shader_parameter(k, look[k])

## One filter in front of everything, there only while my ears are wet.
func _muffle(on: bool) -> void:
	if on == not _in_air:
		return
	_in_air = not on
	for bus: String in ["SFX", "Music", "Voice", "Ambience"]:
		var i: int = AudioServer.get_bus_index(bus)
		if i < 0:
			continue
		if on:
			AudioServer.add_bus_effect(i, _low, 0)
			continue
		for k: int in range(AudioServer.get_bus_effect_count(i) - 1, -1, -1):
			if AudioServer.get_bus_effect(i, k) == _low:
				AudioServer.remove_bus_effect(i, k)
