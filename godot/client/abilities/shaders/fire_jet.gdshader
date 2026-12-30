shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
// The body of a stream that roars out of a hand: a band from_ over mid_ to_ that always turns its flat side to the eye. UV.y 0 = hand, UV2.x = layer.
#include "vfx.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
instance uniform vec3 from_ = vec3(0.0);
instance uniform vec3 mid_ = vec3(0.0);
instance uniform vec3 to_ = vec3(0.0);
instance uniform float power_ = 1.0;
instance uniform float tone_ = 0.0;
varying float v_len;
void vertex() {
	float t = UV.y, u = 1.0 - t;
	vec3 p = u * u * from_ + 2.0 * u * t * mid_ + t * t * to_;
	vec3 way = normalize(2.0 * u * (mid_ - from_) + 2.0 * t * (to_ - mid_) + vec3(0.0001));
	vec3 side = normalize(cross(way, CAMERA_POSITION_WORLD - p) + vec3(0.00001));
	float l = distance(from_, to_);
	float far = t * l;
	float wide = mix(0.045, 0.16 + 0.055 * min(l, 9.0), pow(t, 0.75)) * (UV2.x < 0.5 ? 1.55 : 1.0) * mix(0.4, 1.0, power_);
	p += side * (UV.x * 2.0 - 1.0) * wide;
	v_len = l;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float x = UV.x * 2.0 - 1.0, t = UV.y;
	float far = t * v_len;
	float back = UV2.x < 0.5 ? 1.0 : 0.0;
	vec4 n = grain(vec2(x * 0.10 + back * 0.37, far * 0.11 - clock * 1.55));
	x += (n.r - 0.5) * 1.0 * smoothstep(0.0, 0.35, t);
	vec4 m = grain(vec2(x * 0.22 + back * 0.6, far * 0.24 - clock * 2.6));
	float g = n.g * 0.55 + m.g * 0.45;
	float body = (1.0 - abs(x)) * mix(1.45, 1.0, t) + (g - 0.5) * mix(0.5, 1.45, smoothstep(0.0, 0.5, t)) - mix(0.05, 0.22, t) - back * 0.12;
	body *= smoothstep(1.0, 0.7, abs(UV.x * 2.0 - 1.0));
	float al = smoothstep(0.03, 0.2, body) * smoothstep(1.0, 0.86, t) * smoothstep(0.0, 0.015, t) * power_;
	float z = VERTEX.z;
	al *= off_solid(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, z, 0.25);
	al *= smoothstep(0.22, 0.6, -z) * mix(0.75, 1.0, smoothstep(0.8, 2.5, -z));
	if (al < 0.01) discard;
	vec3 col = pal(int(tone_ + 0.5), body * (back > 0.5 ? 0.62 : mix(1.0, 0.62, t)));
	ALBEDO = col * al;
	ALPHA = al * (back > 0.5 ? 0.35 : 0.55);
}
