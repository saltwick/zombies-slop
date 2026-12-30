shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Skinned characters that are not part of the crowd: players, the boss and his hearts, the pinata.
// Painted atlas * vertex colour, the world's baked light, a little light of their own so they read at night.
#include "res://assets/shaders/world_light.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D glow_map : source_color, filter_linear_mipmap, hint_default_black;
uniform float glow_gain = 2.2;
uniform float dyed = 0.0;                                     // 1 = takes the player's colour
uniform float self_light = 0.2;
uniform float height = 1.8;                                 // metres: a tall one needs no help from afar until it looks as small as a man
uniform vec3 back_light = vec3(0.0);                          // the big ones: a warm lamp from behind draws their outline
instance uniform vec4 dye : source_color = vec4(1.0);
instance uniform vec4 flash : source_color = vec4(0.0);       // rgb, a = how much
instance uniform vec4 rim : source_color = vec4(0.0);         // outline glow: rage, shield, safe
instance uniform float fade = 1.0;                            // 0 = gone, in crumbs
varying vec3 v_pos;
varying vec3 v_nrm;
varying float v_up;
void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_up = clamp((v_pos.y - MODEL_MATRIX[3].y) / height, 0.0, 1.0);
}
float crumb(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}
void fragment() {
	if (fade < 0.999 && crumb(FRAGCOORD.xy) >= fade) discard;
	vec3 c = texture(atlas, UV).rgb * COLOR.rgb * mix(vec3(1.0), dye.rgb, dyed) * mix(0.72, 1.08, v_up);
	c *= mix(1.0, 0.8, dark);
	vec3 lit = world_light(v_pos, v_nrm);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.7);
	ALBEDO = c;
	EMISSION = c * (lit + self_light) + figure_light(c, dot(NORMAL, VIEW), length(VERTEX) * min(1.0, 2.4 / height)) + edge * lit * 0.12 + texture(glow_map, UV).rgb * glow_gain + back_light * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4) + rim.rgb * rim.a * (edge * 1.9 + 0.02);
	EMISSION = mix(EMISSION, flash.rgb, flash.a * (0.22 + 0.5 * edge));
	ROUGHNESS = 0.8;
	SPECULAR = 0.35;
}
void light() {
	DIFFUSE_LIGHT += toy_ramp(dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI;
}
