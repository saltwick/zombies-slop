shader_type spatial;
render_mode cull_back;
// Solid ice: painted cracks at two depths, bright edges, cold glow.
#include "res://assets/shaders/world_light.gdshaderinc"
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform vec3 body : source_color = vec3(0.45, 0.80, 0.93);
uniform vec3 light_edge : source_color = vec3(0.93, 1.0, 1.0);
varying vec3 v_pos;
varying vec3 v_nrm;
void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec2 p = abs(v_nrm.y) > 0.6 ? v_pos.xz : vec2(v_pos.x + v_pos.z, v_pos.y);
	vec3 vd = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec2 par = p - vd.xz / max(vd.y, 0.3) * 0.12;
	float a = 1.0 - smoothstep(0.0, 0.035, abs(texture(grime, p * 0.12).g - 0.5));
	float b = 1.0 - smoothstep(0.0, 0.06, abs(texture(grime, par * 0.09 + 0.3).r - 0.5));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 c = mix(body, body * 0.6, texture(grime, par * 0.05).b);
	c = mix(c, light_edge, clamp(a * 0.7 + b * 0.35 + fres * 0.6, 0.0, 1.0));
	ALBEDO = c;
	EMISSION = c * (world_light(v_pos, v_nrm) + 0.05) + light_edge * fres * 0.12;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
