shader_type spatial;
render_mode cull_back;
// Same look for single models (machines, furniture from other tasks): palette texture and/or vertex colours, the world's light volume, glow when usable.
#include "res://assets/shaders/world_light.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D emit_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 emit : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emit_gain = 0.0;
uniform float use_vertex_color = 0.0;
uniform float rough = 0.7;
uniform float metal = 0.0;
instance uniform float alive = 1.0;                         // 0 = switched off: grey, no glow
instance uniform vec4 hint : source_color = vec4(0.0);      // rgb colour, a strength: affordable / in reach
varying vec3 v_pos;
varying vec3 v_nrm;
void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 c = texture(tex, UV).rgb * tint.rgb * mix(vec3(1.0), COLOR.rgb, use_vertex_color);
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(mix(vec3(grey), c, 0.45) * 0.6, c, alive);
	if (dark > 0.0) {                              // years of damp: duller paint, darker towards the floor side
		float g2 = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(c, mix(vec3(g2), c, 0.80) * mix(0.55, 0.88, smoothstep(-0.8, 0.5, v_nrm.y)), dark);
	}
	vec3 lit = world_light(v_pos, v_nrm);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = c;
	EMISSION = c * lit + lit * rim * 0.12 + emit.rgb * texture(emit_tex, UV).rgb * emit_gain * alive
		+ hint.rgb * hint.a * (rim * 1.4 + 0.06) * (0.75 + 0.25 * sin(TIME * 4.0));
	ROUGHNESS = rough;
	METALLIC = metal * 0.4;
	SPECULAR = 0.45;
}
void light() {
	DIFFUSE_LIGHT += toy_ramp(dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI;
	SPECULAR_LIGHT += pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), mix(120.0, 8.0, ROUGHNESS)) * (1.0 - ROUGHNESS) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT * step(0.0, dot(NORMAL, LIGHT));
}
