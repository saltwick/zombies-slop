shader_type spatial;
// The mark over a zombie that is about to hit. Bright and unlit, so it also works in the dark. UV.x: 0 outline, 1 mark.
render_mode unshaded, cull_disabled, shadows_disabled;

void fragment() {
	ALBEDO = mix(vec3(0.012, 0.007, 0.03), vec3(1.5, 0.12, 0.02), UV.x);
}
