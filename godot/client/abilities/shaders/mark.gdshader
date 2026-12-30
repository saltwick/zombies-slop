shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;
// Previews and warnings of my spells on the floor. The shape says what it is, the colour only repeats it.
// style 0 landing (two shoe prints) · 1 plain ring with ticks · 2 crosshair of light · 3 shadow of something falling · 4 hole · 5 arrow out · 6 radius that fills up · 7 no
#include "ground.gdshaderinc"
uniform float clock = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec4 at = vec4(0.0);          // middle on the floor, w = radius
instance uniform float style = 0.0;
instance uniform float k = 1.0;                // progress
instance uniform float turn = 0.0;
float shoe(vec2 p) {
	float sole = length(vec2(p.x * 1.9, p.y + 0.05) ) - 0.115 - p.y * 0.06;
	float heel = length(vec2(p.x * 1.6, p.y - 0.16)) - 0.062;
	return min(sole, heel);
}
void fragment() {
	vec3 w = ground_at(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	vec3 q = w - at.xyz;
	if (abs(q.y) > 0.75) discard;
	float r = length(q.xz), R = at.w;
	if (r > R + 0.12) discard;
	float s = sin(turn), c = cos(turn);
	vec2 p = vec2(q.x * c - q.z * s, q.x * s + q.z * c);   // p.y < 0 is forward
	float a = atan(p.x, -p.y);
	float line = 0.05 + R * 0.012;
	float ink = 0.0, fill = 0.0;
	int st = int(style + 0.5);
	float ring = 1.0 - smoothstep(line * 0.6, line, abs(r - R + line));
	if (st == 0) {
		float dash = step(0.3, fract(a * 6.0 / 6.2831 + clock * 0.35));
		ink = ring * dash;
		float f = min(shoe((p - vec2(-0.12, 0.02)) * 1.25), shoe((p - vec2(0.12, -0.04)) * 1.25));
		ink = max(ink, 1.0 - smoothstep(0.0, 0.015, f));
		fill = 0.16;
	} else if (st == 1) {
		ink = ring;
		float tick_ = step(abs(fract(a * 8.0 / 6.2831 + 0.5) - 0.5), 0.09) * step(R - 0.35, r) * step(r, R);
		ink = max(ink, tick_);
		fill = 0.10;
	} else if (st == 2) {
		float dash = step(0.18, fract(a * 4.0 / 6.2831 + 0.09));
		ink = ring * dash;
		float close_ = mix(R * 0.95, R * 0.28, k);
		ink = max(ink, (1.0 - smoothstep(0.03, 0.06, abs(r - close_))) * 0.9);
		ink = max(ink, step(min(abs(p.x), abs(p.y)), 0.03) * step(R * 0.12, r) * step(r, R * 0.3));
		fill = 0.12 + 0.12 * k;
	} else if (st == 3) {
		float grow = R * (0.35 + 0.65 * k);
		ink = ring * step(0.5, fract(a * 9.0 / 6.2831 + clock * 0.2));
		fill = 0.0;
		float sh = 1.0 - smoothstep(grow * 0.72, grow, r);
		ALBEDO = mix(vec3(0.02, 0.0, 0.03), tint.rgb * 1.2, ink);
		ALPHA = max(ink * tint.a, sh * (0.35 + 0.4 * k));
		if (ALPHA < 0.01) discard;
	} else if (st == 4) {
		ink = ring;
		float swirl = step(0.5, fract(a * 2.0 / 6.2831 + r * 0.9 - clock * 0.5));
		fill = 0.28 + 0.25 * swirl;
	} else if (st == 5) {
		ink = ring;
		float head = step(abs(p.x), (p.y + R * 0.55) * 0.9) * step(p.y, 0.0) * step(-R * 0.55, p.y);
		float stem = step(abs(p.x), R * 0.14) * step(-0.01, p.y) * step(p.y, R * 0.5);
		ink = max(ink, max(head, stem) * step(r, R * 0.8));
		fill = 0.12;
	} else if (st == 6) {
		ink = ring * step(0.35, fract(a * 14.0 / 6.2831 - clock * 0.3));
		ink = max(ink, step(r, R * k) * smoothstep(R * k - 0.35, R * k, r));
		fill = 0.05 + 0.06 * step(r, R * k);
	} else {
		ink = ring;
		float x = min(abs(p.x + p.y), abs(p.x - p.y)) * 0.707;
		ink = max(ink, step(x, 0.055) * step(r, R * 0.62));
		fill = 0.12;
	}
	if (st != 3) {
		fill *= 0.30 + 0.70 * r * r / (R * R);                     // open in the middle, denser towards the edge: no lid
		fill = max(fill, 0.34 * exp(-(R - r) * 5.0 / max(0.6, R * 0.35)));
		// a dark line under the bright one: reads on snow, sand and night floor alike
		float al = max(ink, fill * step(r, R));
		if (al < 0.01) discard;
		ALBEDO = tint.rgb * (0.85 + 0.55 * ink);
		ALPHA = al * tint.a;
	}
}
