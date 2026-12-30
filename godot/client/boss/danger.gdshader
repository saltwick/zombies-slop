shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;
// Where it is going to hurt. Red-orange = leave, yellow = jump over it. Each kind has its own shape, colour only repeats it.
// kind 0 circle that fills up · 1 lane with arrows · 2 fan in front of him · 3 whirl that drags you in, red where he bites · 4 beams that turn
#include "res://client/abilities/shaders/ground.gdshaderinc"
instance uniform vec4 at = vec4(0.0);      // middle on the floor, w = radius or length
instance uniform float kind = 0.0;
instance uniform float k = 0.0;            // 0 warned .. 1 lands
instance uniform float turn = 0.0;         // yaw: forward is (sin, cos)
instance uniform vec4 more = vec4(0.0);    // lane x half width · whirl x bite radius · beams x how many, y half width, z running (0/1), w which way they turn
const vec3 HURT = vec3(1.0, 0.045, 0.012);
const vec3 JUMP = vec3(1.0, 0.66, 0.02);
const float TURN = 6.2831853;

void fragment() {
	vec3 w = ground_at(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	vec3 q = w - at.xyz;
	if (abs(q.y) > 1.1) discard;
	// Only on what one can stand on: no paint on legs and pillars. fwidth would be 0 on flat floor, so take the plane of the pixel.
	vec3 flat_ = normalize(cross(dFdy(w), dFdx(w)));
	if (abs(flat_.y) < 0.75) discard;
	float r = length(q.xz), R = at.w;
	float s = sin(turn), c = cos(turn);
	vec2 p = vec2(q.x * c - q.z * s, q.x * s + q.z * c);          // y = forward
	int what = int(kind + 0.5);
	vec3 col = HURT;
	float ink = 0.0, fill = 0.0, dark = 0.0;
	float beat = 0.5 + 0.5 * sin(TIME * mix(7.0, 22.0, k));
	if (what == 0) {
		if (r > R) discard;
		float a = atan(p.x, p.y);
		float line = 0.09 + R * 0.02;
		ink = 1.0 - smoothstep(line * 0.7, line, abs(r - R + line));
		float teeth = R - line * 2.0 - (R * 0.16) * (1.0 - 2.0 * abs(fract(a * floor(6.0 + R * 2.5) / TURN) - 0.5));
		ink = max(ink, smoothstep(teeth - 0.02, teeth + 0.02, r) * step(r, R));
		float grow = R * k;
		fill = 0.28 + 0.34 * step(r, grow);
		ink = max(ink, smoothstep(grow - 0.24, grow - 0.04, r) * step(r, grow) * 0.85);
		dark = 0.35;
	} else if (what == 1) {
		float W = more.x, L = R;
		if (abs(p.x) > W || p.y < -0.6 || p.y > L) discard;
		ink = step(W - 0.22, abs(p.x));
		float arrow = fract((p.y - abs(p.x) * -0.55) * 0.28 - TIME * 1.5);
		fill = 0.24 + 0.58 * step(0.6, arrow) * smoothstep(0.0, 1.5, p.y);
		fill += 0.16 * step(p.y, L * k);
		ink = max(ink, smoothstep(L - 0.6, L - 0.3, p.y));
		dark = 0.3;
	} else if (what == 2) {
		if (r > R) discard;
		float ahead = p.y / max(r, 0.01);
		if (ahead < 0.1) discard;
		ink = max(smoothstep(R - 0.3, R - 0.18, r), 1.0 - smoothstep(0.12, 0.2, (ahead - 0.1) * r));
		float claw = step(0.62, fract(atan(p.x, p.y) * 2.2 + r * 0.13)) * smoothstep(0.8, 2.2, r);
		fill = 0.28 + 0.3 * step(r, R * k) + 0.2 * claw;
		dark = 0.3;
	} else if (what == 3) {
		if (r > R) discard;
		float bite = more.x;
		float a = atan(p.x, p.y) / TURN;
		float arm = fract(a * 5.0 + log(r + 0.4) * 1.5 + TIME * 1.1);
		float band = smoothstep(0.5, 0.62, arm) * (1.0 - smoothstep(0.9, 1.0, arm));
		col = mix(HURT, vec3(0.6, 0.42, 0.9), smoothstep(bite - 0.1, bite + 0.1, r));
		ink = band * (r < bite ? 0.7 : 0.34 * (1.0 - smoothstep(bite, R, r)) + 0.05) * smoothstep(0.0, 0.25, k);
		float edge = 1.0 - smoothstep(0.12, 0.2, abs(r - bite));
		if (edge > 0.0) col = mix(col, HURT, edge);
		ink = max(ink, edge);
		fill = r < bite ? 0.28 + 0.15 * beat : 0.0;
		dark = r < bite ? 0.4 : 0.12 * k;
	} else {
		if (r < 1.5 || r > R) discard;
		col = JUMP;
		float part = TURN / more.x;
		float a = mod(atan(q.x, q.z) - turn + part * 0.5, part) - part * 0.5;       // to the nearest beam
		float side = sin(a) * r, along = cos(a) * r;
		if (along < 0.0) discard;
		float wide = more.y;
		if (more.z > 0.5) {
			ink = 1.0 - smoothstep(wide * 0.8, wide, abs(side));
			fill = (1.0 - smoothstep(wide, wide * 2.2, abs(side))) * 0.35;
			dark = 0.0;
		} else {                                                                    // warned: dashed lines, arrows say which way they will turn
			float dash = step(0.35, fract(along * 0.5 - TIME * 1.2));
			ink = (1.0 - smoothstep(wide * 0.55, wide * 0.7, abs(side))) * dash * (0.5 + 0.5 * k);
			float ahead = side * more.w - 0.9;
			float head = abs(fract(along / 4.0) - 0.5) * 4.0;
			ink = max(ink, step(0.0, ahead) * step(ahead + head * 1.1, 0.95) * 0.9);
			dark = 0.0;
		}
		if (ink + fill < 0.02) discard;
	}
	float al = clamp(max(ink, fill), 0.0, 1.0);
	float shade = max(dark, 0.0) * (1.0 - al);
	ALBEDO = mix(vec3(0.03, 0.0, 0.02), col * (0.95 + ink * (0.75 + 0.35 * beat)), al / max(al + shade, 0.001));
	ALPHA = clamp(al * 0.92 + shade, 0.0, 0.95);
	if (ALPHA < 0.01) discard;
}
