shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
// Everything soft that flies: flames, smoke, sparks, flakes, stars, glows. The script only says where one starts (client/abilities/vfx.gd), the rest happens here.
// Transform: origin = start, x = speed, y = size at first, size at last, seconds, z = pull upwards, brake, how much longer than wide.
// INSTANCE_CUSTOM = born, kind + 16 * palette, random, how solid.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "vfx.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
const int FLAME = 0, SMOKE = 1, SPARK = 2, FLAKE = 3, STAR = 4, GLOW = 5, WISP = 6, BUBBLE = 7, FEATHER = 8, NOTE = 9;
varying flat int kind;
varying flat int tone;
varying float v_k;
varying flat float v_rnd;
varying flat float v_solid;
varying flat float v_size;
varying vec3 v_lit;

void vertex() {
	float age = clock - INSTANCE_CUSTOM.x;
	vec3 speed = MODEL_MATRIX[0].xyz, size = MODEL_MATRIX[1].xyz, way = MODEL_MATRIX[2].xyz;
	float k = age / max(size.z, 0.001);
	int code = int(INSTANCE_CUSTOM.y + 0.5);
	kind = code % 16;
	tone = code / 16;
	v_k = k;
	v_rnd = INSTANCE_CUSTOM.z;
	v_solid = INSTANCE_CUSTOM.w;
	if (k < 0.0 || k >= 1.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		float brake = max(way.y, 0.001);
		vec3 p = MODEL_MATRIX[3].xyz + speed * (1.0 - exp(-brake * age)) / brake + vec3(0.0, way.x * 0.5 * age * age, 0.0);
		vec3 now = speed * exp(-brake * age) + vec3(0.0, way.x * age, 0.0);
		float r = v_rnd * 6.2831;
		if (kind != SPARK && kind != GLOW) p += vec3(sin(age * 5.0 + r * 3.0), 0.0, cos(age * 4.3 + r * 5.0)) * size.y * 0.16 * k;
		if (kind == FLAKE || kind == FEATHER || kind == NOTE) p += vec3(sin(age * 3.0 + r), cos(age * 2.0 + r * 2.0) * 0.3, cos(age * 2.6 + r * 3.0)) * 0.16;
		float s = mix(size.x, size.y, kind == SPARK || kind == STAR || kind == FLAKE || kind == FEATHER || kind == NOTE ? k : 1.0 - (1.0 - k) * (1.0 - k));
		if (kind == STAR || kind == FLAKE || kind == FEATHER || kind == NOTE) s *= smoothstep(0.0, 0.12, k) * smoothstep(1.0, 0.65, k);
		v_size = s;
		vec4 at = VIEW_MATRIX * vec4(p, 1.0);
		vec2 c = VERTEX.xy * 2.0;
		vec2 dir = (VIEW_MATRIX * vec4(now, 0.0)).xy;
		float fast = length(dir);
		if (way.z > 1.0 && fast > 0.02) {                          // drawn out along its way
			dir /= fast;
			float longer = kind == SPARK ? min(1.0 + (way.z - 1.0) * fast * 0.14, 9.0) : mix(1.0, way.z, clamp(fast / 3.0, 0.0, 1.0));
			c = vec2(dir.y, -dir.x) * c.x + dir * c.y * longer;
		} else {
			float spin = kind == NOTE ? sin(age * 4.0 + r) * 0.35 : kind == FEATHER ? r + sin(age * 2.3 + r) * 0.9 : r + (v_rnd - 0.5) * age * (kind == STAR ? 9.0 : 2.4);
			c = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * c;
		}
		at.xy += c * s;
		VERTEX = at.xyz;
		v_lit = kind == SMOKE || kind == FLAKE || kind == FEATHER ? world_light(p, vec3(0.0, 1.0, 0.0)) : vec3(1.0);
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float star(vec2 p, float points, float deep) {
	float a = atan(p.x, p.y) * points / 6.2831;
	float w = abs(fract(a) - 0.5) * 2.0;
	return 1.0 - length(p) / mix(deep, 1.0, pow(w, 1.3));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float k = v_k;
	vec3 c = vec3(0.0);
	float a = 0.0, solid = v_solid;
	vec2 seed = vec2(v_rnd * 7.13, v_rnd * 3.77);
	if (kind == FLAME) {
		vec4 n = grain(q * 0.17 + seed + vec2(0.0, k * 0.22));
		vec4 m = grain(q * 0.42 + seed.yx + n.rg * 0.10 - vec2(0.0, k * 0.4));
		float heat = (1.0 - r) * 1.55 + (n.g * 0.65 + m.g * 0.35 - 0.5) * 1.05 - 0.10 - smoothstep(0.25, 1.0, k) * 1.25;
		heat *= smoothstep(1.0, 0.8, r);
		a = smoothstep(0.02, 0.17, heat) * smoothstep(0.0, 0.05, k);
		c = pal(tone, heat * mix(0.95, 0.50, k)) * COLOR.rgb;
	} else if (kind == SMOKE) {
		vec4 n = grain(q * 0.15 + seed + vec2(k * 0.05, k * 0.1));
		vec4 m = grain(q * 0.36 + seed.yx - vec2(0.0, k * 0.15));
		float body = (1.0 - r) * 1.5 + (n.g * 0.7 + m.g * 0.3 - 0.5) * 1.1 - 0.12 - k * k * 0.95;
		body *= smoothstep(1.0, 0.75, r);
		a = smoothstep(0.0, 0.42, body) * smoothstep(0.0, 0.12, k) * smoothstep(1.0, 0.55, k);
		float top = smoothstep(-0.55, 0.75, -q.y * 0.55 + (n.g - 0.5) * 1.4 + (m.g - 0.5) * 0.5);
		c = COLOR.rgb * mix(0.52, 1.18, smoothstep(0.3, 0.62, top)) * (cold_light(v_lit, clamp((COLOR.b - COLOR.r) * 3.5, 0.0, 0.9)) * 0.85 + 0.16);
	} else if (kind == SPARK) {
		float w = 1.0 - abs(q.x), l = 1.0 - abs(q.y);
		float heat = min(w, 1.0) * smoothstep(0.0, 0.5, l) * (1.0 - k * 0.75);
		a = smoothstep(0.12, 0.42, heat) * smoothstep(1.0, 0.7, k);
		c = pal(tone, 0.25 + heat * 0.95 - k * 0.3) * COLOR.rgb;
	} else if (kind == FLAKE) {
		float s = star(q, 6.0, 0.36);
		a = smoothstep(0.0, 0.12, s);
		c = COLOR.rgb * mix(0.75, 1.25, smoothstep(0.1, 0.5, s)) * (v_lit * 0.5 + 0.6);
	} else if (kind == STAR) {
		float s = star(q, 5.0, 0.42);
		a = smoothstep(0.0, 0.07, s);
		c = pal(tone, 0.30 + smoothstep(0.08, 0.2, s) * 0.32 + smoothstep(0.35, 0.5, s) * 0.4) * COLOR.rgb;
	} else if (kind == GLOW) {
		float g = max(0.0, 1.0 - r);
		a = g * g * (1.0 - k) * smoothstep(0.0, 0.04, k);
		c = COLOR.rgb;
		solid = 0.0;
	} else if (kind == WISP) {                                      // a curl of light: magic without heat
		float bend = q.x + sin(q.y * 2.6 + v_rnd * 20.0 + k * 3.0) * 0.32;
		vec4 n = grain(vec2(q.x * 0.12, q.y * 0.2 - k * 0.3) + seed);
		float heat = (1.0 - abs(bend) * 2.4) * smoothstep(1.0, 0.2, abs(q.y)) - (n.g - 0.3) * 0.7 - k * 0.5;
		a = smoothstep(0.0, 0.25, heat);
		c = pal(tone, heat * 1.4 + 0.15) * COLOR.rgb;
	} else if (kind == FEATHER) {                                   // a small plush one: a leaf with a quill and a few splits
		vec2 p = vec2(q.x + q.y * q.y * 0.22 - 0.08, q.y);
		float wide = 0.40 * sqrt(max(0.0, 1.0 - p.y * p.y)) * (0.75 + 0.35 * p.y);
		float split = step(0.78, fract(p.y * 5.0 + abs(p.x) * 2.4)) * step(0.10, abs(p.x)) * step(0.25, fract(v_rnd * 7.0 + floor(p.y * 5.0) * 0.37));
		float d = wide - abs(p.x);
		float quill = step(abs(p.x), 0.035) * step(-0.98, p.y) * step(p.y, 0.75);
		a = max(smoothstep(0.0, 0.06, d) * (1.0 - split), quill);
		c = COLOR.rgb * mix(0.72, 1.12, smoothstep(0.0, 0.22, d)) * mix(1.0, 0.80, quill) * (v_lit * 0.6 + 0.45);
	} else if (kind == NOTE) {                                      // a fat note of music
		float head = length((q - vec2(-0.25, 0.55)) * vec2(1.0, 1.35)) - 0.30;
		float stem = max(abs(q.x - 0.0) - 0.07, abs(q.y - 0.0) - 0.62);
		float flag = max(length(q - vec2(-0.05, -0.30)) - 0.46, max(0.30 - length(q - vec2(-0.12, -0.12)), 0.0 - q.x));
		float d = min(head, min(stem, flag));
		a = smoothstep(0.10, 0.04, d);
		c = mix(vec3(0.04, 0.02, 0.07), pal(tone, 0.60) * COLOR.rgb, smoothstep(0.02, -0.03, d));
	} else {                                                          // BUBBLE
		float rim = smoothstep(0.62, 0.86, r) * smoothstep(1.0, 0.95, r);
		float shine = smoothstep(0.24, 0.16, length(q - vec2(-0.38, -0.42)));
		a = (rim * 0.85 + shine + 0.10 * step(r, 0.95)) * smoothstep(1.0, 0.93, k);
		c = mix(pal(tone, 0.55), vec3(1.3), shine);
		solid = 0.6;
	}
	float z = VERTEX.z;
	a *= COLOR.a;
	a *= off_solid(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, z, kind == SPARK || kind == STAR || kind == FLAKE || kind == FEATHER || kind == NOTE ? 0.03 : clamp(v_size * 0.55, 0.05, 0.6));
	a *= smoothstep(0.55, 1.7, -z / max(v_size, 0.12));               // never a wall of it right before the eyes
	if (a < 0.004) discard;
	ALBEDO = c * a;
	ALPHA = clamp(a * solid, 0.0, 1.0);
}
