shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Running water in a slide and where it falls out. UV = (across 0..1, metres along). UV2.x = 0 film on the wall, 1 = falling. COLOR.a = how much of it is there.
#include "res://assets/shaders/world_light.gdshaderinc"
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform vec3 water : source_color = vec3(0.42, 0.86, 0.95);
uniform float speed = 7.0;
varying vec3 v_pos;
varying vec3 v_nrm;
void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	float t = TIME * speed;
	float a = texture(grime, vec2(UV.x * 0.9, (UV.y - t) * 0.09)).r;
	float b = texture(grime, vec2(UV.x * 1.7 + 0.37, (UV.y - t * 1.35) * 0.14)).g;
	float streak = smoothstep(0.42, 0.72, a * 0.55 + b * 0.55);
	float mid = 1.0 - smoothstep(0.24, 0.5, abs(UV.x - 0.5) + (a - 0.5) * 0.16);      // ragged edges
	float lip = smoothstep(0.30, 0.42, abs(UV.x - 0.5) + (b - 0.5) * 0.1) * mid;
	float foam = clamp(max(streak * 0.7, lip) + UV2.x * streak * 0.6, 0.0, 1.0);
	vec3 lit = world_light(v_pos + v_nrm * 0.3, v_nrm);
	float amount = 0.22 + min(dot(lit, vec3(0.3, 0.59, 0.11)), 1.6);
	vec3 col = mix(water, vec3(0.93, 1.0, 1.0), foam);
	ALBEDO = col;
	EMISSION = col * amount * mix(0.55, 0.95, foam);
	ALPHA = clamp(mid * mix(0.26, 0.86, foam) * COLOR.a, 0.0, 1.0);
	ROUGHNESS = 0.05;
	SPECULAR = 0.8;
}
