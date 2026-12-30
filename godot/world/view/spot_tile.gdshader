shader_type spatial;
// The slabs of SpotTile: flat paint that reads the same in today's light and in the dark look. COLOR.r = how much of the paint, 0 = ink.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec3 tone : source_color = vec3(1.0);
const vec3 INK = vec3(0.0116, 0.007, 0.0144);

void fragment() {
	ALBEDO = mix(INK, tone, COLOR.r);
}
