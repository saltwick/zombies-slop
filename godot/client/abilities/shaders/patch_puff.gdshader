shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;
// Steam and gas: a few fat paper clouds that roll up and shrink, more hole than cloud, so what walks in them stays visible.
#include "patch_rows.gdshaderinc"
varying flat int kind;
varying float v_k;
void vertex() {
	int slot = int(INSTANCE_CUSTOM.x + 0.5);
	vec4 b = texelFetch(rows, ivec2(slot, 1), 0);
	float left = left_of(texelFetch(rows, ivec2(slot, 2), 0).x);
	kind = int(b.z + 0.5);
	float rnd = INSTANCE_CUSTOM.y;
	float slow = kind == GAS ? 0.35 : 0.5;
	float t = fract(clock * slow * (0.7 + 0.5 * rnd) + rnd * 5.0);
	v_k = t;
	float s = (0.26 + 0.34 * rnd) * smoothstep(0.0, 0.25, t) * smoothstep(1.0, 0.45, t);
	if (left <= 0.0 || (kind != STEAM && kind != GAS)) s = 0.0;
	s *= smoothstep(0.0, 0.25, clock - b.w) * smoothstep(0.0, 0.8, left);
	vec3 lump = VERTEX * (1.0 + 0.16 * sin(VERTEX.yzx * 5.0 + clock * 2.0 + rnd * 20.0));
	VERTEX = lump * s + vec3(sin(clock + rnd * 9.0) * 0.15, 0.15 + t * (kind == GAS ? 0.7 : 1.5), cos(clock * 0.8 + rnd * 7.0) * 0.15);
	NORMAL = normalize(lump);
}
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 low = kind == GAS ? vec3(0.42, 0.58, 0.10) : vec3(0.62, 0.74, 0.84);
	vec3 high = kind == GAS ? vec3(0.78, 0.92, 0.28) : vec3(0.95, 0.99, 1.0);
	ALBEDO = mix(low, high, step(0.62, face + NORMAL.y * 0.2));
	ALPHA = smoothstep(0.15, 0.5, face) * 0.52 * (1.0 - v_k * 0.6);
}
