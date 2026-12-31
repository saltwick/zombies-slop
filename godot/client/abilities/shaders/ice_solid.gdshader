shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Thick ice with facets: deep blue inside, white where it is thin or broken, light through it. Crusts round zombies, spikes, blocks.
// INSTANCE_CUSTOM = born, share that is broken 0..1, random, seconds it takes to come up. UV.x = random of the piece, UV.y = 0 foot, 1 tip.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "vfx.gdshaderinc"
varying vec3 v_w;
varying vec3 v_n;
varying vec3 v_l;
varying float v_t;
varying flat vec4 v_d;
void vertex() {
	v_d = INSTANCE_CUSTOM;
	float age = clock - INSTANCE_CUSTOM.x - UV.x * 0.16;
	float k = clamp(age / 0.16, 0.0, 1.0) - 1.0;
	k = 1.0 + 2.4 * k * k * k + 1.4 * k * k;
	VERTEX = mix(vec3(VERTEX.x * 0.6, 0.0, VERTEX.z * 0.6), VERTEX, max(k, 0.0));
	if (INSTANCE_CUSTOM.w < 0.0) {
		// Each shard has its own threshold. Grow small plates close to the
		// skin first, leaving the shoulders bare until just before the snap.
		float level = -INSTANCE_CUSTOM.w;
		float size = smoothstep(UV2.y, UV2.y + 0.12, level);
		VERTEX.xz *= 0.74 + 0.10 * size;
		VERTEX.y = UV2.y + 0.05 + (VERTEX.y - UV2.x) * size * 0.49;
		if (size == 0.0) { VERTEX = vec3(0.0); }
	}
	v_l = VERTEX;
	v_t = UV.y;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_w);
	vec3 n = normalize(v_n);
	float face = clamp(dot(n, v), 0.0, 1.0);
	vec3 an = abs(n);
	vec2 uv = an.y > max(an.x, an.z) ? v_w.xz : (an.x > an.z ? v_w.zy : v_w.xy);
	vec2 in_ = uv - v.xy * 0.10;                                          // looks deeper than the skin
	vec4 a = grain(in_ * 0.35 + v_d.z);
	vec4 b = grain(uv * 0.9);
	vec3 lit = cold_light(world_light(v_w, n), 0.72);
	vec3 deep = mix(vec3(0.03, 0.22, 0.50), vec3(0.16, 0.58, 0.86), smoothstep(0.2, 0.8, a.g));
	vec3 c = mix(deep, vec3(0.62, 0.90, 1.0), smoothstep(0.35, 0.95, v_t) * 0.75);
	c = mix(c, vec3(0.90, 0.98, 1.0), smoothstep(0.80, 0.97, b.a) * 0.55);
	c = mix(c, vec3(0.92, 0.99, 1.02), smoothstep(0.72, 1.0, v_t));
	float rim = pow(1.0 - face, 2.2);
	float top = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	c = c * (lit * (0.55 + 0.45 * top) + 0.26) + vec3(0.30, 0.62, 0.85) * rim * (0.35 + lit * 0.5);
	c += vec3(0.75, 0.9, 1.0) * pow(max(0.0, dot(reflect(-v, n), normalize(vec3(0.3, 0.9, 0.25)))), 24.0) * (0.25 + lit);
	ALBEDO = c;
}
