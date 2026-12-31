shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// The push of a thunderclap: three curved walls of pressed air that race away in a fan, one after the other. What is behind them bends; only the
// lip of each and the dust at its foot can be seen themselves. The node stands at the feet and looks along -z.
// UV.x = across the fan, UV.y = up, UV2.x = which wall.
#include "vfx.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
instance uniform float age = 0.0;
instance uniform float life = 0.6;
instance uniform float reach = 9.0;
instance uniform float wide_ = 1.4;            // radians
instance uniform float gain = 1.0;
varying float v_k;
varying float v_near;
void vertex() {
	float k = clamp((age - UV2.x * 0.05) / (life - 0.10), 0.0, 1.0);
	v_k = age < UV2.x * 0.05 ? 1.0 : k;
	float front = reach * (1.0 - pow(1.0 - k, 2.2)) * (1.0 - UV2.x * 0.09);
	float a = (UV.x - 0.5) * wide_;
	float bump = textureLod(noise_tex, vec2(UV.x * wide_ * 0.7 + UV2.x * 0.37, 0.2 + UV2.x * 0.3), 2.0).r;
	float high = mix(1.3, 2.9 - UV2.x * 0.4, smoothstep(0.0, 0.4, k)) * (0.86 + 0.28 * bump);
	float lean = 1.0 - cos(UV.y * 1.4);                                  // its top hangs back, like the skin of a ball
	float rr = max(front - lean * high * 0.75 + (bump - 0.5) * 0.35, 0.05);
	VERTEX = vec3(sin(a) * rr, 0.02 + sin(UV.y * 1.4) * high, -cos(a) * rr);
	NORMAL = normalize(vec3(sin(a), UV.y * 0.8, -cos(a)));
	v_near = smoothstep(0.5, 2.2, distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz));
}
void fragment() {
	float x = UV.x * wide_;
	vec4 n = grain(vec2(x * 0.45 + UV2.x * 0.31, UV.y * 0.16 - v_k * 0.35 + UV2.x * 0.4));
	float side = wide_ > 6.0 ? 1.0 : smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	float gone = 1.0 - smoothstep(0.40, 1.0, v_k);
	float there = side * gone * v_near * smoothstep(1.0, 0.93, UV.y);
	float face = abs(dot(normalize(NORMAL), VIEW));
	// the glass: bends most where it curves away
	vec2 push = (NORMAL.xy * 0.9 + (n.rg - 0.5) * 0.7) * vec2(1.0, -1.0) * 0.075 * there * (1.0 - UV2.x * 0.25);
	vec3 behind = textureLod(screen, clamp(SCREEN_UV - push, vec2(0.002), vec2(0.998)), 0.0).rgb;
	float ribs = smoothstep(0.62, 0.9, sin(UV.y * 22.0 - v_k * 20.0 + n.r * 6.0) * 0.5 + 0.5) * 0.24;
	float top = smoothstep(0.70, 0.90, UV.y) * (0.35 + 0.65 * n.b) * (0.75 - 0.3 * UV2.x);   // seen from inside, its rim is what tells how fast it runs
	float lip = pow(1.0 - face, 3.0) * 0.45 + ribs * (1.1 - UV.y) + top * 0.55;
	float foot = smoothstep(0.22, 0.0, UV.y) * smoothstep(0.25, 0.75, n.g) * (1.0 - UV2.x * 0.3);
	vec3 c = behind * (1.0 + 0.12 * there) + vec3(0.80, 0.86, 1.0) * lip * there * mix(0.35, 0.8, gain) * (1.0 - v_k * 0.5);
	c = mix(c, vec3(0.52, 0.48, 0.44) * (0.25 + dot(behind, vec3(0.5))), foot * 0.8);
	ALBEDO = c;
	ALPHA = clamp(max(smoothstep(0.02, 0.25, there), foot * there), 0.0, 1.0);
	if (ALPHA < 0.01) discard;
}
