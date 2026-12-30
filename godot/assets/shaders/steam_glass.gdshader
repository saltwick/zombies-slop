shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Panes of a steam room. UV in metres, y from the floor up. fog: 0 clear, 1 white with drops running down.
#include "res://assets/shaders/world_light.gdshaderinc"
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform float fog = 0.0;
varying vec3 v_pos;
varying vec3 v_nrm;
void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	float a = texture(grime, UV * 0.21).r;
	float drop = smoothstep(0.60, 0.70, texture(grime, vec2(UV.x * 1.9, UV.y * 0.16 + TIME * 0.012)).g);
	float band = smoothstep(0.03, 0.0, abs(UV.y - 1.35)) + smoothstep(0.02, 0.0, abs(UV.y - 1.52));     // so nobody walks into it
	float shine = smoothstep(0.06, 0.0, abs(fract((UV.x + UV.y * 0.7) * 0.42) - 0.5) - 0.02) * 0.16;
	float white = clamp(fog * (0.72 + (a - 0.5) * 0.7) - drop * fog * 0.5, 0.0, 1.0);
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0) * 0.25;
	float amount = 0.25 + min(dot(world_light(v_pos, v_nrm), vec3(0.3, 0.59, 0.11)), 1.4) * 0.8;
	vec3 col = mix(vec3(0.62, 0.90, 0.92), vec3(1.0, 0.97, 0.93), max(white, band));
	ALBEDO = col;
	EMISSION = col * amount * 0.6;
	ALPHA = clamp(0.10 + edge + shine + white * 0.62 + band * 0.55, 0.0, 0.9);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
