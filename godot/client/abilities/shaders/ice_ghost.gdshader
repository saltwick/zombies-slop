shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// Where the Ice Wall would stand: frosted glass with bright edges. INSTANCE_CUSTOM = fits, width, height, thickness.
#include "vfx.gdshaderinc"
varying vec3 v_p;
varying flat vec4 v_d;
varying vec3 v_n;
void vertex() {
	v_p = VERTEX;
	v_n = NORMAL;
	v_d = INSTANCE_CUSTOM;
}
void fragment() {
	vec3 size = v_d.yzw;
	vec3 m = (0.5 - abs(v_p)) * size;                                     // metres to each face
	vec3 an = abs(v_n);
	float edge = an.x > 0.5 ? min(m.y, m.z) : (an.y > 0.5 ? min(m.x, m.z) : min(m.x, m.y));
	float line = smoothstep(0.055, 0.03, edge);
	vec4 g = grain((an.x > 0.5 ? v_p.zy * size.zy : v_p.xy * size.xy) * 0.3 + vec2(0.0, clock * 0.05));
	float frost = smoothstep(0.45, 0.0, edge) * (0.4 + 0.6 * g.g);
	float up = smoothstep(0.03, 0.0, abs(fract(v_p.y + 0.5 - clock * 0.8) - 0.5) - 0.02) * 0.25;
	vec3 c = mix(vec3(1.2, 0.25, 0.18), mix(vec3(0.25, 0.70, 1.0), vec3(1.0, 1.2, 1.25), line), v_d.x);
	ALBEDO = c;
	ALPHA = clamp(max(line * 0.95, frost * 0.34 + up + 0.07), 0.0, 1.0) * (FRONT_FACING ? 1.0 : 0.45);
}
