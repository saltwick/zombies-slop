shader_type spatial;
render_mode cull_back;
// A board that is fixed at x = 0 and bends down towards x = span. Light as in prop.gdshader. bend = metres at the tip, below 0 = up.
#include "res://assets/shaders/world_light.gdshaderinc"
uniform float bend = 0.0;
uniform float span = 4.0;
varying vec3 v_pos;
varying vec3 v_nrm;
void vertex() {
	float u = clamp(VERTEX.x / span, 0.0, 1.1);
	VERTEX.y -= bend * u * u * (3.0 - u) * 0.5;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 lit = world_light(v_pos, v_nrm);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * lit + lit * rim * 0.12;
	ROUGHNESS = 0.6;
	SPECULAR = 0.4;
}
