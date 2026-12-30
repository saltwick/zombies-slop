shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// The see-through sections of a water slide: tinted plastic, thicker at the edge of the tube, with moulded ribs. UV and COLOR as in slide_tube.
#include "res://assets/shaders/world_light.gdshaderinc"
varying vec3 v_pos;
varying vec3 v_nrm;
void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	float rib = smoothstep(0.90, 1.0, sin(UV.y * 12.566) * 0.5 + 0.5) * 0.5;
	float gloss = pow(max(0.0, sin(UV.x * 12.566 + 0.7)), 26.0);
	vec3 lit = world_light(v_pos + v_nrm * 0.4, v_nrm);
	float amount = 0.18 + min(dot(lit, vec3(0.3, 0.59, 0.11)), 1.8);
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * amount * (0.55 + edge * 0.7) + vec3(0.9, 1.0, 1.0) * gloss * 0.30 * amount;
	ALPHA = clamp(0.20 + edge * 0.55 + rib * 0.3 + gloss * 0.2, 0.0, 0.92);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
