shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Splinters along the edge of an ice patch, so it can be seen from the side too. INSTANCE_CUSTOM = patch, random, -, -. UV.y = 0 foot, 1 tip.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "patch_rows.gdshaderinc"
#include "vfx.gdshaderinc"
varying float v_y;
varying vec3 v_w;
varying vec3 v_n;
void vertex() {
	int slot = int(INSTANCE_CUSTOM.x + 0.5);
	vec4 b = texelFetch(rows, ivec2(slot, 1), 0);
	float left = left_of(texelFetch(rows, ivec2(slot, 2), 0).x);
	float age = clock - b.w - INSTANCE_CUSTOM.y * 0.14;
	float k = pop_in(age / 0.22) * step(0.0, age) * smoothstep(0.0, 0.5 + 1.2 * INSTANCE_CUSTOM.y, left);
	if (left <= 0.0 || int(b.z + 0.5) != ICE) k = 0.0;
	v_y = UV.y;
	VERTEX *= vec3(1.0, k, 1.0) * step(0.001, k);
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_w), n = normalize(v_n);
	vec3 lit = cold_light(world_light(v_w, n), 0.72);
	float rim = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.0);
	vec3 c = mix(vec3(0.05, 0.34, 0.70), vec3(0.80, 0.96, 1.04), smoothstep(0.1, 0.9, v_y));
	ALBEDO = c * (lit * (0.6 + 0.4 * n.y) + 0.26) + vec3(0.35, 0.7, 0.9) * rim * 0.35;
}
