shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, world_vertex_coords;
// Lightning: a white-hot thread with corners in three sizes, side arms that run off it, a body of its colour and a violet breath round it. It strikes
// once, jumps to a second way, thins and falls apart in beads. The instance runs from its origin along its z axis.
// INSTANCE_CUSTOM = born, random, thickness, seconds. COLOR.a = how much it branches. UV2.x = which arm, 0 = the bolt itself.
#include "vfx.gdshaderinc"
varying float v_x;
varying float v_u;
varying float v_k;
varying flat float v_arm;
varying flat float v_seed;
varying vec3 v_tint;
varying flat float v_tip;                            // share of its length over which each end fades: a cut would show the card it is painted on
varying float v_near;                                // the end in my own hand is gone first: no plank across the view
vec2 r2(float n) { return fract(sin(vec2(n * 127.1, n * 311.7)) * 43758.5453) * 2.0 - 1.0; }
float r1(float n) { return fract(sin(n * 91.7) * 43758.5453); }
vec2 corners(float u, float n, float seed) {
	float i = floor(u * n);
	return mix(r2(i + seed), r2(i + 1.0 + seed), fract(u * n));
}
vec2 way(float u, float seed, float jitter) {
	vec2 o = corners(u, 6.0, seed) + corners(u, 16.0, seed + 40.0) * 0.42 + corners(u, 48.0, seed + 90.0 + jitter) * 0.15;
	return o * pow(max(sin(clamp(u, 0.0, 1.0) * 3.14159), 0.0), 0.6);
}
void vertex() {
	float age = clock - INSTANCE_CUSTOM.x;
	float gain = MODEL_MATRIX[0].x;
	bool held = INSTANCE_CUSTOM.w < 0.0;
	float k = held ? 0.0 : age / INSTANCE_CUSTOM.w;
	v_k = k;
	v_near = 1.0;
	v_arm = UV2.x;
	v_u = UV.y;
	v_x = UV.x * 2.0 - 1.0;
	v_seed = INSTANCE_CUSTOM.y;
	v_tint = COLOR.rgb;
	if (k >= 1.0 || k < 0.0 || (UV2.x > 0.5 && r1(INSTANCE_CUSTOM.y * 31.0 + UV2.x) > COLOR.a)) {
		VERTEX = vec3(0.0, -900.0, 0.0);
	} else {
		vec3 a = MODEL_MATRIX[3].xyz, along = MODEL_MATRIX[2].xyz;
		float l = max(length(along), 0.001);
		vec3 dir = along / l;
		vec3 s = normalize(cross(dir, abs(dir.y) > 0.9 ? vec3(1.0, 0.0, 0.1) : vec3(0.0, 1.0, 0.0)));
		vec3 w = cross(s, dir);
		float seed = floor(INSTANCE_CUSTOM.y * 997.0) + (k > 0.30 && gain > 0.5 ? 13.0 : 0.0);
		float jitter = floor(clock * 14.0) * 7.0 * step(0.5, gain);
		float amp = clamp(l * 0.075, 0.03, 0.42);
		if (held) {
			// Move the bends continuously. No retrigger of the strike or its brightness.
			jitter = 0.0;
			float angle = sin(clock * 8.0 + seed) * 0.85 + clock * 3.0;
			s = s * cos(angle) + w * sin(angle);
			w = cross(s, dir);
			amp *= 0.66 + 0.16 * sin(clock * 11.0 + seed);
		}
		float width = min(INSTANCE_CUSTOM.z, l * 0.045); // a short one is thin too, never wider than it is long
		vec3 at, next;
		const float E_ = 1.0 / 48.0;
		if (UV2.x < 0.5) {
			vec2 o = way(UV.y, seed, jitter) * amp, o2 = way(UV.y + E_, seed, jitter) * amp;
			at = a + along * UV.y + s * o.x + w * o.y;
			next = a + along * (UV.y + E_) + s * o2.x + w * o2.y;
		} else {
			float q = seed + UV2.x * 17.0;
			float from = 0.08 + 0.78 * r1(q);
			vec2 o = way(from, seed, jitter) * amp;
			vec2 out_ = r2(q + 3.0);
			vec3 d2 = normalize(dir * 0.75 + s * out_.x + w * out_.y) * clamp(l * (0.10 + 0.20 * r1(q + 5.0)), 0.12, 1.7);
			float amp2 = length(d2) * 0.13;
			vec2 p = (corners(UV.y, 6.0, q) + corners(UV.y, 12.0, q + 9.0 + jitter) * 0.4) * amp2 * min(UV.y * 5.0, 1.0);
			vec2 p2 = (corners(UV.y + 1.0 / 12.0, 6.0, q) + corners(UV.y + 1.0 / 12.0, 12.0, q + 9.0 + jitter) * 0.4) * amp2;
			vec3 root = a + along * from + s * o.x + w * o.y;
			at = root + d2 * UV.y + s * p.x + w * p.y;
			next = root + d2 * (UV.y + 1.0 / 12.0) + s * p2.x + w * p2.y;
			width *= 0.55 * (1.0 - 0.85 * UV.y);
		}
		float far = distance(CAMERA_POSITION_WORLD, at);
		vec3 side = normalize(cross(normalize(next - at + dir * 0.0001) + dir * 1.3, CAMERA_POSITION_WORLD - at) + vec3(1e-5));
		v_near = mix(1.0, smoothstep(1.2, 5.0, far), smoothstep(0.12, 0.45, k));
		// Fade from birth even on the very first frame of a strike.
		v_near *= smoothstep(0.45, 2.1, far) * mix(0.16, 1.0, gain);
		width *= (1.0 + 0.02 * far) * min(far * 0.20, 1.0) * mix(1.15, 0.6, k);
		width *= mix(0.48, 1.0, gain) * mix(0.32, 1.0, smoothstep(0.45, 2.8, far));
		if (held) {
			v_near = mix(0.2, 0.85, gain) * smoothstep(0.12, 0.40, far);
			width = min(INSTANCE_CUSTOM.z, l * 0.045) * clamp(far * 0.22, 0.13, 1.45) * mix(0.65, 1.0, gain);
			if (UV2.x > 0.5) width *= 0.46 * (1.0 - UV.y);
		}
		v_tip = clamp(width * 4.6 / l, 0.015, 0.3);
		VERTEX = at + side * v_x * width * 4.6;
	}
}
void fragment() {
	float x = abs(v_x);
	float die = smoothstep(0.30, 1.0, v_k);
	float n = grain(vec2(v_u * (v_arm > 0.5 ? 0.6 : 2.4) + v_seed * 3.0, v_seed + v_arm * 0.13)).b;
	float beads = smoothstep(die * 1.15 - 0.15, die * 1.15 + 0.12, n);
	float core = smoothstep(0.17 - 0.09 * die, 0.07 - 0.06 * die, x) * beads;
	float body = smoothstep(0.40, 0.14, x) * mix(1.0, beads, 0.6) * (1.0 - die * 0.7);
	float g = 1.0 - x;
	float breath = g * g * g * (1.0 - die) * (1.0 - die);
	vec3 c = vec3(0.30, 0.14, 1.05) * breath * 0.38 + v_tint * body * 1.15;
	c = mix(c, vec3(1.9, 1.85, 1.55), core);
	float ends = smoothstep(1.0, 1.0 - v_tip, v_u) * (v_arm > 0.5 ? 1.0 : smoothstep(0.0, v_tip, v_u)) * v_near;
	float a = max(core * 0.95, body * 0.45) * ends;
	c *= ends;
	breath *= ends;
	if (a + breath < 0.01) discard;
	ALBEDO = c;
	ALPHA = a;
}
