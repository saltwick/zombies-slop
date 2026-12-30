shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A flat disc of living water: the drain that is being fed (mood 0, cyan-green, bubbles) and the open plughole (mood 1).
instance uniform float mood = 0.0;
instance uniform float hot = 0.0;          // 0..1 something just fell in
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) discard;
	float a = atan(p.y, p.x);
	float arm = fract(a * 0.4775 + log(r + 0.1) * 1.1 + TIME * mix(0.35, 1.5, mood));
	float line = smoothstep(0.4, 0.5, arm) * (1.0 - smoothstep(0.65, 0.8, arm));
	float rim = smoothstep(0.86, 0.95, r + 0.03 * sin(a * 9.0 + TIME * 3.0));
	float ring = (1.0 - smoothstep(0.0, 0.1, abs(r - (1.0 - hot)))) * hot;
	vec3 c = mix(vec3(0.01, 0.2, 0.2), vec3(0.1, 0.85, 0.75), line * 0.7);
	ALBEDO = mix(c, vec3(0.8, 1.15, 1.05), max(max(rim, ring), hot * 0.35));
	ALPHA = 0.95;
}
