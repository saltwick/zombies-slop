// What all the magic is painted with: one tileable noise picture, eight little palettes and the soft edge where a cloud meets something solid.
// magic_noise.png: r = clouds, g = billows, b = fine grain, a = veins. Every channel is spread evenly over 0..1.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
#ifndef HAS_CLOCK
uniform float clock = 0.0;
#endif

// dark edge, body, hot, core. 0 fire, 1 frost, 2 holy, 3 lightning, 4 toon, 5 hole, 6 shield, 7 blip
const vec3 PALS[32] = vec3[](
	vec3(0.42, 0.035, 0.012), vec3(1.15, 0.19, 0.016), vec3(1.55, 0.54, 0.04), vec3(1.75, 1.22, 0.36),
	vec3(0.015, 0.13, 0.42), vec3(0.10, 0.48, 0.92), vec3(0.45, 0.92, 1.18), vec3(1.15, 1.38, 1.45),
	vec3(0.50, 0.17, 0.02), vec3(1.10, 0.54, 0.07), vec3(1.45, 1.02, 0.36), vec3(1.65, 1.52, 1.15),
	vec3(0.13, 0.05, 0.50), vec3(0.95, 0.48, 0.04), vec3(1.55, 1.15, 0.16), vec3(1.75, 1.70, 1.15),
	vec3(0.36, 0.02, 0.22), vec3(1.00, 0.18, 0.55), vec3(1.35, 0.55, 0.90), vec3(1.55, 1.25, 1.35),
	vec3(0.06, 0.005, 0.12), vec3(0.34, 0.05, 0.58), vec3(0.95, 0.28, 1.05), vec3(1.45, 1.00, 1.45),
	vec3(0.01, 0.15, 0.12), vec3(0.06, 0.60, 0.42), vec3(0.38, 1.15, 0.80), vec3(1.15, 1.50, 1.32),
	vec3(0.05, 0.05, 0.40), vec3(0.22, 0.22, 1.05), vec3(0.62, 0.72, 1.45), vec3(1.25, 1.35, 1.55));

// Three steps with soft seams: painted, not airbrushed.
vec3 pal(int p, float heat) {
	int i = p * 4;
	vec3 c = mix(PALS[i], PALS[i + 1], smoothstep(0.10, 0.24, heat));
	c = mix(c, PALS[i + 2], smoothstep(0.34, 0.50, heat));
	return mix(c, PALS[i + 3], smoothstep(0.66, 0.84, heat));
}
vec4 grain(vec2 uv) {
	return texture(noise_tex, uv);
}
// Light on something cold: it keeps its own blue in a room full of yellow lamps.
vec3 cold_light(vec3 lit, float k) {
	return mix(lit, vec3(0.86, 1.0, 1.14) * (dot(lit, vec3(0.34)) * 1.05 + 0.06), k);
}
// 0 at whatever is solid behind, 1 from `soft` metres in front of it.
float off_solid(sampler2D depth, vec2 uv, mat4 inv_projection, float z, float soft) {
	vec4 v = inv_projection * vec4(uv * 2.0 - 1.0, texture(depth, uv).r, 1.0);
	return clamp((z - v.z / v.w) / soft, 0.0, 1.0);
}

// A crusader's cross, arms that widen towards their ends. p.y = up towards the head; metres (or shares) inside its edge, below 0 = outside.
float cross_arm(float s, float t, float len) {
	return min(min(mix(0.135, 0.235, pow(clamp(t / max(len, 0.01), 0.0, 1.0), 2.6)) - abs(s), len - t), t + 0.135);
}
float cross_in(vec2 p, float head, float side, float foot) {
	return max(max(cross_arm(p.x, p.y, head), cross_arm(p.x, -p.y, foot)), max(cross_arm(p.y, p.x, side), cross_arm(p.y, -p.x, side)));
}

// A ball of something that boils, with a crown of tongues round it. q = -1..1 over the card, t = seconds. rgb, how much of it is there.
vec4 orb(vec2 q, int tone, float seed, float t) {
	float r = length(q) / 0.60;
	float turn = atan(q.y, q.x) / 6.28318;                              // whole numbers of rounds, so there is no seam
	vec4 o1 = textureLod(noise_tex, vec2(turn + seed, length(q) * 0.22 - t * 0.35), 1.0);
	vec4 o2 = textureLod(noise_tex, vec2(turn * 2.0 + seed * 1.7, length(q) * 0.45 - t * 0.62), 1.0);
	float crown = (1.0 - (r - 0.92) / 0.72) * 0.55 + (o1.g * 0.6 + o2.g * 0.4 - 0.5) * 1.15 - 0.12;
	crown *= smoothstep(1.0, 0.8, length(q));
	float heat = crown;
	if (r < 1.0) {
		float z = sqrt(1.0 - r * r);
		vec2 p = q * (1.35 - 0.55 * z);
		vec4 a = grain(p * 0.30 + vec2(t * 0.16, t * 0.09) + seed);
		vec4 b = grain(p * 0.62 - vec2(t * 0.21, -t * 0.12) + a.rg * 0.12);
		float ball = 0.30 + 0.62 * smoothstep(0.25, 0.95, a.g * 0.55 + b.g * 0.45) + 0.20 * z * z - 0.12 * (1.0 - z);
		heat = mix(crown, ball, smoothstep(1.0, 0.80, r));
	}
	return vec4(pal(tone, heat), smoothstep(0.03, 0.18, heat));
}
// Lightning that crawls through a card from bottom to top. x = -1..1, y = 0..1. Two threads and a glow; `jump` changes the way it takes.
float thread(float x, float y, float seed, float jump) {
	float s = seed * 9.1 + jump * 0.377;
	float w = (grain(vec2(s, y * 0.13 + jump * 0.11)).r - 0.5) * 1.5 + (grain(vec2(s * 1.7, y * 0.5)).b - 0.5) * 0.55;
	return abs(x - w * smoothstep(0.0, 0.2, y) * smoothstep(1.0, 0.8, y));
}
