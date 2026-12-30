shader_type spatial;
render_mode unshaded, cull_disabled;
// Neon tubes on single models and signs: white core, coloured skin, buzz. The world mesh has its own neon glow code.
uniform vec3 color : source_color = vec3(1.0, 0.35, 0.8);
uniform float gain = 2.4;
uniform float on = 1.0;
void fragment() {
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float buzz = fract(sin(floor(TIME * 13.0) + floor(NODE_POSITION_WORLD.x)) * 43758.5) > 0.98 ? 0.4 : 1.0;
	ALBEDO = mix(color * 0.18, mix(color, vec3(1.0), core * 0.6) * gain * buzz, on);
}
