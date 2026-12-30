shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Spikes of held air on a ward or a bubble: glassy and mint, they jump when something runs into them. UV.y = 0 foot .. 1 tip.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "vfx.gdshaderinc"
instance uniform float grow_ = 1.0;
instance uniform float kick_ = 0.0;
varying vec3 v_w;
varying vec3 v_n;
varying float v_y;
void vertex() {
	v_y = UV.y;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 n = normalize(v_n), v = normalize(CAMERA_POSITION_WORLD - v_w);
	float rim = pow(1.0 - clamp(abs(dot(n, v)), 0.0, 1.0), 2.0);
	vec3 lit = world_light(v_w, n);
	vec3 c = pal(6, 0.16 + 0.50 * v_y + 0.35 * rim + 0.3 * kick_);
	ALBEDO = c * (0.55 + 0.35 * lit * (0.6 + 0.4 * n.y));
	if (v_y > grow_ * 1.05 || fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) > 0.35 + v_y * 0.9) discard;
}
