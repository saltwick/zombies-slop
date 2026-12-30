// Sniper scope: black outside a round lens, thin cross, thick posts, mil dots, a red point.
shader_type canvas_item;
uniform float open = 1.0;
uniform float aspect = 1.78;
const float R = 0.41;

float line(float d, float w, float px) { return 1.0 - smoothstep(w, w + px, abs(d)); }

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float px = fwidth(p.y), r = length(p);
	float dark = smoothstep(0.27, 0.40, r) * 0.45 + smoothstep(R - 0.012, R, r);
	vec3 c = mix(vec3(0.02, 0.03, 0.04), vec3(0.0), smoothstep(R, R + 0.08, r));
	float ring = line(r - (R - 0.003), 0.0012, px);
	c = mix(c, vec3(0.90, 0.64, 0.29), ring * 0.5 * step(r, R));
	float inside = step(r, R);
	float ink = max(line(p.y, 0.0004, px), line(p.x, 0.0004, px));
	ink = max(ink, line(p.y, 0.003, px) * step(0.13, abs(p.x)));
	ink = max(ink, line(p.x, 0.003, px) * step(0.13, p.y));
	for (int i = 1; i <= 3; i++) {
		float d = float(i) * 0.034;
		ink = max(ink, 1.0 - smoothstep(0.0026, 0.0026 + px, length(vec2(abs(p.x) - d, p.y))));
		ink = max(ink, 1.0 - smoothstep(0.0026, 0.0026 + px, length(vec2(p.x, p.y - d))));
	}
	float a = clamp(max(dark, max(ink * inside * 0.92, ring * 0.5)), 0.0, 1.0);
	c = mix(c, vec3(0.02, 0.04, 0.05), ink * inside);
	float dot_ = 1.0 - smoothstep(0.0018, 0.0018 + px * 1.5, r);
	c = mix(c, vec3(1.0, 0.2, 0.15), dot_);
	a = max(a, dot_);
	COLOR = vec4(c, a * open);
}
