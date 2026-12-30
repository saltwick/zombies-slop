shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// How much weight leans on my ward, round the crosshair: fills from below on both sides. Half = I stand still, full = it cannot be held.
uniform float k = 0.0;
uniform float show_ = 0.0;
uniform float clock = 0.0;
void vertex() {
	vec2 view = VIEWPORT_SIZE;
	POSITION = vec4(VERTEX.xy * 2.0 * 0.16 * vec2(view.y / view.x, 1.0) + vec2(0.0), 1.0, 1.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q), px = fwidth(r);
	float a = abs(atan(q.x, q.y)) / 3.14159;                     // 0 = below, 1 = above
	float band = smoothstep(0.62 - px, 0.62 + px, r) * smoothstep(0.80 + px, 0.80 - px, r);
	float ink = smoothstep(0.58 - px, 0.58 + px, r) * smoothstep(0.84 + px, 0.84 - px, r);
	float gap = smoothstep(0.05, 0.065, a) * smoothstep(0.95, 0.935, a);
	float x = (a - 0.06) / 0.88;
	float full = step(x, k);
	float tick_ = smoothstep(0.018, 0.010, abs(x - 0.5));
	vec3 c = mix(vec3(0.16, 0.85, 0.60), vec3(1.25, 0.80, 0.20), smoothstep(0.3, 0.55, k));
	c = mix(c, vec3(1.35, 0.26, 0.16), smoothstep(0.7, 0.95, k) * (0.8 + 0.2 * sin(clock * 9.0)));
	vec3 col = mix(vec3(0.03, 0.02, 0.06), mix(vec3(0.10, 0.09, 0.16), c, full), band);
	col = mix(col, vec3(1.0, 0.98, 0.92), tick_ * band);
	ALBEDO = col;
	ALPHA = ink * gap * mix(0.45, 0.92, max(full, tick_)) * show_;
}
