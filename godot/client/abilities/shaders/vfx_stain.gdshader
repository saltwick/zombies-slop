shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_test_disabled, cull_front, shadows_disabled;
// What magic leaves on floors and walls, painted on whatever is solid inside a flat box: soot, frost, cracks, fronts that run outwards, light.
// Transform: y = away from the surface. INSTANCE_CUSTOM = born, kind + 16 * palette, seconds, random. COLOR.a = strength.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "vfx.gdshaderinc"
#include "ground.gdshaderinc"
const int SCORCH = 0, FROST = 1, CRACK = 2, FRONT = 3, FORK = 4, SHINE = 5, RUNE = 6, SPLAT = 7;
varying flat vec4 v_data;
varying flat vec4 v_tint;
varying flat vec3 v_x;
varying flat vec3 v_y;
varying flat vec3 v_z;
varying flat vec3 v_o;
void vertex() {
	v_data = INSTANCE_CUSTOM;
	v_tint = COLOR;
	v_o = MODEL_MATRIX[3].xyz;
	v_x = MODEL_MATRIX[0].xyz / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	v_y = MODEL_MATRIX[1].xyz / dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
	v_z = MODEL_MATRIX[2].xyz / dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz);
}
void fragment() {
	float age = clock - v_data.x;
	float k = age / v_data.z;
	if (k < 0.0 || k >= 1.0) discard;
	vec3 w = ground_at(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	vec3 d = w - v_o;
	vec3 l = vec3(dot(d, v_x), dot(d, v_y), dot(d, v_z)) * 2.0;
	if (max(abs(l.x), max(abs(l.y), abs(l.z))) > 1.0) discard;
	vec3 flat_ = normalize(cross(dFdx(w), dFdy(w)));
	int code = int(v_data.y + 0.5);
	int kind = code % 16, tone = code / 16;
	vec2 q = l.xz;
	float r = length(q);
	float ang = atan(q.y, q.x);
	float size = 1.0 / length(v_x) * 0.5;                               // metres to the edge
	vec2 seed = vec2(v_data.w * 5.1, v_data.w * 9.7);
	vec4 n = grain(q * size * 0.16 + seed);
	vec4 m = grain(q * size * 0.42 + seed.yx);
	vec3 up = normalize(v_y);
	vec3 lit = world_light(w, up);
	float high = (1.0 - smoothstep(0.55, 1.0, abs(l.y))) * smoothstep(0.35, 0.65, abs(dot(flat_, up)));
	vec3 c = vec3(0.0);
	float a = 0.0, solid = 1.0;
	if (kind == SCORCH) {
		float body = 1.0 - r + (n.g - 0.5) * 0.55 + (m.g - 0.5) * 0.25;
		float soot = smoothstep(0.08, 0.55, body) * smoothstep(1.0, 0.55, k) * 0.82;
		float cool = smoothstep(0.0, 0.42, k);
		float vein = smoothstep(0.62 + cool * 0.36, 0.86 + cool * 0.3, m.a * 0.7 + n.a * 0.3) * smoothstep(0.2, 0.55, body);
		float glow = max(vein, (1.0 - smoothstep(0.0, 0.10, k)) * smoothstep(0.1, 0.6, body) * 0.45) * (1.0 - cool);
		c = vec3(0.030, 0.018, 0.020) * (lit + 0.2) * soot + pal(tone, 0.16 + glow * 0.42) * glow;
		a = max(soot, glow * 0.6);
	} else if (kind == FROST) {
		float grow = 1.0 - pow(1.0 - clamp(age / 0.35, 0.0, 1.0), 3.0);
		float needles = abs(fract(ang * 13.0 / 6.2831 + v_data.w + (n.r - 0.5) * 0.35) - 0.5) * 2.0;
		float body = grow * (0.72 + 0.28 * needles * needles) + (n.g - 0.5) * 0.28 - r;
		float e = smoothstep(0.0, 0.07, body);
		float vein = smoothstep(0.62, 0.86, m.a);
		vec3 ice = mix(vec3(0.16, 0.52, 0.82), vec3(0.62, 0.90, 1.0), smoothstep(0.25, 0.8, n.g));
		ice = mix(ice, vec3(0.95, 1.0, 1.02), max(vein * 0.8, 1.0 - smoothstep(0.03, 0.14, body)));
		a = e * smoothstep(1.0, 0.6, k + (n.g - 0.5) * 0.25) * 0.88;
		c = ice * (lit * 0.7 + 0.42) * a;
	} else if (kind == CRACK) {
		float grow = 1.0 - pow(1.0 - clamp(age / 0.12, 0.0, 1.0), 2.0);
		float wob = ang + (n.r - 0.5) * 1.5 * r + (m.r - 0.5) * 0.5;
		float arms = 9.0;
		float idx = floor(wob * arms / 6.2831);
		float mine = fract(sin(idx * 41.3 + v_data.w * 77.0) * 4375.5);
		float line = abs(fract(wob * arms / 6.2831) - 0.5) * r * 6.2831 / arms * size;      // metres from the middle of the crack
		float len = (0.45 + 0.55 * mine) * grow;
		float wide = 0.075 * (1.0 - r / len) * smoothstep(0.0, 0.12, r) + 0.012;
		float gap = smoothstep(wide, wide * 0.45, line) * step(r, len);
		float pit = smoothstep(0.24, 0.12, r + (m.g - 0.5) * 0.14);
		gap = max(gap, pit);
		float dust = smoothstep(0.55, 0.0, r + (n.g - 0.5) * 0.5) * 0.45;
		float glow = gap * smoothstep(0.55, 0.0, k) * v_tint.r;
		float stay = smoothstep(1.0, 0.7, k);
		c = vec3(0.02, 0.014, 0.022) * gap * stay + vec3(0.05, 0.04, 0.045) * dust * stay * (1.0 - gap) + pal(tone, 0.35 + 0.5 * glow) * glow;
		a = max(gap * 0.95, dust) * stay;
	} else if (kind == FRONT) {                                          // a thick torn front that runs outwards and thins
		float front = 1.0 - pow(1.0 - k, 1.6);
		float wide = mix(0.34, 0.16, k);
		float behind = (front - r + (n.g - 0.5) * 0.16) / wide;
		float body = smoothstep(-0.12, 0.10, behind) * smoothstep(1.0, 0.15, behind);
		float heat = body * (0.55 + 0.6 * m.g) - smoothstep(0.35, 1.0, k) * 0.75;
		a = smoothstep(0.05, 0.3, heat);
		a *= 0.72;
		c = pal(tone, heat * 0.62) * a;
		solid = 0.7;
	} else if (kind == FORK) {
		float grow = clamp(age / 0.08, 0.0, 1.0);
		float wob = ang + (n.r - 0.5) * 2.6 * r + (m.r - 0.5) * 0.9 * r;
		float line = 9.0;
		for (int i = 0; i < 2; i++) {
			float arms = i == 0 ? 7.0 : 15.0;
			float from = i == 0 ? 0.0 : 0.32;
			float x = abs(fract(wob * arms / 6.2831 + float(i) * 0.31) - 0.5) * r * 6.2831 / arms * size;
			line = min(line, x + (r < from ? 9.0 : 0.0) + float(i) * 0.012);
		}
		float len = grow * (0.72 + 0.28 * sin(ang * 5.0 + v_data.w * 30.0));
		float body = step(r, len) * (1.0 - r / max(len, 0.01));
		float core = smoothstep(0.055, 0.012, line) * step(0.01, body);
		float halo = smoothstep(0.22, 0.0, line) * smoothstep(0.0, 0.3, body) * 0.5;
		float live = smoothstep(0.32, 0.0, k);
		float soot = smoothstep(0.09, 0.02, line) * step(0.01, body) * smoothstep(1.0, 0.6, k) * 0.7;
		c = vec3(0.03, 0.02, 0.04) * soot + (pal(tone, 0.34 + 0.24 * core) * core + PALS[tone * 4] * halo) * live;
		a = max(soot, core * live);
	} else if (kind == SHINE) {
		float g = max(0.0, 1.0 - r);
		a = g * g * smoothstep(0.0, 0.06, k) * (1.0 - k) * high;
		c = pal(tone, 0.45) * a * 0.75;
		solid = 0.0;
	} else if (kind == RUNE) {                                            // a big cross of light, and a thin ring as far as it hurts. COLOR.r: 1 = it opens, 0 = it is there
		float open_ = mix(1.0, 1.0 - pow(1.0 - clamp(age / 0.35, 0.0, 1.0), 3.0), v_tint.r);
		float px = 1.5 * max(length(dFdx(q)), length(dFdy(q)));
		float in_ = cross_in(vec2(q.x, -q.y - 0.22), 0.70 * open_, 0.62 * open_, 1.17 * open_);
		float body = smoothstep(-px, px, in_);
		float line = body * smoothstep(0.055 + px, 0.035, in_);
		float fill = body * (0.72 + 0.28 * n.g);
		float halo = smoothstep(-0.16, 0.0, in_) * (1.0 - body) * 0.38;
		float far = open_ * 0.97 - r;
		float hoop = smoothstep(-px, px, far) * smoothstep(0.035 + px, 0.022, far);
		float shade = smoothstep(-px, px, far) * 0.42 * (1.0 - body);        // the floor round it steps back, so it reads on white tiles too
		float stay = smoothstep(1.0, 0.6, k);
		float e = max(max(line, fill), max(halo, hoop * 0.8));
		c = (pal(tone, 0.40 + 0.22 * n.g + 0.12 * m.g) * fill * mix(1.0, 0.62, v_tint.r) + PALS[tone * 4 + 3] * (line * 0.9 + hoop * 0.45) + PALS[tone * 4 + 1] * halo) * stay;
		a = max(max(body * 0.92, max(halo * 0.3, hoop * 0.7)), shade) * stay;
	} else {                                                              // SPLAT
		float body = 0.80 - r + (n.g - 0.5) * 0.75 + (m.g - 0.5) * 0.25;
		a = smoothstep(0.0, 0.08, body) * smoothstep(1.0, 0.65, k + (n.g - 0.5) * 0.3) * smoothstep(0.0, 0.03, k);
		c = mix(v_tint.rgb * 0.6, v_tint.rgb * 1.1, smoothstep(0.05, 0.35, body)) * (lit * 0.85 + 0.22) * a;
	}
	float s = v_tint.a * high;
	if (a * s < 0.004) discard;
	ALBEDO = c * s;
	ALPHA = clamp(a * solid * s, 0.0, 1.0);
}
