shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;
// The hole that was in the can. part 0 = the black ball with a thin violet edge, part 1 = the disc of everything that is on its way in.
uniform float part = 0.0;
instance uniform float power = 1.0;
void fragment() {
	if (part < 0.5) {
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		ALBEDO = mix(vec3(0.004, 0.0, 0.012), vec3(0.72, 0.35, 1.0), rim * 1.2);
		ALPHA = power;
	} else {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float a = atan(p.y, p.x);
		float arms = sin(a * 3.0 + 9.0 / (r + 0.16) + TIME * 7.0) * 0.5 + 0.5;
		float bits = step(0.62, fract(sin(floor(a * 11.0 / PI + TIME * 1.5) * 12.9 + floor(r * 9.0 + TIME * 6.0) * 78.2) * 43758.5));
		float band = smoothstep(0.24, 0.32, r) * smoothstep(1.0, 0.45, r);
		vec3 c = mix(vec3(0.33, 0.08, 0.72), vec3(1.0, 0.72, 0.98), step(0.62, arms));
		// Concentric bands travel inwards. Ink below the leading edge holds up against bright walls.
		float phase = fract(r * 3.6 + TIME * 0.85);
		float edge = smoothstep(0.18, 0.24, phase) * (1.0 - smoothstep(0.41, 0.49, phase));
		float ink = (1.0 - smoothstep(0.47, 0.61, phase)) * smoothstep(0.02, 0.12, phase);
		float rings = smoothstep(0.19, 0.27, r) * (1.0 - smoothstep(0.88, 0.99, r));
		ALBEDO = mix(c * 1.15, mix(vec3(0.055, 0.006, 0.15), vec3(1.5, 0.67, 2.2), edge), ink * rings);
		ALPHA = max(band * (0.2 + 0.44 * step(0.45, arms) + 0.3 * bits * arms), ink * rings) * power;
	}
}
