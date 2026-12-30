shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_test_disabled, cull_front, shadows_disabled;
// What a hungry hole does to the floor round it: arms of dust and light that wind inwards, over steps and through doors. Scale of the node = twice the reach.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "vfx.gdshaderinc"
#include "ground.gdshaderinc"
instance uniform float age = 0.0;
instance uniform float life = 5.0;
instance uniform float tone_ = 5.0;
varying flat vec4 v_mid;
void vertex() {
	v_mid = vec4(MODEL_MATRIX[3].xyz, length(MODEL_MATRIX[0].xyz) * 0.5);
}
void fragment() {
	vec3 w = ground_at(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	vec3 q = w - v_mid.xyz;
	float r = length(q.xz) / v_mid.w;
	if (r > 1.0 || abs(q.y) > 0.9) discard;
	float turn = atan(q.z, q.x) / 6.28318;
	float deep = log(max(r, 0.02));
	float arm = texture(noise_tex, vec2(turn * 3.0 + deep * 0.95 - clock * 0.16, deep * 0.35 + clock * 0.55)).g;
	float fine = texture(noise_tex, vec2(turn * 6.0 + deep * 1.7 - clock * 0.3, deep * 0.8 + clock * 1.1)).b;
	float body = smoothstep(0.50, 0.92, arm * 0.75 + fine * 0.25) * smoothstep(1.0, 0.55, r) * smoothstep(0.08, 0.22, r);
	body *= smoothstep(0.0, 0.5, age) * smoothstep(0.0, 0.4, life - age);
	float hot = body * (1.15 - r);
	vec3 lit = world_light(w, vec3(0.0, 1.0, 0.0));
	vec3 dust = vec3(0.34, 0.25, 0.33) * (lit * 0.8 + 0.2);
	vec3 c = mix(dust, pal(int(tone_ + 0.5), 0.30 + hot * 0.6), smoothstep(0.75, 0.25, r));
	float a = body * 0.85;
	if (a < 0.01) discard;
	ALBEDO = c * a;
	ALPHA = a * 0.8;
}
