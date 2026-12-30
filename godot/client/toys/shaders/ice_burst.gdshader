shader_type spatial;
render_mode cull_back, shadows_disabled;
// Crystals that shoot out of the floor and sink back. CUSTOM0.x = distance from the middle 0..1, .y random. age in seconds.
instance uniform float age = 0.0;
instance uniform float stay = 1.5;
varying float v_up;
void vertex() {
	float t = age - CUSTOM0.x * 0.12;
	float k = clamp(t / 0.13, 0.0, 1.0) - 1.0;
	float up = (1.0 + 2.7 * k * k * k + 1.7 * k * k) * (1.0 - smoothstep(stay * (0.8 + 0.2 * CUSTOM0.y), stay + 0.35, age));
	v_up = clamp(VERTEX.y, 0.0, 1.5);
	VERTEX.y = mix(-0.4, VERTEX.y, clamp(up, 0.0, 1.2));
}
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(vec3(0.05, 0.3, 0.55), vec3(0.55, 0.95, 1.0), v_up * 0.8);
	EMISSION = ALBEDO * 0.45 + vec3(0.5, 0.95, 1.0) * rim * 0.8;
	ROUGHNESS = 0.2;
}
